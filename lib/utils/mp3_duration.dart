import 'dart:io';

/// 轻量 MP3 时长解析：只读文件头（ID3v2 + 第一帧 + Xing/Info VBR 头），
/// 不解码音频、不依赖播放器，因此可以和 just_audio_background 并存。
///
/// 解析失败（非标准 mp3、损坏等）时返回 null。
Future<Duration?> readMp3Duration(String path) async {
  RandomAccessFile? raf;
  try {
    final file = File(path);
    final fileLength = await file.length();
    if (fileLength < 128) return null;
    raf = await file.open();

    // 1) 跳过 ID3v2 标签（可能内嵌封面，体积较大）。
    var audioStart = 0;
    final id3 = await raf.read(10);
    if (id3.length == 10 && id3[0] == 0x49 && id3[1] == 0x44 && id3[2] == 0x33) {
      final size = ((id3[6] & 0x7F) << 21) |
          ((id3[7] & 0x7F) << 14) |
          ((id3[8] & 0x7F) << 7) |
          (id3[9] & 0x7F);
      audioStart = 10 + size;
    }

    // 2) 读取音频起始处一小段，寻找帧同步。
    await raf.setPosition(audioStart);
    final buf = await raf.read(8192);
    if (buf.length < 8) return null;

    var i = 0;
    while (i < buf.length - 4) {
      if (buf[i] == 0xFF && (buf[i + 1] & 0xE0) == 0xE0) break;
      i++;
    }
    if (i >= buf.length - 4) return null;

    final b1 = buf[i + 1];
    final b2 = buf[i + 2];
    final versionBits = (b1 >> 3) & 0x03; // 0=MPEG2.5, 2=MPEG2, 3=MPEG1
    final bitrateIndex = (b2 >> 4) & 0x0F;
    final sampleRateIndex = (b2 >> 2) & 0x03;
    if (versionBits == 1 ||
        bitrateIndex == 0 ||
        bitrateIndex == 15 ||
        sampleRateIndex == 3) {
      return null;
    }

    final mpeg1 = versionBits == 3;
    final bitrate = _bitrate(mpeg1, bitrateIndex); // kbps
    final sampleRate = _sampleRate(versionBits, sampleRateIndex); // Hz
    if (bitrate == null || sampleRate == null || sampleRate == 0) return null;

    final samplesPerFrame = mpeg1 ? 1152 : 576;

    // 3) VBR：Xing/Info 头里带总帧数，时长最准。
    final channelMode = (buf[i + 3] >> 6) & 0x03; // 3=单声道
    final mono = channelMode == 3;
    final sideInfo = mpeg1 ? (mono ? 17 : 32) : (mono ? 9 : 17);
    final xingOffset = i + 4 + sideInfo;
    if (xingOffset + 12 <= buf.length) {
      final tag = String.fromCharCodes(buf.sublist(xingOffset, xingOffset + 4));
      if (tag == 'Xing' || tag == 'Info') {
        final flags = buf[xingOffset + 7];
        if (flags & 0x01 != 0) {
          final frames = (buf[xingOffset + 8] << 24) |
              (buf[xingOffset + 9] << 16) |
              (buf[xingOffset + 10] << 8) |
              buf[xingOffset + 11];
          final seconds = frames * samplesPerFrame / sampleRate;
          return Duration(milliseconds: (seconds * 1000).round());
        }
      }
    }

    // 4) CBR：用码率估算（按首帧码率恒定）。
    final audioBytes = fileLength - audioStart;
    final seconds = audioBytes * 8 / (bitrate * 1000);
    return Duration(milliseconds: (seconds * 1000).round());
  } catch (_) {
    return null;
  } finally {
    await raf?.close();
  }
}

int? _bitrate(bool mpeg1, int index) {
  const v1 = [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320];
  const v2 = [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160];
  final table = mpeg1 ? v1 : v2;
  if (index <= 0 || index >= table.length) return null;
  return table[index];
}

int? _sampleRate(int versionBits, int index) {
  const mpeg1 = [44100, 48000, 32000];
  const mpeg2 = [22050, 24000, 16000];
  const mpeg25 = [11025, 12000, 8000];
  if (index < 0 || index > 2) return null;
  switch (versionBits) {
    case 3:
      return mpeg1[index];
    case 2:
      return mpeg2[index];
    case 0:
      return mpeg25[index];
    default:
      return null;
  }
}
