import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:musync_and/dtos/download_video_dto.dart';
import 'package:musync_and/helpers/download_helper.dart';
import 'package:musync_and/helpers/preferences_helper.dart';
import 'package:musync_and/themes.dart';
import 'package:musync_and/widgets/popup/popup_add.dart';
import 'package:musync_and/widgets/popup/popup_modules/input_text_popup_module.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:musync_and/helpers/audio_player_helper.dart';
import 'package:http/http.dart' as http;

class DownloadPage extends StatefulWidget {
  const DownloadPage({super.key});

  @override
  State<DownloadPage> createState() => _DownloadPageState();
}

class _DownloadPageState extends State<DownloadPage> {
  String url = '';

  bool _btnDownloadActv = true;

  List<Map<String, dynamic>> videos = [];
  final List<String> caminhos =
      mscAudPl.actlist.songsAll
          .map((item) => item.extras?['path'] as String?)
          .where((path) => path != null)
          .cast<String>()
          .toList();

  @override
  void initState() {
    super.initState();
    initAsync();

    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }

  void initAsync() async {
    WidgetsFlutterBinding.ensureInitialized();

    url = await PreferencesHelper.getDefaultYtbPlaylist();
    String directory = await PreferencesHelper.getDownloadDirectory();
    DownloadSpecs.instance.setDirectory(directory);

    if (directory == '' && mounted) {
      popupAdd(
        context,
        title: 'Adicione um diretório padrão para musicas baixadas',
        modules: [
          InputTextModule(title: 'Caminho', required: true),
        ],
        onConfirm: (values) async {
          final selectedDirectory = values[0].trim();
          DownloadSpecs.instance.setDirectory(selectedDirectory);
          await PreferencesHelper.setDownloadDirectory(selectedDirectory);
        },
      );
    }

    setState(() {
      _btnDownloadActv = true;
    });

    procurarPlaylist(url);
  }

  Future<void> procurarPlaylist(
    String url, {
    bool selecionarVideoUnico = false,
  }) async {
    DownloadSpecs.instance.searchedVideo = null;
    videos = [];
    if (mounted) setState(() {});

    try {
      final resultado = await DownloadSpecs.instance.fetchVideos(url);

      if (selecionarVideoUnico && resultado.length == 1) {
        final video = resultado.single;
        DownloadSpecs.instance.titleAtual.value = video.title;
        DownloadSpecs.instance.authorAtual.value = video.author;
        DownloadSpecs.instance.searchedVideo = video;
        DownloadSpecs.instance.situacao.value =
            'Situação: Música pronta para baixar.';
        if (mounted) setState(() {});
        return;
      }

      videos =
          resultado
              .map((video) => {'video': video, 'selected': false})
              .toList();
      if (mounted) setState(() {});
    } catch (_) {
      DownloadSpecs.instance.situacao.value =
          'Não foi possível carregar o vídeo ou playlist. '
          'Confira o link e tente novamente.';
    }
  }

  final textController = TextEditingController();
  final padding = const EdgeInsets.all(8.0);

  Future<void> buscarVideo(String link) async {
    if (link.trim().isEmpty) return;
    try {
      DownloadSpecs.instance.situacao.value = 'Situação: Carregando.';

      url = link;

      DownloadSpecs.instance.searchedVideo = null;
      videos = [];
      if (mounted) setState(() {});

      final video = await _videoFromOEmbed(link);

      DownloadSpecs.instance.titleAtual.value = video.title;
      DownloadSpecs.instance.authorAtual.value = video.author;
      DownloadSpecs.instance.searchedVideo = video;
      DownloadSpecs.instance.situacao.value =
          'Situação: Música pronta para baixar.';
      if (mounted) setState(() {});
    } catch (_) {
      await procurarPlaylist(link, selecionarVideoUnico: true);
    }
  }

