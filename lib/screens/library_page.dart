import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../controllers/music_library_controller.dart';
import '../models/local_track.dart';
import '../theme/aurora_theme.dart';
import '../widgets/aurora_background.dart';
import '../widgets/track_artwork.dart';
import 'now_playing_page.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  late final MusicLibraryController _controller = MusicLibraryController();
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    unawaited(_controller.initialize());
    _searchController.addListener(_handleSearchChanged);
  }

  @override
  void dispose() {
    _searchController
      ..removeListener(_handleSearchChanged)
      ..dispose();
    _controller.dispose();
    super.dispose();
  }

  void _handleSearchChanged() {
    setState(() => _query = _searchController.text.trim().toLowerCase());
  }

  void _dismissKeyboard() => FocusScope.of(context).unfocus();

  Future<void> _importMusic() async {
    _dismissKeyboard();
    final added = await _controller.importMp3Files();
    if (!mounted) return;
    final error = _controller.takeError();
    if (error != null) {
      _showMessage(error, isError: true);
    } else if (added > 0) {
      _showMessage('已把 $added 首音乐放进你的收藏');
    }
  }

  Future<void> _runPlayerAction(Future<void> Function() action) async {
    _dismissKeyboard();
    await action();
    if (!mounted) return;
    final error = _controller.takeError();
    if (error != null) _showMessage(error, isError: true);
  }

  void _showMessage(String message, {bool isError = false}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                isError
                    ? CupertinoIcons.exclamationmark_circle_fill
                    : CupertinoIcons.check_mark_circled_solid,
                color: isError ? const Color(0xFFFF8AA5) : AuroraColors.accent,
                size: 19,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    fontFamily: 'LXGW WenKai',
                    color: AuroraColors.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AuroraColors.surfaceStrong,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 100),
        ),
      );
  }

  List<LocalTrack> _filteredTracks(List<LocalTrack> tracks) {
    if (_query.isEmpty) return tracks;
    return tracks.where((track) {
      return track.title.toLowerCase().contains(_query) ||
          track.fileName.toLowerCase().contains(_query);
    }).toList();
  }

  Future<void> _openNowPlaying() async {
    if (_controller.currentTrack == null) return;
    _dismissKeyboard();
    await Navigator.of(context).push(_nowPlayingRoute());
    // 返回后确保搜索框不会被焦点恢复机制重新唤起键盘。
    if (!mounted) return;
    _dismissKeyboard();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _dismissKeyboard();
    });
  }

  Route<void> _nowPlayingRoute() {
    return PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 660),
      reverseTransitionDuration: const Duration(milliseconds: 580),
      opaque: false,
      barrierColor: Colors.transparent,
      pageBuilder: (context, animation, secondaryAnimation) =>
          NowPlayingPage(controller: _controller),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, .05),
              end: Offset.zero,
            ).animate(curved),
            child: ScaleTransition(
              scale: Tween<double>(begin: .965, end: 1).animate(curved),
              child: child,
            ),
          ),
        );
      },
    );
  }

  Future<void> _showTrackMenu(LocalTrack track) async {
    _dismissKeyboard();
    final shouldRemove = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: .62),
      builder: (context) => _TrackMenuSheet(track: track),
    );
    if (mounted) _dismissKeyboard();
    if (shouldRemove == true) {
      await _controller.removeTrack(track);
      if (!mounted) return;
      final error = _controller.takeError();
      _showMessage(
        error ?? '已从列表移除“${track.title}”',
        isError: error != null,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final tracks = _controller.tracks;
        final visibleTracks = _filteredTracks(tracks);
        final hasMiniPlayer = _controller.currentTrack != null;

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            children: [
              const AuroraBackground(),
              SafeArea(
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: CustomScrollView(
                      physics: const BouncingScrollPhysics(),
                      slivers: _buildSlivers(
                        tracks: tracks,
                        visibleTracks: visibleTracks,
                        bottomPadding: hasMiniPlayer ? 132 : 42,
                      ),
                    ),
                  ),
                ),
              ),
              if (hasMiniPlayer)
                Positioned(
                  left: 18,
                  right: 18,
                  bottom: 0,
                  child: SafeArea(
                    top: false,
                    minimum: const EdgeInsets.only(bottom: 12),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 684),
                        child: _MiniPlayer(
                          controller: _controller,
                          onOpen: _openNowPlaying,
                          onAction: _runPlayerAction,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildSlivers({
    required List<LocalTrack> tracks,
    required List<LocalTrack> visibleTracks,
    required double bottomPadding,
  }) {
    if (tracks.isEmpty) {
      return [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 42),
          sliver: SliverToBoxAdapter(
            child: _EmptyLibrary(
              isLoading: _controller.isRestoringLibrary,
              onImport: _importMusic,
            ),
          ),
        ),
      ];
    }

    final isSearching = _query.isNotEmpty;

    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 0),
        sliver: SliverToBoxAdapter(
          child: Row(
            children: [
              Expanded(child: _SearchField(controller: _searchController)),
              const SizedBox(width: 12),
              _ImportButton(
                isImporting: _controller.isImporting,
                onImport: _importMusic,
              ),
            ],
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 12),
        sliver: SliverToBoxAdapter(
          child: _SectionHeader(
            count: tracks.length,
            visibleCount: visibleTracks.length,
            isSearching: isSearching,
          ),
        ),
      ),
      if (visibleTracks.isEmpty)
        SliverPadding(
          padding: EdgeInsets.fromLTRB(22, 0, 22, bottomPadding),
          sliver: const SliverToBoxAdapter(child: _NoSearchResults()),
        )
      else if (isSearching)
        SliverPadding(
          padding: EdgeInsets.fromLTRB(22, 0, 22, bottomPadding),
          sliver: SliverList.builder(
            itemCount: visibleTracks.length,
            itemBuilder: (context, index) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _buildTile(visibleTracks[index]),
            ),
          ),
        )
      else
        SliverPadding(
          padding: EdgeInsets.fromLTRB(22, 0, 22, bottomPadding),
          sliver: SliverReorderableList(
            itemCount: visibleTracks.length,
            proxyDecorator: _reorderProxyDecorator,
            onReorderItem: (oldIndex, newIndex) {
              _dismissKeyboard();
              _controller.reorderTracks(oldIndex, newIndex);
            },
            itemBuilder: (context, index) {
              final track = visibleTracks[index];
              return Padding(
                key: ValueKey(track.id),
                padding: const EdgeInsets.only(bottom: 10),
                child: ReorderableDelayedDragStartListener(
                  index: index,
                  child: _buildTile(track),
                ),
              );
            },
          ),
        ),
    ];
  }

  Widget _buildTile(LocalTrack track) {
    return _TrackTile(
      track: track,
      isCurrent: _controller.currentTrack?.id == track.id,
      isPlaying: _controller.currentTrack?.id == track.id &&
          _controller.isPlaying,
      isLoading: _controller.currentTrack?.id == track.id &&
          _controller.isLoadingTrack,
      onPlay: () => _runPlayerAction(() => _controller.playTrack(track)),
      onMore: () => _showTrackMenu(track),
    );
  }

  Widget _reorderProxyDecorator(
    Widget child,
    int index,
    Animation<double> animation,
  ) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(animation.value);
        return Transform.scale(
          scale: 1 + 0.04 * t,
          child: child,
        );
      },
    );
  }
}

