import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:musync_and/helpers/enum_helpers.dart';
import 'package:musync_and/pages/control_page.dart';
import 'package:musync_and/pages/download_page.dart';
import 'package:musync_and/pages/settings_page.dart';
import 'package:musync_and/database/database_helper.dart';
import 'package:musync_and/helpers/download_helper.dart';
import 'package:musync_and/dtos/download_video_dto.dart';
import 'package:musync_and/services/playlists.dart';
import 'package:musync_and/themes.dart';
import 'package:musync_and/widgets/popup/popup_add.dart';
import 'package:musync_and/widgets/popup/popup_info.dart';
import 'package:musync_and/widgets/popup/popup_list.dart';
import 'package:musync_and/widgets/popup/popup_modules/input_text_popup_module.dart';

List<Widget> reorderMenu({
  required ModeOrderEnum modeAtual,
  required BuildContext context,
  required void Function(ModeOrderEnum) onChange,
}) {
  ButtonStyle? styleFor(ModeOrderEnum mode) {
    return modeAtual == mode
        ? ButtonStyle(backgroundColor: WidgetStatePropertyAll(Theme.of(context).colorScheme.primary,))
        : null;
  }

  Text buildText(String label) {
    return Text(
      label,
      style: TextStyle(
        color: Theme.of(context).extension<CustomColors>()!.textForce,
      ),
    );
  }

  return [
    MenuItemButton(
      style: styleFor(ModeOrderEnum.titleAZ),
      child: buildText('Titulo A - Z'),
      onPressed: () => onChange(ModeOrderEnum.titleAZ),
    ),
    MenuItemButton(
      style: styleFor(ModeOrderEnum.titleZA),
      child: buildText('Titulo Z - A'),
      onPressed: () => onChange(ModeOrderEnum.titleZA),
    ),
    MenuItemButton(
      style: styleFor(ModeOrderEnum.dataAZ),
      child: buildText('Data A - Z'),
      onPressed: () => onChange(ModeOrderEnum.dataAZ),
    ),
    MenuItemButton(
      style: styleFor(ModeOrderEnum.dataZA),
      child: buildText('Data Z - A'),
      onPressed: () => onChange(ModeOrderEnum.dataZA),
    ),
    MenuItemButton(
      style: styleFor(ModeOrderEnum.up),
      child: buildText('Ups'),
      onPressed: () => onChange(ModeOrderEnum.up),
    ),
  ];
}