  Widget listarVideos() {
    if (videos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            'Adicione uma playlist padrão nas configurações para exibir seus vídeos aqui',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 16,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      itemCount: videos.length,
      itemBuilder: (context, index) {
        final video = videos[index]['video'] as DownloadVideoDto;
        final title = video.title;
        final canal = video.author;

        List<Widget> children = [];

        if (index % 10 == 0) {
          children.add(
            Container(
              height: 30,
              width: double.infinity,
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.centerLeft,
              child: Text(
                '$index',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          );
        }
        children.add(
          Container(
            color:
                videos[index]['selected']
                    ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.1)
                    : null,
            height: 78,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () {
                setState(() {
                  videos[index]['selected'] = !videos[index]['selected'];
                });
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 10,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: Image.network(
                        'https://img.youtube.com/vi/${video.id}/hqdefault.jpg',
                        width: 60,
                        height: 60,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                            softWrap: true,
                            overflow: TextOverflow.ellipsis,
                            maxLines: 2,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            canal,
                            style: TextStyle(
                              fontSize: 10,
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                            softWrap: true,
                            overflow: TextOverflow.ellipsis,
                            maxLines: 3,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        );
      },
    );
  }

  Future<void> pedirPermissaoStorage() async {
    var status = await Permission.storage.request();
    if (!status.isGranted) {
      throw Exception('Permissão de armazenamento não concedida');
    }
  }

  String preferidaOuSafe(String? preferida, String safe) {
    return (preferida != null && preferida.trim().isNotEmpty)
        ? preferida
        : safe;
  }

  void pressBtnDownload() async {
    if (!_btnDownloadActv) return;

    setState(() => _btnDownloadActv = false);

    final videosEscolhidos =
        videos
            .where((v) => v['selected'] == true)
            .map<DownloadVideoDto>((v) => v['video'] as DownloadVideoDto)
            .toList();

    final videoPesquisado = DownloadSpecs.instance.searchedVideo;

    try {
      if (videosEscolhidos.isEmpty && videoPesquisado == null) {
        throw StateError(
          'Pesquise ou selecione vídeos antes de iniciar o download.',
        );
      }

      final paraBaixar =
          videosEscolhidos.isNotEmpty
              ? videosEscolhidos.reversed.toList()
              : [videoPesquisado!];
      await DownloadSpecs.instance.configurarDownloads(paraBaixar);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Falha no download: $e')));
      }
    } finally {
      if (mounted) setState(() => _btnDownloadActv = true);
    }
  }

  Future<DownloadVideoDto> _videoFromOEmbed(String videoUrl) async {
    final id = _extractVideoId(videoUrl);
    final endpoint = Uri.https('www.youtube.com', '/oembed', {
      'url': 'https://www.youtube.com/watch?v=$id',
      'format': 'json',
    });

    final response = await http
        .get(endpoint)
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('O YouTube não retornou os dados públicos deste vídeo.');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final title = data['title'] as String?;
    final author = data['author_name'] as String?;
    if (title == null || author == null) {
      throw const FormatException('Resposta oEmbed sem título ou canal.');
    }

    return DownloadVideoDto(id: id, title: title, author: author);
  }

  String _extractVideoId(String videoUrl) {
    final uri = Uri.tryParse(videoUrl.trim());
    String? id;

    if (uri != null && uri.hasAuthority) {
      id = uri.queryParameters['v'];
      if (id == null && uri.host.toLowerCase() == 'youtu.be') {
        if (uri.pathSegments.isNotEmpty) id = uri.pathSegments.first;
      }
      if (id == null) {
        final segments = uri.pathSegments;
        for (final marker in ['embed', 'shorts', 'live', 'v']) {
          final markerIndex = segments.indexOf(marker);
          if (markerIndex >= 0 && markerIndex + 1 < segments.length) {
            id = segments[markerIndex + 1];
            break;
          }
        }
      }
    } else {
      id = videoUrl.trim();
    }

    if (id == null || !RegExp(r'^[\w-]{11}$').hasMatch(id)) {
      throw const FormatException('O link não contém um ID de vídeo válido.');
    }
    return id;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'MUSYNC DOWNLOAD',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
      ),
      body: Stack(
        children: [
          Center(
            child: Padding(
              padding: padding,
              child: Column(
                children: [
                  Padding(
                    padding: padding,
                    child: Column(
                      children: [
                        ValueListenableBuilder<String>(
                          valueListenable: DownloadSpecs.instance.titleAtual,
                          builder: (context, title, _) {
                            /*return Player.titleText(
                              "DESATIVADO TEMPORÁRIAMENTE",
                              20,
                            );*/
                            return titleText(title, 20);
                          },
                        ),
                        ValueListenableBuilder<String>(
                          valueListenable: DownloadSpecs.instance.authorAtual,
                          builder: (context, artist, _) {
                            return Text(
                              artist,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 15,
                                fontStyle: FontStyle.italic,
                              ),
                            );
                          },
                        ),
                        ValueListenableBuilder<String>(
                          valueListenable: DownloadSpecs.instance.situacao,
                          builder: (context, stt, _) {
                            return Text(
                              stt,
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 15),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: padding,
                    child: TextField(
                      controller: textController,
                      decoration: InputDecoration(
                        contentPadding: padding,
                        hintText: 'Colar URL (vídeo ou playlist)',
                        suffixIcon: IconButton(
                          onPressed: () async {
                            setState(() => url = textController.text.trim());
                            await buscarVideo(url);
                          },
                          icon: Icon(Icons.search),
                        ),
                      ),
                      onSubmitted: (value) async {
                        setState(() => url = value.trim());
                        await buscarVideo(value.trim());
                      },
                    ),
                  ),
                  ValueListenableBuilder<double>(
                    valueListenable: DownloadSpecs.instance.progressAtual,
                    builder: (context, pgr, _) {
                      if (pgr == 0.0) {
                        return SizedBox.shrink();
                      } else {
                        return Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 16,
                            ),
                            margin: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Theme.of(context).colorScheme.primary,
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.12),
                                  blurRadius: 8,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${pgr.toStringAsFixed(1)}%',
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: Theme.of(context).colorScheme.primary,
                                  ),
                                ),
                                if (pgr.toStringAsFixed(0) == '100')
                                  Text(
                                    'Download Concluído',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontStyle: FontStyle.italic,
                                      color: Theme.of(context).colorScheme.primary,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      }
                    },
                  ),
                  Expanded(
                    child: Container(
                      padding: EdgeInsets.only(top: 10, bottom: 10),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceContainerLow,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(10),
                        ),
                      ),
                      child: listarVideos(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: 16,
            right: 16,
            child: ElevatedButton(
              onPressed: pressBtnDownload,
              style: ButtonStyle(
                shape: WidgetStateProperty.all(const CircleBorder()),
                padding: WidgetStateProperty.all(const EdgeInsets.all(20)),
                backgroundColor: WidgetStateProperty.all(
                  _btnDownloadActv
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(
                        context,
                      ).extension<CustomColors>()!.disabledBack,
                ),
                foregroundColor: WidgetStateProperty.all(
                  _btnDownloadActv
                      ? Theme.of(context).colorScheme.surfaceContainerLow
                      : Theme.of(
                        context,
                      ).extension<CustomColors>()!.disabledText,
                ),
                elevation: WidgetStateProperty.all(_btnDownloadActv ? 3 : 0),
              ),
              child: Icon(Icons.download),
            ),
          ),
        ],
      ),
    );
  }
}
