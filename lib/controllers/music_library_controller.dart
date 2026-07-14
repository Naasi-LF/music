import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:audio_session/audio_session.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/local_track.dart';
import '../utils/mp3_duration.dart';

/// 播放模式：顺序播放、单曲循环、随机播放。
enum PlaybackMode { sequential, repeatOne, shuffle }

class MusicLibraryController extends ChangeNotifier {
  MusicLibraryController() {
    _playerStateSubscription = _player.playerStateStream.listen((state) {
      notifyListeners();
      if (state.processingState == ProcessingState.completed) {
        unawaited(_handleTrackCompleted());
      }
    });
  }

  final AudioPlayer _player = AudioPlayer();
  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();
  final List<LocalTrack> _tracks = [];
  late final StreamSubscription<PlayerState> _playerStateSubscription;

  final math.Random _random = math.Random();

  LocalTrack? _currentTrack;
  String? _lastError;
  bool _isImporting = false;
  bool _isRestoringLibrary = true;
  bool _isLoadingTrack = false;
  bool _isHandlingCompletion = false;
  bool _isEnsuringDurations = false;
  final Set<String> _durationFailed = {};
  PlaybackMode _playbackMode = PlaybackMode.sequential;

  List<LocalTrack> get tracks => List.unmodifiable(_tracks);
  PlaybackMode get playbackMode => _playbackMode;
  LocalTrack? get currentTrack => _currentTrack;
  String? get lastError => _lastError;
  bool get isImporting => _isImporting;
  bool get isRestoringLibrary => _isRestoringLibrary;
  bool get isLoadingTrack => _isLoadingTrack;
  bool get isPlaying => _player.playing;
  Duration get position => _player.position;
  Duration? get duration => _player.duration ?? _currentTrack?.duration;
  ProcessingState get processingState => _player.processingState;
  Stream<Duration> get positionStream => _player.positionStream;

