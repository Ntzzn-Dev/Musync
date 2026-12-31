import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audiotags/audiotags.dart';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:musync_and/dtos/download_video_dto.dart';
import 'package:musync_and/helpers/enum_helpers.dart';
import 'package:musync_and/services/fetch_songs.dart';
import 'package:musync_and/services/playlists.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:http/http.dart' as http;
import 'package:musync_and/helpers/audio_player_helper.dart';

const _youtubeDownloadChannel = MethodChannel(
  'br.com.nathandv.musync_and/youtube_download',
);
const _youtubeProgressChannel = EventChannel(
  'br.com.nathandv.musync_and/youtube_progress',
);

class DownloadSpecs {
  DownloadSpecs._internal();
  static final DownloadSpecs instance = DownloadSpecs._internal();

  ValueNotifier<double> progressAtual = ValueNotifier(0);
  final ValueNotifier<String?> currentVideoId = ValueNotifier(null);
  final ValueNotifier<Set<String>> completedVideoIds = ValueNotifier({});
  String? _activeYtDlpProcessId;
  bool _cancelRequested = false;
  List<DownloadVideoDto> videos = [];
  DownloadVideoDto? searchedVideo;
  int qntDownloads = 0;
  ValueNotifier<String> situacao = ValueNotifier('Situação: Em espera.');
  ValueNotifier<String> titleAtual = ValueNotifier('Titulo');
  ValueNotifier<String> authorAtual = ValueNotifier('Artista');
  ValueNotifier<DownloadStates> isDownloading = ValueNotifier(
    DownloadStates.waiting,
  );

  String directory = '';
  double incremento = 100 / 6;
  static const Duration progressTimeout = Duration(seconds: 90);

  void setDirectory(String dir) {
    directory = dir;
  }

  Future<void> cancelDownloads() async {
    if (isDownloading.value != DownloadStates.downloading) return;

    _cancelRequested = true;
    situacao.value = 'Situação: Cancelando download atual...';

    final processId = _activeYtDlpProcessId;
    if (processId != null) {
      try {
        await _youtubeDownloadChannel.invokeMethod<bool>('cancelDownload', {
          'processId': processId,
        });
      } catch (error) {
        log('Falha ao cancelar o processo yt-dlp', error: error);
      }
      return;
    }

    await FFmpegKit.cancel();
  }

  Future<List<DownloadVideoDto>> fetchVideos(String url) async {
    final processId = 'metadata_${DateTime.now().microsecondsSinceEpoch}';
    try {
      final rawJson = await _youtubeDownloadChannel
          .invokeMethod<String>('fetchVideos', {
            'url': url,
            'processId': processId,
          })
          .timeout(const Duration(seconds: 45));
      if (rawJson == null || rawJson.isEmpty) {
        throw const FormatException('yt-dlp não retornou dados de vídeos.');
      }

      final decoded = jsonDecode(rawJson);
      if (decoded is! Map) {
        throw const FormatException('Resposta inesperada do yt-dlp.');
      }

      final playlist = Map<String, dynamic>.from(decoded);
      final entries = playlist['entries'];
      final rawEntries = entries is List ? entries : [playlist];
      final videos =
          rawEntries
              .whereType<Map>()
              .where((entry) => entry['id'] != null)
              .map(
                (entry) =>
                    DownloadVideoDto.fromYtDlp(Map<String, dynamic>.from(entry)),
              )
              .toList();

      if (videos.isEmpty) {
        throw const FormatException(
          'A playlist não contém vídeos disponíveis.',
        );
      }
      return videos;
    } on TimeoutException {
      try {
        await _youtubeDownloadChannel.invokeMethod<bool>('cancelDownload', {
          'processId': processId,
        });
      } catch (_) {}
      throw TimeoutException('A busca por vídeos excedeu 45 segundos.');
    }
  }

  // init
  Future<void> configurarDownloads(List<DownloadVideoDto> newVideos) async {
    videos = newVideos;
    qntDownloads = newVideos.length;
    situacao.value = 'Situação: Em espera.';
    try {
      await startDownloads();
    } catch (e, stackTrace) {
      log(
        'Falha ao baixar música do YouTube',
        error: e,
        stackTrace: stackTrace,
      );
      situacao.value = 'Falha no download: $e';
      progressAtual.value = 0;
      currentVideoId.value = null;
      isDownloading.value = DownloadStates.waiting;
      Error.throwWithStackTrace(Exception(e), stackTrace);
    }
  }

