import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:musync_and/dtos/folder_dto.dart';
import 'package:musync_and/helpers/menu_helper.dart';
import 'package:musync_and/database/database_helper.dart';
import 'package:musync_and/helpers/preferences_helper.dart';
import 'package:musync_and/pages/swipe_page.dart';
import 'package:musync_and/services/playlists.dart';
import 'package:musync_and/services/folder_visibility.dart';
import 'package:musync_and/themes.dart';
import 'package:musync_and/widgets/popup/popup_confirm.dart';
import 'package:musync_and/widgets/popup/popup_info.dart';
import 'package:musync_and/widgets/popup/popup_modules/input_text_popup_module.dart';
import 'package:musync_and/widgets/popup/popup_option.dart';
import 'package:musync_and/widgets/popup/popup_add.dart';
import 'package:musync_and/helpers/audio_player_helper.dart';
import 'package:musync_and/widgets/letreiro.dart';

class ListPlaylist extends StatefulWidget {
  final void Function(Playlists)? escolhaDePlaylist;
  final void Function(String)? escolhaDeArtista;
  final void Function(String)? escolhaDePasta;
  final void Function(String)? trocaDeMain;
  final TextEditingController? searchController;

  const ListPlaylist({
    super.key,
    this.escolhaDePlaylist,
    this.escolhaDeArtista,
    this.escolhaDePasta,
    this.trocaDeMain,
    this.searchController,
  });

  static Future<String> getMainPlaylist() async {
    final mainPlaylist = await PreferencesHelper.getMainPlaylist();
    return mainPlaylist;
  }

  @override
  State<ListPlaylist> createState() => _ListPlaylistState();
}

class _ListPlaylistState extends State<ListPlaylist> {
  List<Playlists> plsBase = [];
  List<String> artsBase = [];
  List<FolderDto> foldsBase = [];

  List<Playlists> pls = [];
  List<String> arts = [];
  List<FolderDto> folds = [];

  String mainPlaylist = '';

  @override
  void initState() {
    super.initState();
    widget.searchController?.addListener(_onSearchChanged);
    ListPlaylist.getMainPlaylist().then((value) {
      setState(() {
        mainPlaylist = value;
      });
    });
    carregarPlaylists();
  }

  void _onSearchChanged() {
    final valueSearch = widget.searchController?.text.toLowerCase().trim();
    setState(() {
      if (valueSearch != '') {
        pls =
            plsBase
                .where(
                  (pl) =>
                      pl.title.toLowerCase().trim().contains(valueSearch ?? ''),
                )
                .toList();
        arts =
            artsBase
                .where(
                  (art) => art.toLowerCase().trim().contains(valueSearch ?? ''),
                )
                .toList();
        //folders =
      } else {
        pls = plsBase;
        arts = artsBase;
      }
    });
  }

  @override
  void dispose() {
    widget.searchController?.removeListener(_onSearchChanged);
    super.dispose();
  }

  void carregarPlaylists() async {
    final playlists = await DatabaseHelper.instance.searchPlaylists();
    final allSongs = mscAudPl.actlist.songsAll;

    List<List<String>> artists = [];
    final foldersByName = <String, Set<String>>{};

    for (var song in allSongs) {
      final artistList =
          (song.artist ?? '')
              .split(',')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList();
      artistList.sort();
      artists.add(artistList);

      final rawPath = "${song.extras?['path'] ?? ""}";

      final folderList = FolderVisibility.getFolderName(rawPath);
      final pathsForFolder = foldersByName.putIfAbsent(
        folderList,
        () => <String>{},
      );
      if (rawPath.isNotEmpty) {
        pathsForFolder.add(FolderVisibility.getFolderPath(rawPath));
      }
    }

    Map<String, int> artistCount = {};
    for (var artist in artists) {
      final uniqueArtists = artist.toSet();
      for (var art in uniqueArtists) {
        artistCount[art] = (artistCount[art] ?? 0) + 1;
      }
    }

    List<List<String>> groupedArtists = [];
    Set<String> artistsAlreadyGrouped = {};

    for (var artist in artists) {
      if (artist.any((a) => artistsAlreadyGrouped.contains(a))) {
        continue;
      }

      bool allUnique = artist.every((a) => artistCount[a] == 1);

      if (allUnique && artist.length > 1) {
        groupedArtists.add(artist);
        artistsAlreadyGrouped.addAll(artist);
      } else {
        for (var art in artist) {
          if (!artistsAlreadyGrouped.contains(art)) {
            groupedArtists.add([art]);
            artistsAlreadyGrouped.add(art);
          }
        }
      }
    }

    final foldersBase = <FolderDto>[
      FolderDto(name: '/Todas', absolutePaths: const []),
      ...foldersByName.entries
          .where((entry) => entry.key != '/Todas')
          .map(
            (entry) => FolderDto(
              name: entry.key,
              absolutePaths: entry.value.toList()..sort(),
            ),
          ),
    ];

    setState(() {
      plsBase = playlists;
      pls = plsBase;

      artsBase =
          groupedArtists.map((group) => group.join(', ')).toList()
            ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      arts = artsBase;

      foldsBase = foldersBase;
      folds = foldsBase;
    });
  }

