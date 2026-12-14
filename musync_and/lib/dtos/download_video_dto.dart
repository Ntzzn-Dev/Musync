class DownloadVideoDto {
  const DownloadVideoDto({
    required this.id,
    required this.title,
    required this.author,
    this.uploadDate,
  });

  factory DownloadVideoDto.fromYtDlp(Map<String, dynamic> data) {
    final id = data['id']?.toString();
    if (id == null || id.isEmpty) {
      throw const FormatException(
        'yt-dlp retornou um vídeo sem identificador.',
      );
    }

    final title = (data['title'] ?? data['fulltitle'] ?? id).toString();
    final artist = (data['channel'] ?? data['uploader'] ?? data['creator'] ?? '')
        .toString();
    final uploadDate = _parseUploadDate(data['upload_date']);

    return DownloadVideoDto(
      id: id,
      title: title,
      author: artist,
      uploadDate: uploadDate,
    );
  }

  final String id;
  final String title;
  final String author;
  final DateTime? uploadDate;
}

DateTime? _parseUploadDate(dynamic value) {
  if (value == null) {
    return null;
  }

  final date = value.toString();
  if (date.length != 8) {
    return DateTime.tryParse(date);
  }

  return DateTime.tryParse(
    '${date.substring(0, 4)}-${date.substring(4, 6)}-${date.substring(6, 8)}',
  );
}
