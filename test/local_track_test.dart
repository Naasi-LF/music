import 'package:flutter_test/flutter_test.dart';
import 'package:music/models/local_track.dart';

void main() {
  test('formats local MP3 file sizes for the library', () {
    const smallTrack = LocalTrack(
      id: 'small',
      path: '/music/small.mp3',
      title: 'Small',
      fileName: 'small.mp3',
      fileSize: 512 * 1024,
    );
    const largeTrack = LocalTrack(
      id: 'large',
      path: '/music/large.mp3',
      title: 'Large',
      fileName: 'large.mp3',
      fileSize: 12 * 1024 * 1024,
    );

    expect(smallTrack.sizeLabel, '512 KB');
    expect(largeTrack.sizeLabel, '12 MB');
    expect(LocalTrack.fromJson(largeTrack.toJson()).fileName, 'large.mp3');
  });
}
