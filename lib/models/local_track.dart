class LocalTrack {
  const LocalTrack({
    required this.id,
    required this.path,
    required this.title,
    required this.fileName,
    required this.fileSize,
    this.duration,
  });

  final String id;
  final String path;
  final String title;
  final String fileName;
  final int fileSize;
  final Duration? duration;

  factory LocalTrack.fromJson(Map<String, dynamic> json) {
    final durationMilliseconds = json['durationMilliseconds'] as int?;
    return LocalTrack(
      id: json['id'] as String,
      path: json['path'] as String,
      title: json['title'] as String,
      fileName: json['fileName'] as String,
      fileSize: json['fileSize'] as int,
      duration: durationMilliseconds == null
          ? null
          : Duration(milliseconds: durationMilliseconds),
    );
  }

  String get sizeLabel {
    final megabytes = fileSize / (1024 * 1024);
    if (megabytes < 1) {
      return '${(fileSize / 1024).round()} KB';
    }
    return '${megabytes.toStringAsFixed(megabytes >= 10 ? 0 : 1)} MB';
  }

  LocalTrack copyWith({Duration? duration}) {
    return LocalTrack(
      id: id,
      path: path,
      title: title,
      fileName: fileName,
      fileSize: fileSize,
      duration: duration ?? this.duration,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'path': path,
      'title': title,
      'fileName': fileName,
      'fileSize': fileSize,
      'durationMilliseconds': duration?.inMilliseconds,
    };
  }
}
