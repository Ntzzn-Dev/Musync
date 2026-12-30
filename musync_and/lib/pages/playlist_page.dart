import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:musync_and/helpers/enum_helpers.dart';
import 'package:musync_and/services/actionlist.dart';
import 'package:musync_and/helpers/audio_player_helper.dart';
import 'package:musync_and/database/database_helper.dart';
import 'package:musync_and/services/ekosystem.dart';
import 'package:musync_and/services/playlists.dart';
import 'package:musync_and/widgets/list_content.dart';
import 'package:musync_and/helpers/menu_helper.dart';
import 'package:musync_and/helpers/multi_selection_helper.dart';
import 'package:musync_and/helpers/up_desup_playlist_helper.dart';
import 'package:musync_and/widgets/player.dart';
import 'package:musync_and/widgets/popup/popup_confirm.dart';

class PlaylistPage extends StatefulWidget {
  final String plTitle;
  final List<MediaItem> songsPL;
  final Playlists? pl;
  const PlaylistPage({
    super.key,
    required this.plTitle,
    required this.songsPL,
    this.pl,
  });

  @override
  State<PlaylistPage> createState() => _PlaylistPageState();
}

class _PlaylistPageState extends State<PlaylistPage> {
  final MultiSelectionHelper _multiSelectionHelper = MultiSelectionHelper();
  ValueNotifier<bool> toDown = ValueNotifier(false);
  ValueNotifier<Widget> funcSuperior = ValueNotifier(SizedBox.shrink());
  final TextEditingController _searchController = TextEditingController();
  late List<MediaItem> songsPlaylist;
  late List<MediaItem> songsNowTranslated;
  double bottomInset = 0;
  final menuController = MenuController();
  List<String> idsMsc = [];

  late ModeOrderEnum modeAtual;

  @override
  void initState() {
    super.initState();
    _multiSelectionHelper.setOnSelectionChanged(moreOptionsSelected);
    songsNowTranslated = [...widget.songsPL];
    songsPlaylist = [...songsNowTranslated];
    modeAtual = enumFromInt(widget.pl?.orderMode ?? 4, ModeOrderEnum.values);

    playlistUpdateNotifier.addListener(_onPlaylistChanged);
    mscAudPl.queueOrderVersion.addListener(_onQueueOrderChanged);

    mscAudPl.actlist.setSetList(
      SetListType.view,
      SetList(
        title: widget.pl?.title ?? widget.plTitle.replaceAll('/', ''),
        subtitle: widget.pl?.subtitle ?? '',
        tag: widget.pl?.id.toString() ?? widget.plTitle,
      ),
    );

    switchOrderPlaylist(modeAtual);

    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }

  void _onPlaylistChanged() async {
    songsNowTranslated = await widget.pl?.findMusics() ?? songsNowTranslated;
    setState(() {
      songsPlaylist = [...songsNowTranslated];
    });
  }

  Future<void> _onQueueOrderChanged() async {
    final activeTag = mscAudPl.actlist.atualPlaylist.value.tag;
    final viewingTag = widget.pl?.id.toString() ?? widget.plTitle;
    if (!mounted ||
        ModalRoute.of(context)?.isCurrent != true ||
        activeTag != viewingTag) {
      return;
    }

    final reordered = await DatabaseHelper.instance.reorderToUp(
      activeTag,
      songsNowTranslated,
    );
    if (!mounted) return;

    final query = _searchController.text.trim().toLowerCase();
    setState(() {
      modeAtual = ModeOrderEnum.up;
      if (widget.pl != null) {
        widget.pl!.orderMode = enumToInt(ModeOrderEnum.up);
      }
      songsNowTranslated = reordered;
      songsPlaylist =
          query.isEmpty
              ? reordered
              : reordered
                  .where((song) => song.title.toLowerCase().contains(query))
                  .toList();
    });
  }

  @override
  void dispose() {
    playlistUpdateNotifier.removeListener(_onPlaylistChanged);
    mscAudPl.queueOrderVersion.removeListener(_onQueueOrderChanged);
    _multiSelectionHelper.dispose();
    super.dispose();
  }

  void _toggleBottom() {
    toDown.value = !toDown.value;
  }

  void switchOrderPlaylist(ModeOrderEnum mode) async {
    final newOrder = await reorderMusics(mode, songsNowTranslated);

    if (identical(
      mscAudPl.actlist.atualPlaylist.value.tag,
      mscAudPl.actlist.viewingPlaylist.tag,
    )) {
      mscAudPl.reorganizeQueue(songs: newOrder);
    }

    setState(() {
      modeAtual = mode;
      songsPlaylist = newOrder;
    });

    if (widget.pl != null) {
      DatabaseHelper.instance.updatePlaylist(
        widget.pl!.id,
        orderMode: enumToInt(mode),
      );
    }
  }

  void moreOptionsSelected(List<String> idsMscs) {
    if (idsMscs.isEmpty) {
      funcSuperior.value = SizedBox.shrink();
      return;
    }

    funcSuperior.value = _multiSelectionHelper.buildMoreOptions(
      context,
      onAddToPlaylist: (ids) => insertPlaylistMenu(context, ids),
      onUpDesup: (ids, isUp) => upDesupSelected(ids, isUp: isUp),
      onDelete: (idsMscs) => deleteSelected(idsMscs),
    );
  }