  List<OptionItemRow> playlistOptions(BuildContext context, Playlists item) {
    return [
      OptionItemRow(
        actions: [
          OptionAction(
            label: 'Tornar principal',
            icon: Icons.emoji_events,
            funct: () async {
              final turnMain = await popupConfirm(
                context,
                message: 'Tornar ${item.title} a playlist principal?',
              );

              if (turnMain) {
                await PreferencesHelper.setMainPlaylist('${item.id}');

                if (!mounted) return;
                Navigator.of(context).pop();
                setState(() => mainPlaylist = '${item.id}');
                widget.trocaDeMain?.call('${item.id}');
              }
            },
          ),
        ],
      ),
      OptionItemRow(
        actions: [
          OptionAction(
            label: 'Editar Playlist',
            icon: Icons.edit,
            funct: () async {
              await popupAdd(
                context,
                title: 'Editar Playlist',
                modules: [
                  InputTextModule(title: 'Título', isTitle: true, initialValue: item.title),
                  InputTextModule(title: 'Subtitulo', initialValue: item.subtitle),
                ],
                onConfirm: (valores) async {
                  await DatabaseHelper.instance.updatePlaylist(
                    item.id,
                    title: valores[0],
                    subtitle: valores[1],
                  );

                  plsBase = await DatabaseHelper.instance.searchPlaylists();
                  pls = plsBase;

                  setState(() {});

                  showSnack('Playlist Atualizada', context);
                },
              );
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
      OptionItemRow(
        actions: [
          OptionAction(
            label: 'Escolher músicas',
            icon: Icons.music_note,
            funct: () async {
              final newsongs = await item.findMusics();
              final songs =
                  mscAudPl.actlist.songsAll
                      .where((song) => !newsongs.contains(song))
                      .toList();

              songs.shuffle();

              mscAudPl.pause();

              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (context) => SwipePage(
                        songsToPlaylist: songs,
                        playlistInicial: item,
                        onAccept: (msc, idpl) async {
                          log('musica aceita ${msc.title}');
                          await DatabaseHelper.instance.addToPlaylist(
                            idpl,
                            msc.id,
                          );
                        },
                      ),
                  settings: const RouteSettings(name: 'swipes'),
                ),
              );
            },
          ),
        ],
      ),

      OptionItemRow(
        actions: [
          OptionAction(
            label: 'Apagar Playlist',
            icon: Icons.delete_forever,
            funct: () async {
              if (await popupConfirm(context,
                  message: 'Deletar playlist?',
                  summary: 'Deseja realmente apagar para sempre essa playlist? Os dados não poderão ser recuperados.'
              )) {
                await DatabaseHelper.instance.removePlaylist(item.id);

                pls = await DatabaseHelper.instance.searchPlaylists();

                setState(() {});

                Navigator.of(context).pop();
              }
            },
          ),
        ],
      ),
    ];
  }

  List<OptionItemRow> folderOptions(BuildContext context, FolderDto folder) {
    return [
      if (folder.name != '/Todas')
        OptionItemRow(
          actions: [
            OptionAction(
              label: 'Ocultar',
              icon: Icons.visibility_off,
              funct: () async {
                final wasMain = mainPlaylist == folder.name;
                Navigator.of(context).pop();
                await FolderVisibility.hide(folder.name);
                if (wasMain) {
                  await PreferencesHelper.setMainPlaylist('/Todas');
                }
                if (!mounted) return;

                setState(() {
                  foldsBase.removeWhere((item) => item.name == folder.name);
                  folds.removeWhere((item) => item.name == folder.name);
                  if (wasMain) mainPlaylist = '/Todas';
                });
                if (wasMain) widget.trocaDeMain?.call('/Todas');

                popupInfo(
                  context,
                  title: 'Pasta ocultada',
                  message: 'As músicas da pasta ${folder.name} não serão carregadas na '
                      'próxima inicialização. Para desfazer essa ação, '
                      'acesse as configurações.',
                  icon: Icons.visibility_off,
                );
              },
            ),
          ],
        ),
      if (folder.absolutePaths.isNotEmpty)
        OptionItemRow(
          actions: [
            OptionAction(
              label: 'Copiar caminho absoluto',
              icon: Icons.copy_all_outlined,
              funct: () async {
                await Clipboard.setData(
                  ClipboardData(text: folder.absolutePaths.join('\n')),
                );

                if (!context.mounted) return;
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Caminho copiado.')),
                );
              },
            ),
          ],
        ),
      OptionItemRow(
        actions: [
          OptionAction(
            label: 'Tornar principal',
            icon: Icons.emoji_events,
            funct: () async {
              await PreferencesHelper.setMainPlaylist(folder.name);

              if (!mounted) return;
              Navigator.of(context).pop();
              setState(() => mainPlaylist = folder.name);
              widget.trocaDeMain?.call(folder.name);
            },
          ),
        ],
      ),
    ];
  }

  List<OptionItemRow> artistOptions(BuildContext context, String artist) {
    return [
      OptionItemRow(
        actions: [
          OptionAction(
            label: 'Tornar principal',
            icon: Icons.emoji_events,
            funct: () async {
              await PreferencesHelper.setMainPlaylist(artist);

              if (!mounted) return;
              Navigator.of(context).pop();
              setState(() => mainPlaylist = artist);
              widget.trocaDeMain?.call(artist);
            },
          ),
        ],
      ),
    ];
  }

  Widget instanceListItem({
    required String title,
    required bool isMain,
    required List<OptionItemRow> Function(BuildContext context) options,
    required VoidCallback onTap,
    String? subtitle,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 16, right: 8),
      tileColor: isMain ?  Theme.of(context).colorScheme.primary : Colors.transparent,
      title: Text(
        title,
        style: TextStyle(
          color: Theme.of(context).extension<CustomColors>()!.textForce,
        ),
      ),
      subtitle: subtitle != null
        ? Letreiro(
            texto: subtitle,
            blankSpace: 48,
            fullTime: 12,
            timeStoped: 2500,
            fontSize: 14,
            fontWeight: FontWeight.normal,
            color: Theme.of(context).extension<CustomColors>()!.subtextForce,
            alignment: Alignment.centerLeft,
          )
        : null,
      trailing: SizedBox(
        width: 52,
        height: 52,
        child: IconButton(
          icon: Icon(
            Icons.more_vert_rounded,
            color: Theme.of(context).extension<CustomColors>()!.textForce,
          ),
          iconSize: 24,
          padding: EdgeInsets.zero,
          onPressed: () async {
            await showPopupOptions(context, title, options(context));
          },
        ),
      ),
      onTap: onTap,
    );
  }