  void finish() {
    videos = [];
    searchedVideo = null;
    qntDownloads = 0;
    situacao.value = 'Situação: Em espera.';
    isDownloading.value = DownloadStates.waiting;
    titleAtual.value = 'Titulo';
    authorAtual.value = 'Artista';
    progressAtual.value = 0;
    currentVideoId.value = null;
    completedVideoIds.value = {};
  }

  Future<void> startDownloads() async {
    directory = _resolveDownloadDirectory().path;
    _cancelRequested = false;
    isDownloading.value = DownloadStates.downloading;
    completedVideoIds.value = {};

    int qnt = 0;
    situacao.value = 'Situação: 0/${videos.length} Baixados';

    for (var video in videos) {
      if (_cancelRequested) break;
      currentVideoId.value = video.id;
      titleAtual.value = video.title;
      authorAtual.value = video.author;

      try {
        await baixarAudio(video, video.title, video.author);
      } catch (_) {
        if (_cancelRequested) break;
        rethrow;
      }

      if (_cancelRequested) break;
      qnt++;
      completedVideoIds.value = {...completedVideoIds.value, video.id};
      situacao.value = 'Situação: $qnt/${videos.length} Baixados';
    }

    currentVideoId.value = null;

    if (_cancelRequested) {
      videos = [];
      progressAtual.value = 0;
      _cancelRequested = false;
      situacao.value = 'Situação: Downloads cancelados.';
      isDownloading.value = DownloadStates.waiting;
      return;
    }
    isDownloading.value = DownloadStates.finished;
  }

  void atualizarProgresso(ValueNotifier<double> p) {
    if (p.value >= 100) {
      p.value = 0;
    }
    p.value = p.value + incremento;
  }

  Future<void> accessStorage() async {
    var status = await Permission.manageExternalStorage.request();

    if (!status.isGranted) {
      await openAppSettings();
    }
  }

  Future<void> baixarAudio(
    DownloadVideoDto video,
    String title,
    String artist,
  ) async {
    if (_cancelRequested) return;
    directory = _resolveDownloadDirectory().path;
    await accessStorage();
    if (_cancelRequested) return;

    progressAtual.value = 0.1;
    progressAtual.value = 0;
    atualizarProgresso(progressAtual);

    if (!directory.endsWith('/')) directory += '/';

    await Directory(directory).create(recursive: true);

    final safeTitle = title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final videoId = video.id;

    final mp3TempPath = '$directory$safeTitle.download.part.mp3';
    final mp3path = '$directory$safeTitle.mp3';
    String? sourcePath;
    try {
      sourcePath = await _downloadWithYtDlp(videoId);

      await convertWebmToMp3(sourcePath, mp3TempPath);

      await File(mp3TempPath).rename(mp3path);
    } catch (_) {
      _cleanPartialFailedDownloads(sourcePath, mp3TempPath, videoId);

      if (!_cancelRequested) {
        final completed = File(mp3path);
        if (await completed.exists()) await completed.delete();
      }
      progressAtual.value = 0;

      rethrow;
    }

    atualizarProgresso(progressAtual);

    final url = await fetchThumbnailUrl(video.id);
    final img = await fetchThumbnailPicture(url);

    atualizarProgresso(progressAtual);

    await Playlists.editarTags(mp3path, {
      'title': title,
      'trackArtist': artist,
      'year': video.uploadDate?.year,
      'pictures': img,
    });
    atualizarProgresso(progressAtual);

    final song = await waitForMediaStore(mp3path);

    if (song != null) {
      final fileStat = await File(mp3path).stat();
      final lastModified = fileStat.modified.toIso8601String();

      final musicBaixada = MediaItem(
        id: song.uri!,
        title: song.title,
        artist: song.artist,
        album: song.album,
        genre: song.genre,
        duration: Duration(milliseconds: song.duration ?? 0),
        artUri: Uri.parse(url),

        extras: {'lastModified': lastModified, 'path': song.data},
      );

      mscAudPl.actlist.addDownloadedSong(musicBaixada, song.data);
    }

    await Playlists.atualizarNoMediaStore(mp3path);
    atualizarProgresso(progressAtual);
  }

  Directory _resolveDownloadDirectory() {
    final configuredPath = directory.trim();
    if (configuredPath.isEmpty || !Directory(configuredPath).isAbsolute) {
      throw StateError('Configure um caminho absoluto para os downloads.');
    }

    final outputDirectory = Directory(configuredPath);
    final rootDirectory = Directory(Platform.pathSeparator);
    if (outputDirectory.absolute.path == rootDirectory.absolute.path) {
      throw StateError(
        'A raiz do dispositivo não pode ser usada para downloads.',
      );
    }

    return outputDirectory;
  }