class _ImportButton extends StatelessWidget {
  const _ImportButton({
    required this.isImporting,
    required this.onImport,
  });

  final bool isImporting;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '导入 MP3',
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: isImporting ? null : onImport,
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF241F18), Color(0xFF17130E)],
            ),
            border: Border.all(
              color: AuroraColors.gold.withValues(alpha: .55),
              width: 1.3,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: .35),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: isImporting
              ? const CupertinoActivityIndicator(color: AuroraColors.accent)
              : const _PlusIcon(),
        ),
      ),
    );
  }
}

class _PlusIcon extends StatelessWidget {
  const _PlusIcon();

  @override
  Widget build(BuildContext context) {
    const color = Color(0xFFEAD59B);
    final bar = BorderRadius.circular(2);
    return SizedBox(
      width: 15,
      height: 15,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 15,
            height: 2.6,
            decoration: BoxDecoration(color: color, borderRadius: bar),
          ),
          Container(
            width: 2.6,
            height: 15,
            decoration: BoxDecoration(color: color, borderRadius: bar),
          ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      borderRadius: 18,
      child: SizedBox(
        height: 52,
        child: TextField(
          controller: controller,
          textInputAction: TextInputAction.search,
          onTapOutside: (_) => FocusScope.of(context).unfocus(),
          onSubmitted: (_) => FocusScope.of(context).unfocus(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
          decoration: InputDecoration(
            border: InputBorder.none,
            hintText: '搜索本地音乐',
            hintStyle: TextStyle(
              fontFamily: 'LXGW WenKai',
              color: AuroraColors.textSecondary.withValues(alpha: .72),
            ),
            prefixIcon: const Icon(
              CupertinoIcons.search,
              color: AuroraColors.textSecondary,
              size: 20,
            ),
            suffixIcon: controller.text.isEmpty
                ? null
                : CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: controller.clear,
                    child: const Icon(
                      CupertinoIcons.clear_circled_solid,
                      color: AuroraColors.textSecondary,
                      size: 18,
                    ),
                  ),
            contentPadding: const EdgeInsets.symmetric(vertical: 15),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.count,
    required this.visibleCount,
    required this.isSearching,
  });

  final int count;
  final int visibleCount;
  final bool isSearching;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          '音乐',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: -.2,
              ),
        ),
        const Spacer(),
        Text(
          isSearching ? '$visibleCount / $count 首' : '$count 首',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AuroraColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
        ),
      ],
    );
  }
}

