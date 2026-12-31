import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:musync_and/dtos/download_video_dto.dart';
import 'package:musync_and/helpers/download_helper.dart';
import 'package:musync_and/helpers/menu_helper.dart';
import 'package:musync_and/helpers/preferences_helper.dart';
import 'package:musync_and/themes.dart';
import 'package:musync_and/widgets/popup/popup_add.dart';
import 'package:musync_and/widgets/popup/popup_modules/input_text_popup_module.dart';
import 'package:musync_and/helpers/audio_player_helper.dart';

class DownloadPage extends StatefulWidget {
  const DownloadPage({super.key});

  @override
  State<DownloadPage> createState() => _DownloadPageState();
}

class _DownloadPageState extends State<DownloadPage> {
  bool _isLoggedIn = false;

  bool _btnDownloadActv = true;
  bool _isLoadingVideos = false;

  List<Map<String, dynamic>> videos = [];

  @override
  void initState() {
    super.initState();
    initAsync();

    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }

  Future<void> initAsync() async {
    final playlistUrl = await PreferencesHelper.getDefaultYtbPlaylist();
    final directory = await PreferencesHelper.getDownloadDirectory();
    DownloadSpecs.instance.setDirectory(directory);

    if (!mounted) return;
    if (directory == '')  askForDirectory();

    carregarPlaylist(playlistUrl);
  }

  void askForDirectory() {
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

  Future<void> carregarPlaylist(String url) async {
    if (url.trim().isEmpty) {
      _isLoadingVideos = false;
      videos = [];
      if (mounted) setState(() {});
      return;
    }

    _isLoadingVideos = true;
    videos = [];
    if (mounted) setState(() {});

    try {
      final resultado = await DownloadSpecs.instance.fetchVideos(url);

      videos =
          resultado
              .map((video) => {'video': video, 'selected': false})
              .toList();
      if (mounted) setState(() {});
    } catch (_) {
      DownloadSpecs.instance.situacao.value =
      'Não foi possível carregar o vídeo ou playlist. '
          'Confira o link e tente novamente.';
    } finally {
      _isLoadingVideos = false;
      if (mounted) setState(() {});
    }
  }

  List<DownloadVideoDto> get _videosToDownload {
    return videos
        .where((video) => video['selected'] == true)
        .map((video) => video['video'] as DownloadVideoDto)
        .toList();
  }

  String _formatViewCount(int count) {
    if (count >= 1000000) {
      final value = count / 1000000;
      return '${value.toStringAsFixed(value >= 10 ? 0 : 1)} mi visualizações';
    }
    if (count >= 1000) {
      final value = count / 1000;
      return '${value.toStringAsFixed(value >= 10 ? 0 : 1)} mil visualizações';
    }
    return '$count visualizações';
  }

  Future<void> _showDownloadSelection() async {
    final selectedVideos = _videosToDownload;

    if (selectedVideos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Selecione vídeos para baixar.')));
      return;
    }

    await showDownloadVideosMenu(context, selectedVideos);
  }

  Future<void> _showYoutubeLoginPopup() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final colors = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          icon: Icon(Icons.account_circle_outlined, color: colors.primary),
          title: const Text('Entrar com o YouTube'),
          content: const Text(
            'Conecte sua conta Google para usar sua sessão do YouTube nos downloads.',
            textAlign: TextAlign.center,
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'A conexão OAuth com o Google ainda não foi configurada.',
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.login),
              label: const Text('Continuar com Google'),
            ),
          ],
        );
      },
    );
  }

  Widget listarVideos() {
    if (_isLoadingVideos) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              'Procurando playlist definida...',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      );
    }

    if (videos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            'Adicione uma playlist padrão nas configurações ou faça uma pesquisa para exibir vídeos',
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
            height: 84,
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
                  vertical: 4,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Image.network(
                        'https://img.youtube.com/vi/${video.id}/hqdefault.jpg',
                        width: 120,
                        height: 68,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          width: 120,
                          height: 68,
                          color: Theme.of(context).colorScheme.surfaceContainerHighest,
                          child: Icon(
                            Icons.smart_display_outlined,
                            size: 36,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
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
                            maxLines: 1,
                          ),
                          if (video.duration != null || video.viewCount != null)
                            Text(
                              [
                                if (video.duration != null)
                                  formatDuration(
                                    video.duration!,
                                    video.duration!.inHours > 0,
                                  ),
                                if (video.viewCount != null)
                                  _formatViewCount(video.viewCount!),
                              ].join('  •  '),
                              style: TextStyle(
                                fontSize: 10,
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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

  void pressBtnDownload() async {
    if (!_btnDownloadActv) return;

    setState(() => _btnDownloadActv = false);

    final videosEscolhidos =
        videos
            .where((v) => v['selected'] == true)
            .map<DownloadVideoDto>((v) => v['video'] as DownloadVideoDto)
            .toList();

    try {
      if (videosEscolhidos.isEmpty) {
        throw StateError('Selecione vídeos antes de iniciar o download.');
      }

      final toDownload = videosEscolhidos.reversed.toList();
      await DownloadSpecs.instance.configurarDownloads(toDownload);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of( context).showSnackBar(SnackBar(content: Text('Falha no download: $e')));
      }
    } finally {
      if (mounted) setState(() => _btnDownloadActv = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'MUSYNC DOWNLOAD',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Conta do YouTube',
            onSelected: (action) {
              if (action == 'login') {
                _showYoutubeLoginPopup();
              } else {
                setState(() => _isLoggedIn = false);
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: _isLoggedIn ? 'logout' : 'login',
                child: Row(
                  children: [
                    Icon(_isLoggedIn ? Icons.logout : Icons.login),
                    const SizedBox(width: 10),
                    Text(_isLoggedIn ? 'Deslogar' : 'Logar'),
                  ],
                ),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: CircleAvatar(
                child: Icon(_isLoggedIn ? Icons.person : Icons.person_outline),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                children: [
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
            bottom: 88,
            right: 16,
            child: ElevatedButton(
              onPressed: _showDownloadSelection,
              style: ButtonStyle(
                shape: WidgetStateProperty.all(const CircleBorder()),
                padding: WidgetStateProperty.all(const EdgeInsets.all(12)),
                backgroundColor: WidgetStateProperty.all(
                  Theme.of(context).colorScheme.primary,
                ),
                foregroundColor: WidgetStateProperty.all(
                  Theme.of(context).colorScheme.surfaceContainerLow,
                ),
                elevation: WidgetStateProperty.all(3),
              ),
              child: const Icon(Icons.playlist_add_check),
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
                      : Theme.of(context).extension<CustomColors>()!.disabledBack,
                ),
                foregroundColor: WidgetStateProperty.all(
                  _btnDownloadActv
                      ? Theme.of(context).colorScheme.surfaceContainerLow
                      : Theme.of(context).extension<CustomColors>()!.disabledText,
                ),
                elevation: WidgetStateProperty.all(_btnDownloadActv ? 3 : 0),
              ),
              child: const Icon(Icons.download),
            ),
          ),
        ],
      ),
    );
  }
}