  void _cleanPartialFailedDownloads(
    String? sourcePath,
    String mp3TempPath,
    String videoId,
  ) async {
    for (final partialPath in [
      sourcePath,
      mp3TempPath,
      ...Directory(directory)
          .listSync()
          .whereType<File>()
          .where((file) => file.path.contains('.musync_$videoId.'))
          .map((file) => file.path),
    ]) {
      if (partialPath == null) continue;
      final partial = File(partialPath);
      if (await partial.exists()) await partial.delete();
    }
  }

  Future<String> _downloadWithYtDlp(String videoId) async {
    final processId = '${DateTime.now().microsecondsSinceEpoch}_$videoId';
    _activeYtDlpProcessId = processId;
    var lastProgress = '';
    Timer? stalledTimer;
    var cancelledForStall = false;

    void resetStallTimer() {
      stalledTimer?.cancel();
      stalledTimer = Timer(progressTimeout, () async {
        cancelledForStall = true;
        await _youtubeDownloadChannel.invokeMethod<bool>('cancelDownload', {
          'processId': processId,
        });
      });
    }

    resetStallTimer();

    final subscription = _youtubeProgressChannel
        .receiveBroadcastStream()
        .listen(
          (dynamic event) {
            if (event is! Map || event['processId'] != processId) {
              return;
            }

            final value = (event['progress'] as num?)?.toDouble();
            if (value == null) {
              return;
            }

            final visibleProgress = value.toStringAsFixed(1);
            if (visibleProgress != lastProgress) {
              lastProgress = visibleProgress;
              resetStallTimer();
            }
            progressAtual.value = (100 / 6) + (100 / 6) * (value / 100);
          },
          onError:
              (Object error) => log('yt-dlp progress channel error: $error'),
        );

    try {
      final sourcePath = await _youtubeDownloadChannel
          .invokeMethod<String>('downloadAudio', {
            'url': 'https://www.youtube.com/watch?v=$videoId',
            'directory': directory,
            'processId': processId,
          })
          .timeout(progressTimeout * 20);
      if (sourcePath == null || sourcePath.isEmpty) {
        throw Exception('yt-dlp não retornou o arquivo baixado.');
      }
      return sourcePath;
    } on TimeoutException {
      await _youtubeDownloadChannel.invokeMethod<bool>('cancelDownload', {
        'processId': processId,
      });
      throw TimeoutException('O download excedeu o limite de tempo.');
    } on PlatformException catch (error) {
      if (cancelledForStall) {
        throw TimeoutException(
          'O progresso ficou parado por 90 segundos; download cancelado.',
        );
      }
      throw Exception(error.message ?? error.code);
    } finally {
      stalledTimer?.cancel();
      await subscription.cancel();
      if (_activeYtDlpProcessId == processId) {
        _activeYtDlpProcessId = null;
      }
    }
  }

  Future<SongModel?> waitForMediaStore(
    String path, {
    int attempts = 5,
    Duration delay = const Duration(seconds: 1),
  }) async {
    await onAudioQuery.scanMedia(path);

    final nullSong = SongModel({});
    for (int i = 0; i < attempts; i++) {
      final songs = await onAudioQuery.querySongs();
      final song = songs.firstWhere(
        (s) => File(s.data).absolute.path == File(path).absolute.path,
        orElse: () => nullSong,
      );

      if (song != nullSong) return song;

      await Future.delayed(delay);
    }

    return null;
  }

  Future<String> fetchThumbnailUrl(String videoId) async {
    final List<String> res = [
      'maxresdefault.jpg',
      'sddefault.jpg',
      'hqdefault.jpg',
    ];

    for (final r in res) {
      final url = 'https://img.youtube.com/vi/$videoId/$r';
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        return url;
      }
    }
    return '';
  }

  Future<List<Picture>> fetchThumbnailPicture(String videoUrl) async {
    final response = await http.get(Uri.parse(videoUrl));

    if (response.statusCode == 200) {
      return [
        Picture(
          bytes: response.bodyBytes,
          mimeType: MimeType.jpeg,
          pictureType: PictureType.coverFront,
        ),
      ];
    }

    return [];
  }

  Future<void> convertWebmToMp3(String webmpath, String mp3path) async {
    final comando =
        '-i "$webmpath" -vn -acodec libmp3lame -q:a 2 -f mp3 "$mp3path"';

    await FFmpegKit.execute(comando).then((session) async {
      final returnCode = await session.getReturnCode();
      if (ReturnCode.isSuccess(returnCode)) {
        log('Conversão concluída: $mp3path');

        await File(webmpath).delete();
      } else {
        log('Erro ao converter: $returnCode');
        throw Exception(
          'Não foi possível converter o áudio (código $returnCode).',
        );
      }
    });
  }
}