class _TrackTile extends StatelessWidget {
  const _TrackTile({
    required this.track,
    required this.isCurrent,
    required this.isPlaying,
    required this.isLoading,
    required this.onPlay,
    required this.onMore,
  });

  final LocalTrack track;
  final bool isCurrent;
  final bool isPlaying;
  final bool isLoading;
  final VoidCallback onPlay;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: isCurrent
            ? AuroraColors.gold.withValues(alpha: .14)
            : AuroraColors.surface.withValues(alpha: .5),
        border: Border.all(
          color: isCurrent
              ? AuroraColors.gold.withValues(alpha: .3)
              : Colors.white.withValues(alpha: .05),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onPlay,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                TrackArtwork(title: track.title, size: 58),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: -.2,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          if (isCurrent) ...[
                            AnimatedWave(
                              isPlaying: isPlaying,
                              color: AuroraColors.accent,
                              width: 18,
                              height: 12,
                            ),
                            const SizedBox(width: 7),
                          ],
                          Flexible(
                            child: Text(
                              track.duration != null ? _formatDuration(track.duration!) : '--:--',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: isCurrent
                                        ? AuroraColors.accent
                                        : AuroraColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                CupertinoButton(
                  padding: const EdgeInsets.all(8),
                  minimumSize: Size.zero,
                  onPressed: onMore,
                  child: const Icon(
                    CupertinoIcons.ellipsis,
                    color: AuroraColors.textSecondary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 2),
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isCurrent
                        ? Colors.white
                        : Colors.white.withValues(alpha: .08),
                  ),
                  child: isLoading
                      ? CupertinoActivityIndicator(
                          color: isCurrent
                              ? AuroraColors.gold
                              : AuroraColors.textPrimary,
                        )
                      : Icon(
                          isPlaying
                              ? CupertinoIcons.pause_fill
                              : CupertinoIcons.play_fill,
                          color: isCurrent
                              ? AuroraColors.gold
                              : AuroraColors.textPrimary,
                          size: 17,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({
    required this.isLoading,
    required this.onImport,
  });

  final bool isLoading;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 26),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AuroraColors.gold.withValues(alpha: .22),
              border: Border.all(color: Colors.white.withValues(alpha: .1)),
            ),
            child: isLoading
                ? const CupertinoActivityIndicator(
                    color: AuroraColors.accent,
                    radius: 13,
                  )
                : const Icon(
                    CupertinoIcons.music_note_2,
                    color: AuroraColors.accent,
                    size: 28,
                  ),
          ),
          const SizedBox(height: 18),
          Text(
            isLoading ? '正在整理音乐库' : '这里还很安静',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 7),
          Text(
            isLoading
                ? '正在找回你上次导入的本地音乐。'
                : '从“文件”中选择一首或多首 MP3，\n它们会整齐出现在这里。',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AuroraColors.textSecondary,
                  height: 1.55,
                ),
          ),
          if (!isLoading) ...[
            const SizedBox(height: 20),
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              color: AuroraColors.gold,
              borderRadius: BorderRadius.circular(14),
              onPressed: onImport,
              child: const Text(
                '选择 MP3 文件',
                style: TextStyle(
                  fontFamily: 'LXGW WenKai',
                  color: Color(0xFF251F15),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NoSearchResults extends StatelessWidget {
  const _NoSearchResults();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          const Icon(
            CupertinoIcons.search,
            color: AuroraColors.textSecondary,
            size: 27,
          ),
          const SizedBox(height: 12),
          Text(
            '没有找到匹配的音乐',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AuroraColors.textSecondary,
                ),
          ),
        ],
      ),
    );
  }
}