  Future<bool> deleteSelected(List<String> idsMscs) async {
    final confirmed = await popupConfirm(
      context,
      message: 'Deletar musicas selecionadas?',
      summary: 'Deseja deletar todas as músicas selecionadas?',
    );
    if (!confirmed) return false;

    final selectedSongs = songsNowTranslated
        .where((song) => idsMscs.contains(song.id))
        .toList();
    await deletarMusicas(
      selectedSongs,
      removeLists: (item) async {
        setState(() {
          songsNowTranslated.removeWhere((song) => song.id == item.id);
          songsPlaylist.removeWhere((song) => song.id == item.id);
          mscAudPl.actlist.songsAll.removeWhere((song) => song.id == item.id);
          mscAudPl.actlist.songsAllPlaylist.removeWhere(
                (song) => song.id == item.id,
          );
        });
        mscAudPl.reorganizeQueue(songs: songsNowTranslated);
      },
    );
    return true;
  }

  Future<void> upDesupSelected(
    List<String> ids, {
    required bool isUp,
  }) async {
    final playlistId = mscAudPl.actlist.viewingPlaylist.tag;

    await UpDesupPlaylistHelper.setMany(
      playlistId: playlistId,
      musicIds: ids,
      songs: [...songsNowTranslated, ...mscAudPl.actlist.songsAllPlaylist],
      isUp: isUp,
    );

    if (playlistId == mscAudPl.actlist.atualPlaylist.value.tag) {
      await mscAudPl.refreshUpButton();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.plTitle,
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
            ),
            widget.pl?.subtitle != '' && widget.pl?.subtitle != null
                ? Text(
                  widget.pl?.subtitle ?? '',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11),
                )
                : SizedBox.shrink(),
          ],
        ),
        actions: [
          ValueListenableBuilder(
            valueListenable: funcSuperior,
            builder: (context, value, child) {
              return value;
            },
          ),
          MenuAnchor(
            controller: menuController,
            builder: (context, controller, child) {
              return IconButton(
                icon: Icon(Icons.more_horiz),
                onPressed:
                    () =>
                        controller.isOpen
                            ? controller.close()
                            : controller.open(),
              );
            },
            menuChildren: reorderMenu(
              modeAtual: modeAtual,
              context: context,
              onChange: switchOrderPlaylist,
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              searchMenu(
                context,
                _searchController,
                onChanged: (value) {
                  setState(() {
                    songsPlaylist =
                        songsNowTranslated
                            .where(
                              (item) => item.title.toLowerCase().contains(
                                value.toLowerCase(),
                              ),
                            )
                            .toList();
                  });
                },
                onClear: () {
                  FocusScope.of(context).requestFocus(FocusNode());

                  _searchController.clear();

                  setState(() {
                    songsPlaylist = [...songsNowTranslated];
                  });
                },
              ),
              Expanded(
                child: ListContent(
                  selectionHelper: _multiSelectionHelper,
                  songsNow: songsPlaylist,
                  modeReorder: modeAtual,
                  idPlaylist:
                      widget.pl?.id.toString() ??
                      mscAudPl.actlist.mainPlaylist.tag,
                  withReorder: true,
                  showSlices: false,
                  onClick: (item) async {
                    List<MediaItem> songsNowReordered = await reorderMusics(
                      modeAtual,
                      songsNowTranslated,
                    );
                    bool recriou = await mscAudPl.recreateQueue(
                      songs: songsNowReordered,
                    );
                    mscAudPl.savePl(
                      SetList(
                        title: widget.pl?.title ?? widget.plTitle,
                        subtitle: widget.pl?.subtitle ?? '',
                        tag: (widget.pl?.id ?? widget.plTitle).toString(),
                      ),
                    );
                    int indiceCerto = songsNowReordered.indexWhere(
                      (t) => t == item,
                    );
                    if ((eko.conected.value) && recriou) {
                      Ekosystem.indexInitial = indiceCerto;
                    }
                    await mscAudPl.skipToQueueItem(indiceCerto);
                  },
                  onModeChanged: (novoModo) async {
                    final reordered = await reorderMusics(
                      novoModo,
                      songsNowTranslated,
                    );
                    if (!mounted) return;
                    final query = _searchController.text.trim().toLowerCase();
                    final filtered =
                        query.isEmpty
                            ? reordered
                            : reordered
                                .where(
                                  (song) =>
                                      song.title.toLowerCase().contains(query),
                                )
                                .toList();
                    if (widget.pl != null) {
                      widget.pl!.orderMode = enumToInt(novoModo);
                    }
                    setState(() {
                      modeAtual = novoModo;
                      songsNowTranslated = reordered;
                      songsPlaylist = filtered;
                    });
                  },
                ),
              ),
              Padding(padding: EdgeInsets.only(bottom: 52 + bottomInset)),
            ],
          ),

          ValueListenableBuilder(
            valueListenable: toDown,
            builder: (context, value, child) {
              bottomInset = MediaQuery.of(context).padding.bottom;
              return ValueListenableBuilder<bool>(
                valueListenable: eko.conected,
                builder: (context, conected, child) {
                  return AnimatedPositioned(
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeInOut,
                    bottom: bottomInset - (value ? (conected ? 160 : 102) : 0),
                    left: 0,
                    right: 0,
                    child: GestureDetector(
                      onTap: _toggleBottom,
                      child: Player(),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
