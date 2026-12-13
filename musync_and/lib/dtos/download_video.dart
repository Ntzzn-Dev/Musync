import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class DownloadVideo {
  const DownloadVideo({
    required this.id,
    required this.title,
    required this.author,
    this.uploadDate,
  });

  factory DownloadVideo.fromYoutube(Video video) {
    return DownloadVideo(
      id: video.id.value,
      title: video.title,
      author: video.author,
      uploadDate: video.uploadDate,
    );
  }

  final String id;
  final String title;
  final String author;
  final DateTime? uploadDate;
}
