import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:music/utils/mp3_duration.dart';

void main() {
  test('reads duration from a Xing (VBR) header', () async {
    final bytes = Uint8List(200);
    // MPEG1 Layer3 frame header: FF FB 90 00
    // 0xFB -> MPEG1, Layer III; 0x90 -> bitrate idx 9 (128k), samplerate idx 0 (44100)
    bytes[0] = 0xFF;
    bytes[1] = 0xFB;
    bytes[2] = 0x90;
    bytes[3] = 0x00; // stereo -> side info 32 bytes
    // "Xing" at offset 4 + 32 = 36
    bytes[36] = 0x58; // X
    bytes[37] = 0x69; // i
    bytes[38] = 0x6E; // n
    bytes[39] = 0x67; // g
    // flags field (big-endian) at 40..43, frames flag = 0x01
    bytes[43] = 0x01;
    // frame count = 1000 at 44..47
    bytes[44] = 0x00;
    bytes[45] = 0x00;
    bytes[46] = 0x03;
    bytes[47] = 0xE8;

    final dir = await Directory.systemTemp.createTemp('mp3dur');
    final file = File('${dir.path}/sample.mp3');
    await file.writeAsBytes(bytes);

    final duration = await readMp3Duration(file.path);

    await dir.delete(recursive: true);

    // 1000 frames * 1152 samples / 44100 Hz ≈ 26.122 s
    expect(duration, isNotNull);
    expect(duration!.inMilliseconds, closeTo(26122, 5));
  });

  test('returns null for a non-mp3 file', () async {
    final dir = await Directory.systemTemp.createTemp('mp3dur');
    final file = File('${dir.path}/notmusic.bin');
    await file.writeAsBytes(Uint8List.fromList(List.filled(300, 0x00)));

    final duration = await readMp3Duration(file.path);

    await dir.delete(recursive: true);
    expect(duration, isNull);
  });
}