  Future<void> initialize() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
    } catch (_) {
      _setError('音频会话初始化失败，请稍后重试。');
    }

    // Android 13+ 需要运行时授权才能显示通知栏播放控制。
    if (Platform.isAndroid) {
      try {
        if (await Permission.notification.isDenied) {
          await Permission.notification.request();
        }
      } catch (_) {
        // 忽略：拿不到权限不影响播放本身。
      }
    }

    try {
      await _restoreLibrary();
    } catch (_) {
      _setError('上次的音乐列表暂时无法恢复。');
    } finally {
      _isRestoringLibrary = false;
      notifyListeners();
    }

    unawaited(_ensureDurations());
  }

  Future<int> importMp3Files() async {
    if (_isImporting) return 0;
    _isImporting = true;
    _lastError = null;
    notifyListeners();

    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['mp3'],
        allowMultiple: true,
        withData: false,
      );

      if (result == null) return 0;

      final knownFiles = _tracks
          .map((track) => '${track.fileName.toLowerCase()}-${track.fileSize}')
          .toSet();
      var added = 0;
      var failed = 0;

      for (final file in result.files) {
        final path = file.path;
        final fingerprint = '${file.name.toLowerCase()}-${file.size}';
        if (path == null || knownFiles.contains(fingerprint)) continue;

        try {
          final title = _cleanTitle(file.name);
          final importedPath = await _copyIntoLibrary(path, file.name);
          _tracks.add(
            LocalTrack(
              id: '${DateTime.now().microsecondsSinceEpoch}-${file.size}',
              path: importedPath,
              title: title,
              fileName: file.name,
              fileSize: file.size,
            ),
          );
          knownFiles.add(fingerprint);
          added++;
        } catch (_) {
          failed++;
        }
      }

      if (added > 0) {
        try {
          await _persistLibrary();
        } catch (_) {
          _setError('音乐已导入，但列表暂时无法保存到设备。');
        }
        unawaited(_ensureDurations());
      }

      if (failed > 0) {
        _setError(
          added == 0
              ? '无法读取所选文件，请确认它是可访问的 MP3。'
              : '已导入 $added 首，另有 $failed 首无法读取。',
        );
      } else if (result.files.isNotEmpty && added == 0) {
        _setError('没有新增音乐，所选文件可能已在列表中。');
      }
      return added;
    } catch (_) {
      _setError('无法读取所选文件，请确认它是可访问的 MP3。');
      return 0;
    } finally {
      _isImporting = false;
      notifyListeners();
    }
  }

  Future<void> playTrack(LocalTrack track) async {
    if (_currentTrack?.id == track.id) {
      await togglePlayback();
      return;
    }
    await _loadTrack(track, autoPlay: true);
  }

  Future<void> togglePlayback() async {
    if (_isLoadingTrack) return;

    if (_currentTrack == null) {
      if (_tracks.isNotEmpty) await _loadTrack(_tracks.first, autoPlay: true);
      return;
    }

    try {
      if (_player.processingState == ProcessingState.completed) {
        await _player.seek(Duration.zero);
      }
      if (_player.playing) {
        await _player.pause();
      } else {
        _startPlayback();
      }
    } catch (_) {
      _setError('播放失败，请确认文件仍在原位置。');
    }
    notifyListeners();
  }

  /// 在三种播放模式之间循环切换。
  void cyclePlaybackMode() {
    const modes = PlaybackMode.values;
    _playbackMode = modes[(_playbackMode.index + 1) % modes.length];
    unawaited(_applyLoopMode());
    notifyListeners();
  }

  /// 单曲循环交给 just_audio 原生处理（无缝重播）。
  Future<void> _applyLoopMode() async {
    try {
      await _player.setLoopMode(
        _playbackMode == PlaybackMode.repeatOne ? LoopMode.one : LoopMode.off,
      );
    } catch (_) {
      // 忽略：循环设置失败不影响正常播放。
    }
  }

  Future<void> playNext() async {
    if (_tracks.isEmpty) return;
    final nextIndex = _nextIndex(manual: true);
    if (nextIndex == null) return;
    await _loadTrack(_tracks[nextIndex], autoPlay: true);
  }

  Future<void> playPrevious() async {
    if (_tracks.isEmpty) return;
    if (_player.position > const Duration(seconds: 3)) {
      await seek(Duration.zero);
      return;
    }

    final currentIndex = _indexOfCurrentTrack();
    final int previousIndex;
    if (_playbackMode == PlaybackMode.shuffle) {
      previousIndex = _randomIndex(currentIndex);
    } else {
      previousIndex = currentIndex <= 0 ? _tracks.length - 1 : currentIndex - 1;
    }
    await _loadTrack(_tracks[previousIndex], autoPlay: true);
  }

  /// 根据当前播放模式计算下一首的下标。
  /// [manual] 为 true 表示用户手动切歌（顺序模式在末尾会绕回第一首）；
  /// 为 false 表示一首播放结束后的自动续播（顺序模式到末尾返回 null 停止）。
  int? _nextIndex({required bool manual}) {
    if (_tracks.isEmpty) return null;
    final current = _indexOfCurrentTrack();
    switch (_playbackMode) {
      case PlaybackMode.shuffle:
        return _randomIndex(current);
      case PlaybackMode.repeatOne:
        // 手动切歌前进到下一首；播放结束的单曲重播由 LoopMode.one 处理。
        if (current < 0) return 0;
        return manual ? (current + 1) % _tracks.length : current;
      case PlaybackMode.sequential:
        if (current < 0) return 0;
        if (current + 1 < _tracks.length) return current + 1;
        return manual ? 0 : null;
    }
  }

  int _randomIndex(int exclude) {
    if (_tracks.length <= 1) return 0;
    int index;
    do {
      index = _random.nextInt(_tracks.length);
    } while (index == exclude);
    return index;
  }

  /// 拖动排序：把 [oldIndex] 的歌曲移动到 [newIndex]。
  /// [newIndex] 已是移除后目标插入位置（配合 SliverReorderableList.onReorderItem）。
  Future<void> reorderTracks(int oldIndex, int newIndex) async {
    if (oldIndex < 0 || oldIndex >= _tracks.length) return;
    final target = newIndex.clamp(0, _tracks.length - 1);
    if (target == oldIndex) return;

    final moved = _tracks.removeAt(oldIndex);
    _tracks.insert(target, moved);
    notifyListeners();

    try {
      await _persistLibrary();
    } catch (_) {
      _setError('新的顺序暂时无法保存到设备。');
    }
  }

  Future<void> seek(Duration position) async {
    try {
      await _player.seek(position);
    } catch (_) {
      _setError('暂时无法跳转到这个位置。');
    }
  }

  Future<void> removeTrack(LocalTrack track) async {
    final isCurrent = _currentTrack?.id == track.id;
    _tracks.removeWhere((item) => item.id == track.id);
    if (isCurrent) {
      await _player.stop();
      _currentTrack = null;
    }
    try {
      final importedFile = File(track.path);
      if (await importedFile.exists()) await importedFile.delete();
      await _persistLibrary();
    } catch (_) {
      _setError('音乐已从列表移除，但缓存文件暂时无法清理。');
    }
    notifyListeners();
  }

  String? takeError() {
    final message = _lastError;
    _lastError = null;
    return message;
  }

  Future<void> _loadTrack(LocalTrack track, {required bool autoPlay}) async {
    _currentTrack = track;
    _isLoadingTrack = true;
    _lastError = null;
    notifyListeners();

    try {
      final duration = await _player.setAudioSource(
        AudioSource.uri(
          Uri.file(track.path),
          tag: MediaItem(
            id: track.id,
            title: track.title,
            artist: '本地音乐',
            duration: track.duration,
          ),
        ),
      );
      if (duration != null) _saveDuration(track.id, duration);
      if (autoPlay) _startPlayback();
    } on PlayerException {
      _setError('无法播放“${track.title}”，文件可能已被移动或损坏。');
    } catch (_) {
      _setError('播放“${track.title}”时出现问题。');
    } finally {
      _isLoadingTrack = false;
      notifyListeners();
    }
  }

  Future<void> _handleTrackCompleted() async {
    if (_isHandlingCompletion || _currentTrack == null) return;
    _isHandlingCompletion = true;
    try {
      final next = _nextIndex(manual: false);
      if (next != null) {
        await _loadTrack(_tracks[next], autoPlay: true);
      } else {
        await _player.pause();
        await _player.seek(Duration.zero);
      }
    } finally {
      _isHandlingCompletion = false;
    }
  }

  int _indexOfCurrentTrack() {
    return _tracks.indexWhere((track) => track.id == _currentTrack?.id);
  }

  /// 后台读取所有缺时长歌曲的时长（只读文件头，很快），批量填好并保存。
  Future<void> _ensureDurations() async {
    if (_isEnsuringDurations) return;
    _isEnsuringDurations = true;
    try {
      while (true) {
        final pending = _tracks
            .where((t) => t.duration == null && !_durationFailed.contains(t.id))
            .toList();
        if (pending.isEmpty) break;

        var changed = false;
        for (final track in pending) {
          final duration = await readMp3Duration(track.path);
          final index = _tracks.indexWhere((t) => t.id == track.id);
          if (index < 0) continue; // 中途被移除
          if (duration != null && duration > Duration.zero) {
            _tracks[index] = _tracks[index].copyWith(duration: duration);
            if (_currentTrack?.id == track.id) _currentTrack = _tracks[index];
            changed = true;
          } else {
            _durationFailed.add(track.id);
          }
        }

        if (changed) {
          notifyListeners();
          try {
            await _persistLibrary();
          } catch (_) {
            // 忽略：时长没存上不影响使用，下次再补。
          }
        }
      }
    } finally {
      _isEnsuringDurations = false;
    }
  }

  void _saveDuration(String id, Duration duration) {
    final index = _tracks.indexWhere((track) => track.id == id);
    if (index < 0) return;
    final updated = _tracks[index].copyWith(duration: duration);
    _tracks[index] = updated;
    if (_currentTrack?.id == id) _currentTrack = updated;
    unawaited(_persistLibrary());
  }

  Future<String> _copyIntoLibrary(String sourcePath, String fileName) async {
    final documents = await getApplicationDocumentsDirectory();
    final library = Directory(
      '${documents.path}${Platform.pathSeparator}Aurora Music',
    );
    if (!await library.exists()) await library.create(recursive: true);

    final safeName = fileName
        .replaceAll(RegExp(r'\.mp3$', caseSensitive: false), '')
        .replaceAll(RegExp(r'[^a-zA-Z0-9\u4e00-\u9fff_-]+'), '_');
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final destination =
        '${library.path}${Platform.pathSeparator}${stamp}_$safeName.mp3';
    return (await File(sourcePath).copy(destination)).path;
  }

  Future<void> _restoreLibrary() async {
    final encoded = await _preferences.getString(_libraryStorageKey);
    if (encoded == null || encoded.isEmpty) return;

    final decoded = jsonDecode(encoded) as List<dynamic>;
    var removedMissingFile = false;
    for (final item in decoded) {
      final track = LocalTrack.fromJson(item as Map<String, dynamic>);
      if (await File(track.path).exists()) {
        _tracks.add(track);
      } else {
        removedMissingFile = true;
      }
    }
    if (removedMissingFile) await _persistLibrary();
  }

  Future<void> _persistLibrary() async {
    final encoded = jsonEncode(_tracks.map((track) => track.toJson()).toList());
    await _preferences.setString(_libraryStorageKey, encoded);
  }

  String _cleanTitle(String fileName) {
    final withoutExtension = fileName.replaceFirst(
      RegExp(r'\.mp3$', caseSensitive: false),
      '',
    );
    final cleaned = withoutExtension.replaceAll(RegExp(r'[_]+'), ' ').trim();
    return cleaned.isEmpty ? '未命名音乐' : cleaned;
  }

  void _setError(String message) {
    _lastError = message;
    notifyListeners();
  }

  void _startPlayback() {
    unawaited(
      _player.play().catchError((Object _) {
        _setError('播放失败，请稍后重试。');
      }),
    );
  }

  @override
  void dispose() {
    _playerStateSubscription.cancel();
    _player.dispose();
    super.dispose();
  }
}

const _libraryStorageKey = 'aurora_music_library_v1';