Future<Playlists?> selectPlaylistMenu(
  BuildContext context,
  Playlists plAtual,
) async {
  List<Playlists> playlists = await DatabaseHelper.instance.searchPlaylists();

  Playlists? pl;

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          return FractionallySizedBox(
            heightFactor: 0.45,
            child: Container(
              padding: const EdgeInsets.only(top: 20),
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: ElevatedButton(
                      onPressed: () {
                        popupAdd(
                          context,
                          title: 'Adicionar Playlist',
                          modules: [
                            InputTextModule(title: 'Título', isTitle: true),
                            InputTextModule(title: 'Subtitulo'),
                          ],
                          onConfirm: (valores) async {
                            DatabaseHelper.instance.insertPlaylist(
                              valores[0],
                              valores[1],
                            );

                            playlists = await DatabaseHelper.instance.searchPlaylists();
                          },
                        );
                      },
                      child: const Text("Adicionar playlist"),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: playlists.length,
                      itemBuilder: (context, index) {
                        final playlist = playlists[index];
                        return Container(
                          color:
                              plAtual.id == playlist.id ?  Theme.of(context).colorScheme.primary : null,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () async {
                              pl = playlist;

                              Navigator.of(context).pop();
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    playlist.title,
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
                                    playlist.subtitle,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: Colors.grey,
                                    ),
                                    softWrap: true,
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 3,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
  return pl;
}

Future<void> showDownloadVideosMenu(
  BuildContext context,
  List<DownloadVideoDto> videos,
) async {
  if (videos.isEmpty) return;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => FractionallySizedBox(
      heightFactor: 0.45,
      child: Container(
        padding: const EdgeInsets.only(top: 20),
        decoration: BoxDecoration(
          color: Theme.of(sheetContext).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  const SizedBox(width: 48),
                  Expanded(
                    child: Text(
                      'Músicas para baixar [${videos.length}]',
                      textAlign: TextAlign.center,
                      style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(sheetContext).colorScheme.primary,
                      ),
                    ),
                  ),
                  ValueListenableBuilder<DownloadStates>(
                    valueListenable: DownloadSpecs.instance.isDownloading,
                    builder: (context, state, _) {
                      if (state != DownloadStates.downloading) {
                        return const SizedBox(width: 48);
                      }
                      return IconButton(
                        tooltip: 'Cancelar downloads',
                        onPressed: DownloadSpecs.instance.cancelDownloads,
                        icon: const Icon(Icons.cancel_outlined),
                      );
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: videos.length,
                itemBuilder: (context, index) {
                  final video = videos[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.network(
                            'https://img.youtube.com/vi/${video.id}/hqdefault.jpg',
                            width: 72,
                            height: 42,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) => Container(
                              width: 72,
                              height: 42,
                              color: Theme.of(context).colorScheme.surfaceContainerHighest,
                              child: Icon(
                                Icons.smart_display_outlined,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                video.title,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                video.author,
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
                        ValueListenableBuilder<Set<String>>(
                          valueListenable:
                              DownloadSpecs.instance.completedVideoIds,
                          builder: (context, completedIds, _) {
                            if (completedIds.contains(video.id)) {
                              return Icon(
                                Icons.download_done_rounded,
                                color: Theme.of(context).colorScheme.primary,
                              );
                            }

                            return ValueListenableBuilder<String?>(
                              valueListenable:
                                  DownloadSpecs.instance.currentVideoId,
                              builder: (context, currentVideoId, _) {
                                if (currentVideoId != video.id) {
                                  return Icon(
                                    Icons.download_rounded,
                                    color: Theme.of(context).colorScheme.primary,
                                  );
                                }

                                return ValueListenableBuilder<double>(
                                  valueListenable:
                                      DownloadSpecs.instance.progressAtual,
                                  builder: (context, progress, _) => SizedBox(
                                    width: 42,
                                    child: Text(
                                      '${progress.round()}%',
                                      textAlign: TextAlign.end,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: Theme.of(context).colorScheme.primary,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ],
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

Future<bool> insertPlaylistMenu(
  BuildContext context,
  List<String> idsMscs,
) async {
  List<Playlists> playlists = await DatabaseHelper.instance.searchPlaylists(
    idsMusic: idsMscs,
  );

  bool escolhido = false;

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          return FractionallySizedBox(
            heightFactor: 0.45,
            child: Container(
              padding: const EdgeInsets.only(top: 20),
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: ElevatedButton(
                      onPressed: () {
                        popupAdd(
                          context,
                          title: 'Adicionar Playlist',
                          modules: [
                            InputTextModule(title: 'Título', isTitle: true),
                            InputTextModule(title: 'Subtitulo'),
                          ],
                          onConfirm: (valores) async {
                            DatabaseHelper.instance.insertPlaylist(
                              valores[0],
                              valores[1],
                            );

                            playlists = await DatabaseHelper.instance.searchPlaylists();
                          },
                        );
                      },
                      child: const Text("Adicionar playlist"),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: playlists.length,
                      itemBuilder: (context, index) {
                        final playlist = playlists[index];
                        return Container(
                          color:
                              playlist.haveMusic ?? false
                                  ? Theme.of(context).colorScheme.primary
                                  : null,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () async {
                              for (String id in idsMscs) {
                                if (playlist.haveMusic ?? false) {
                                  await DatabaseHelper.instance
                                      .removeFromPlaylist(playlist.id, id);
                                } else {
                                  await DatabaseHelper.instance.addToPlaylist(
                                    playlist.id,
                                    id,
                                  );
                                }
                              }

                              setModalState(() {
                                playlists[index] = playlist.copyWith(
                                  haveMusic: !(playlist.haveMusic ?? false),
                                );
                              });

                              escolhido = true;

                              showSnack(
                                '${playlist.haveMusic ?? false ? 'Removido de' : 'Adicionado à'} playlist: ${playlist.title}',
                                context,
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    playlist.title,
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
                                    playlist.subtitle,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: Colors.grey,
                                    ),
                                    softWrap: true,
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 3,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  return escolhido;
}

Widget searchMenu(
  BuildContext context,
  TextEditingController searchController, {
  void Function(String)? onChanged,
  void Function()? onClear,
  void Function()? onScrollToCurrent,
}) {
  return Container(
    color: Theme.of(context).extension<CustomColors>()!.backgroundForce,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      child: Row(
        children: [
          if (onScrollToCurrent != null)
            IconButton(
              onPressed: onScrollToCurrent,
              icon: const Icon(Icons.my_location),
              color: Theme.of(context).colorScheme.primary,
              visualDensity: VisualDensity.compact,
            ),
          Expanded(
            child: TextField(
              controller: searchController,
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).extension<CustomColors>()!.textForce,
              ),
              decoration: const InputDecoration(
                labelText: 'Pesquisa',
                contentPadding: EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 12,
                ),
              ),
              onChanged: onChanged,
            ),
          ),
          GestureDetector(
            onTap: () {
              FocusScope.of(context).requestFocus(FocusNode());
              searchController.clear();
              onClear?.call();
            },
            child: SizedBox(
              width: 30,
              child: Icon(
                Icons.close,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Widget downloadVisualizerMenu({required void Function() onFinalize}) {
  return ValueListenableBuilder<DownloadStates>(
    valueListenable: DownloadSpecs.instance.isDownloading,
    builder: (context, downState, child) {
      switch (downState) {
        case DownloadStates.downloading:
          return ElevatedButton(
            onPressed: () async {
              popupList(
                context,
                'Fazendo Downloads ',
                [
                  InfoItem(
                    info: 'Situação',
                    value:
                        DownloadSpecs.instance.situacao.value.split(
                          'Situação: ',
                        )[1],
                  ),
                  InfoItem(
                    info: 'Musica Atual',
                    value: DownloadSpecs.instance.titleAtual.value,
                  ),
                  InfoItem(
                    info: 'Artista Atual',
                    value: DownloadSpecs.instance.authorAtual.value,
                  ),
                ],
                InfoLabelSpecs(
                  info: InfoLabel(
                    name: '',
                    flex: 2,
                    centralize: true,
                    bold: true,
                  ),
                  value: InfoLabel(
                    name: '',
                    flex: 3,
                    centralize: true,
                    bold: false,
                  ),
                ),
              );
            },
            style: ButtonStyle(
              shape: WidgetStateProperty.all(const CircleBorder()),
              padding: WidgetStateProperty.all(const EdgeInsets.all(8)),
              backgroundColor: WidgetStateProperty.all(
                Theme.of(context).appBarTheme.foregroundColor,
              ),
              foregroundColor: WidgetStateProperty.all(
                Theme.of(context).cardTheme.color,
              ),
              elevation: WidgetStateProperty.all(3),
            ),
            child: Icon(Icons.download_rounded),
          );
        case DownloadStates.finished:
          return ElevatedButton(
            onPressed: () async {
              popupInfo(
                context,
                title: 'Downloads finalizados!',
                message: 'Suas músicas foram baixadas com sucesso.',
                icon: Icons.music_note,
              );
              DownloadSpecs.instance.finish();
              onFinalize();
            },
            style: ButtonStyle(
              shape: WidgetStateProperty.all(const CircleBorder()),
              padding: WidgetStateProperty.all(const EdgeInsets.all(8)),
              backgroundColor: WidgetStateProperty.all(
                Theme.of(context).appBarTheme.foregroundColor,
              ),
              foregroundColor: WidgetStateProperty.all(
                Theme.of(context).cardTheme.color,
              ),
              elevation: WidgetStateProperty.all(3),
            ),
            child: Icon(Icons.download_done_rounded),
          );
        case DownloadStates.waiting:
          return SizedBox.shrink();
      }
    },
  );
}

List<Widget> routesMenu({
  required BuildContext context,
  required ModeOrderEnum modeAtual,
  required void Function(BuildContext) onConnect,
  required void Function(ModeOrderEnum) onSwitchMode,
  required void Function() onDownloadComplete,
}) {
  return [
    SubmenuButton(
      menuChildren: reorderMenu(
        modeAtual: modeAtual,
        context: context,
        onChange: onSwitchMode,
      ),
      child: Text(
        'Reordenar',
        style: TextStyle(
          color: Theme.of(context).extension<CustomColors>()!.textForce,
        ),
      ),
    ),
    MenuItemButton(
      child: Text(
        'Download',
        style: TextStyle(
          color: Theme.of(context).extension<CustomColors>()!.textForce,
        ),
      ),
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const DownloadPage(),
            settings: const RouteSettings(name: 'download'),
          ),
        ).then((_) => onDownloadComplete());
      },
    ),
    MenuItemButton(
      child: Text(
        'SuperControl',
        style: TextStyle(
          color: Theme.of(context).extension<CustomColors>()!.textForce,
        ),
      ),
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ControlPage(),
            settings: RouteSettings(name: 'control'),
          ),
        ).then((_) {
          SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            SystemChrome.restoreSystemUIOverlays();
          });
        });
      },
    ),
    MenuItemButton(
      onPressed: () => onConnect(context),
      child: Text(
        'Connect Desktop',
        style: TextStyle(
          color: Theme.of(context).extension<CustomColors>()!.textForce,
        ),
      ),
    ),
    MenuItemButton(
      child: Text(
        'Configurações',
        style: TextStyle(
          color: Theme.of(context).extension<CustomColors>()!.textForce,
        ),
      ),
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => SettingsPage(),
            settings: RouteSettings(name: 'settings'),
          ),
        ).then((_) {
          onSwitchMode(modeAtual);
        });
      },
    ),
  ];
}

void showSnack(String message, BuildContext context) {
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message, textAlign: TextAlign.center)));
}