class _MiniPlayer extends StatelessWidget {
  const _MiniPlayer({
    required this.controller,
    required this.onOpen,
    required this.onAction,
  });

  final MusicLibraryController controller;
  final VoidCallback onOpen;
  final Future<void> Function(Future<void> Function()) onAction;

  @override
  Widget build(BuildContext context) {
    final track = controller.currentTrack!;
    final duration = controller.duration ?? Duration.zero;

    return GlassPanel(
      borderRadius: 20,
      color: const Color(0xE0231F19),
      borderColor: Colors.white.withValues(alpha: .1),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOpen,
        child: SizedBox(
          height: 76,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(9, 8, 8, 8),
                child: Row(
                  children: [
                    VinylDisc(
                      isPlaying: controller.isPlaying,
                      size: 56,
                      heroTag: 'now-playing-${track.id}',
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -.25,
                                ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            controller.isPlaying ? '正在播放' : '已暂停',
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  color: controller.isPlaying
                                      ? AuroraColors.accent
                                      : AuroraColors.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                      ),
                    ),
                    CupertinoButton(
                      padding: const EdgeInsets.all(10),
                      minimumSize: Size.zero,
                      onPressed: controller.isLoadingTrack
                          ? null
                          : () => onAction(controller.togglePlayback),
                      child: controller.isLoadingTrack
                          ? const CupertinoActivityIndicator(color: Colors.white)
                          : Icon(
                              controller.isPlaying
                                  ? CupertinoIcons.pause_fill
                                  : CupertinoIcons.play_fill,
                              color: AuroraColors.textPrimary,
                              size: 23,
                            ),
                    ),
                    CupertinoButton(
                      padding: const EdgeInsets.all(9),
                      minimumSize: Size.zero,
                      onPressed: controller.isLoadingTrack
                          ? null
                          : () => onAction(controller.playNext),
                      child: const Icon(
                        CupertinoIcons.forward_fill,
                        color: AuroraColors.textPrimary,
                        size: 21,
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 72,
                right: 18,
                bottom: 0,
                child: StreamBuilder<Duration>(
                  stream: controller.positionStream,
                  initialData: controller.position,
                  builder: (context, snapshot) {
                    final position = snapshot.data ?? Duration.zero;
                    final progress = duration.inMilliseconds <= 0
                        ? 0.0
                        : (position.inMilliseconds / duration.inMilliseconds)
                            .clamp(0.0, 1.0)
                            .toDouble();
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 2,
                        backgroundColor: Colors.white.withValues(alpha: .08),
                        valueColor: const AlwaysStoppedAnimation(AuroraColors.accent),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrackMenuSheet extends StatelessWidget {
  const _TrackMenuSheet({required this.track});

  final LocalTrack track;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: GlassPanel(
        borderRadius: 24,
        color: const Color(0xF2231F19),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .25),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                TrackArtwork(title: track.title, size: 52),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        track.duration != null
                            ? '${track.sizeLabel}  ·  ${_formatDuration(track.duration!)}'
                            : track.sizeLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AuroraColors.textSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => Navigator.of(context).pop(true),
              child: Container(
                height: 50,
                decoration: BoxDecoration(
                  color: const Color(0x1AE58AA2),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0x2EE58AA2)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: const Row(
                  children: [
                    Icon(CupertinoIcons.trash, color: Color(0xFFE58AA2), size: 17),
                    SizedBox(width: 10),
                    Text(
                      '从列表中移除',
                      style: TextStyle(
                        fontFamily: 'LXGW WenKai',
                        fontSize: 13,
                        color: Color(0xFFE9A0B4),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatDuration(Duration duration) {
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}