  Widget sliceTab(String tabName){
    return Container(
      height: 30,
      width: double.infinity,
      color: Theme.of(context).appBarTheme.backgroundColor,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      alignment: Alignment.centerLeft,
      child: Text(
        tabName,
        style: TextStyle(
          color: Theme.of(context).colorScheme.primary,
          fontSize: 13,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ElevatedButton(
          onPressed: () {
            popupAdd(
              context,
              title: 'Adicionar Playlist',
              modules: [
                InputTextModule(title: 'Título', isTitle: true),
                InputTextModule(title: 'Subtitulo'),
              ],
              onConfirm: (valores) async {
                await DatabaseHelper.instance.insertPlaylist(
                  valores[0] as String,
                  valores[1] as String,
                );
                await mscAudPl.searchPlaylists();
                carregarPlaylists();
              },
            );
          },
          child: Text('Adicionar Playlist'),
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              ...pls.map(
                (item) => instanceListItem(
                  title: item.title,
                  isMain: item.id.toString() == mainPlaylist,
                  subtitle: item.subtitle,
                  options: (context) => playlistOptions(context, item),
                  onTap: () => widget.escolhaDePlaylist?.call(item),
                ),
              ),

              sliceTab('Pastas'),

              ...folds.map(
                (folder) => instanceListItem(
                  title: folder.name,
                  isMain: mainPlaylist == folder.name,
                  subtitle: folder.getAbsolutePath().isEmpty ? null : folder.getAbsolutePath(),
                  options: (context) => folderOptions(context, folder),
                  onTap: () => widget.escolhaDePasta?.call(folder.name),
                ),
              ),

              sliceTab('Artistas'),

              ...arts.map(
                (artist) => instanceListItem(
                  title: artist,
                  isMain: mainPlaylist == artist,
                  options: (context) => artistOptions(context, artist),
                  onTap: () => widget.escolhaDeArtista?.call(artist),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
