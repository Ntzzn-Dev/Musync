import 'dart:developer';
import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:audiotags/audiotags.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:musync_and/helpers/enum_helpers.dart';
import 'package:musync_and/helpers/audio_player_helper.dart';
import 'package:musync_and/helpers/database_helper.dart';
import 'package:musync_and/services/playlists.dart';
import 'package:musync_and/helpers/artwork_helper.dart';
import 'package:musync_and/audit/image_flow/image_audit.dart';
import 'package:musync_and/themes.dart';
import 'package:musync_and/helpers/menu_helper.dart';
import 'package:musync_and/widgets/popup/popup_add.dart';
import 'package:collection/collection.dart';
import 'package:musync_and/widgets/popup/popup_confirm.dart';
import 'package:musync_and/widgets/popup/popup_list.dart';
import 'package:musync_and/widgets/popup/popup_modules/input_image_popup_module.dart';
import 'package:musync_and/widgets/popup/popup_modules/input_text_popup_module.dart';
import 'package:musync_and/widgets/popup/popup_option.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:share_plus/share_plus.dart';

class ListContent extends StatefulWidget {
  final List<MediaItem> songsNow;
  final ModeOrderEnum modeReorder;
  final String idPlaylist;
  final Future<void> Function(ModeOrderEnum) onModeChanged;
  final bool? showSlices;
  final bool? withReorder;
  final void Function(MediaItem)? onClick;
  final Future<bool> Function(List<int>)? onSelectMsc;
  final void Function()? onCheckedPoint;

  const ListContent({
    super.key,
    required this.songsNow,
    required this.modeReorder,
    required this.idPlaylist,
    required this.onModeChanged,
    this.showSlices,
    this.withReorder,
    this.onClick,
    this.onSelectMsc,
    this.onCheckedPoint,
  });

  @override
  State<ListContent> createState() => _ListContentState();
}

abstract class ListContentState extends State<ListContent> {
  void scrollToCurrentSong();
}

class _ListContentState extends ListContentState {
  late final ScrollController _scrollController;
  late final ItemScrollController _itemScrollController;
  late bool listaEmUso;
  late List<int> idsSelecoes;
  late ValueNotifier<List<bool>> musicasSelecionadas;

  late List<MediaItem> mutableSongs;
  late ModeOrderEnum mode;
  Set<String> _upSongIds = {};
  Set<String> _desupSongIds = {};
  int? _lastScrolledIndex;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _itemScrollController = ItemScrollController();
    listaEmUso = const ListEquality().equals(
      widget.songsNow,
      mscAudPl.actlist.getMediaItemsFromQueue(),
    );
    idsSelecoes = [];
    mutableSongs = List.from(widget.songsNow);
    mode = widget.modeReorder;

    musicasSelecionadas = ValueNotifier(
      List.filled(mutableSongs.length, false),
    );
  }

  @override
  void didUpdateWidget(covariant ListContent oldWidget) {
    super.didUpdateWidget(oldWidget);

    final songsChanged = oldWidget.songsNow != widget.songsNow;
    final modeChanged = oldWidget.modeReorder != widget.modeReorder;
    final playlistChanged = oldWidget.idPlaylist != widget.idPlaylist;

    if (songsChanged || modeChanged) {
      setState(() {
        if (songsChanged) {
          mutableSongs = List.from(widget.songsNow);
          musicasSelecionadas.value = List.filled(mutableSongs.length, false);
        }
        mode = widget.modeReorder;
      });
    }

    if (mode == ModeOrderEnum.up &&
        (songsChanged || modeChanged || playlistChanged)) {
      _loadUpSlices();
    } else if (modeChanged || playlistChanged) {
      _upSongIds = {};
      _desupSongIds = {};
    }
  }

  Future<void> _loadUpSlices() async {
    final playlistId = widget.idPlaylist;
    final upIds = await DatabaseHelper.instance.loadUpMusics(playlistId);
    final desupIds = await DatabaseHelper.instance.loadDesupMusics(playlistId);
    if (!mounted ||
        mode != ModeOrderEnum.up ||
        widget.idPlaylist != playlistId) {
      return;
    }
    setState(() {
      _upSongIds = upIds.toSet();
      _desupSongIds = desupIds.toSet();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  List<OptionItemRow> moreOptions(BuildContext context, MediaItem item) {
    return [
      OptionItemRow(
        actions: [
          OptionAction(
            label: 'Up',
            icon: Icons.favorite,
            funct: () => handlePlaylistAction(item: item, isUp: true),
          ),
          OptionAction(
            label: 'Check',
            icon: Icons.adjust,
            funct: () async {
              await handleCheckPointAction(itemId: mutableSongs.indexOf(item));
            },
          ),
          OptionAction(
            label: 'Desup',
            icon: Icons.heart_broken,
            funct: () => handlePlaylistAction(item: item, isUp: false),
          ),
        ],
      ),
      OptionItemRow(
        actions: [
          OptionAction(
            label: 'Informações',
            icon: Icons.info_outline,
            funct: () => showSpec(item),
          ),
        ],
      ),
      OptionItemRow(
        actions: [
          OptionAction(
            label: 'Adicionar a Playlist',
            icon: Icons.playlist_add,
            funct: () => insertPlaylistMenu(context, [item.id]),
          ),
        ],
      ),
      OptionItemRow(
        actions: [
          OptionAction(
            label: 'Compartilhar',
            icon: Icons.share,
            funct: () async {
              final file = File(item.extras?['path']);

              if (await file.exists()) {
                await SharePlus.instance.share(
                  ShareParams(
                    text: item.title,
                    title: item.title,
                    files: [XFile(file.path)],
                  ),
                );
              } else {
                log('Arquivo não encontrado!');
              }
            },
          ),
        ],
      ),
      OptionItemRow(
        actions: [
          OptionAction(
            label: 'Editar Música',
            icon: Icons.edit,
            funct: () {
              String query = '${item.title} ${item.artist ?? ''}';
              popupAdd(
                context,
                title: item.title,
                modules: [
                  InputImageModule(query: query, songId: item.id, initialArtUri: item.artUri),
                  InputTextModule(title: 'Título', isTitle: true, initialValue: item.title),
                  InputTextModule(title: 'Artista', initialValue: item.artist ?? ''),
                  InputTextModule(title: 'Album', initialValue: item.album ?? ''),
                  InputTextModule(title: 'Gênero', initialValue: item.genre ?? ''),
                ],
                onConfirm: (valores) async {
                  final resolvedImage = valores[0] as ResolvedImageSelection?;

                  await Playlists.editarTags(item.extras?['path'], {
                    'title': valores[1],
                    'trackArtist': valores[2],
                    'album': valores[3],
                    'genre': valores[4],
                    if (resolvedImage != null)
                      'pictures': [
                        Picture(
                          pictureType: PictureType.coverFront,
                          mimeType: resolvedImage.mimeType,
                          bytes: resolvedImage.bytes,
                        ),
                      ],
                  });

                  int indexSongAll = mscAudPl.actlist.songsAll.indexWhere(
                    (e) => e.id == item.id,
                  );

                  int indexSongNow = mutableSongs.indexWhere(
                    (e) => e.id == item.id,
                  );

                  if (indexSongAll != -1) {
                    final antigo = mscAudPl.actlist.songsAll[indexSongAll];

                    final musicEditada = antigo.copyWith(
                      title: valores[1],
                      artist: valores[2],
                      album: valores[3],
                      genre: valores[4],
                      artUri: resolvedImage?.artUri ?? antigo.artUri,
                      extras: {
                        ...?antigo.extras,
                        'lastModified': antigo.extras?['lastModified'],
                        'path': antigo.extras?['path'],
                      },
                    );

                    mscAudPl.actlist.songsAll[indexSongAll] = musicEditada;
                    mutableSongs[indexSongNow] = musicEditada;

                    setState(() {});

                    Navigator.of(context).pop();
                  } else {
                    log('Item não encontrado na lista para edição.');
                  }
                },
              );
            },
          ),
        ],
      ),
      OptionItemRow(
        actions: [
          OptionAction(
            label: 'Apagar Audio',
            icon: Icons.delete_forever,
            funct: () async {
              if (await popupConfirm(context,
                  message: "Deletar Mídia?",
                  summary: 'Deseja apagar para sempre esse audio?'
              )) {
                await deletarMusica(item);
                Navigator.of(context).pop();
              }
            },
          ),
        ],
      ),
    ];
  }

  Future<void> handleCheckPointAction({required int itemId}) async {
    mscAudPl.checkpoint.setNewLast(
      idMusic: itemId,
      idSetList: mscAudPl.actlist.viewingPlaylist.tag,
    );

    widget.onCheckedPoint?.call();
  }

  Future<void> handlePlaylistAction({
    required MediaItem item,
    required bool isUp,
  }) async {
    final tag = mscAudPl.actlist.viewingPlaylist.tag;
    final queueReordered = await mscAudPl.updateSongUpState(
      playlistTag: tag,
      song: item,
      isUp: isUp,
    );

    if (!mounted) return;
    final visibleIds = mutableSongs.map((song) => song.id).toSet();
    final songsToReorder =
        listaEmUso ? mscAudPl.actlist.getMediaItemsFromQueue() : mutableSongs;
    final reordered =
        queueReordered ??
        await DatabaseHelper.instance.reorderToUp(tag, songsToReorder);

    if (!mounted) return;
    await widget.onModeChanged(ModeOrderEnum.up);
    if (!mounted) return;

    setState(() {
      mode = ModeOrderEnum.up;
      if (listaEmUso) {
        if (queueReordered == null) {
          mscAudPl.reorganizeQueue(songs: reordered);
        }
        mutableSongs =
            reordered.where((song) => visibleIds.contains(song.id)).toList();
      } else {
        mutableSongs = reordered;
      }
    });
    await _loadUpSlices();
  }

  void showSpec(MediaItem item) async {
    popupList(
      context,
      item.title,
      [
        InfoItem(info: 'Nome', value: item.title),
        InfoItem(info: 'Artista', value: item.artist ?? 'Artista desconhecido'),
        InfoItem(info: 'Album', value: item.album ?? 'Sem album'),
        InfoItem(info: 'Duração', value: formatDuration(item.duration!, true)),
        InfoItem(info: 'Tamanho', value: await _checkSize(item)),
        InfoItem(info: 'Caminho', value: item.extras?['path']),
        InfoItem(
          info: 'Data',
          value: DateFormat(
            'HH:mm:ss dd/MM/yyyy',
          ).format(DateTime.parse(item.extras?['lastModified'])),
        ),
      ],
      InfoLabelSpecs(
        info: InfoLabel(name: 'Dado', flex: 1, centralize: true, bold: true),
        value: InfoLabel(name: 'Valor', flex: 3, centralize: true, bold: false),
      ),
    );
  }

  Future<String> _checkSize(MediaItem item) async {
    final path = item.extras?['path'];
    if (path is String && path.isNotEmpty) {
      try {
        final file = File(path);
        if (await file.exists()) {
          return _formatFileSize(await file.length());
        }
      } catch (error) {
        log('Não foi possível obter o tamanho do arquivo: $error');
      }
    }
    return 'Indisponível';
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  Future<void> deletarMusica(MediaItem item) async {
    await deletarMusicas(
      [item],
      removeLists: (deletedItem) async {
        if (mounted) {
          setState(() {
            mutableSongs.removeWhere((song) => song.id == deletedItem.id);
          });
        }

        mscAudPl.actlist.songsAll.removeWhere(
          (song) => song.id == deletedItem.id,
        );
        mscAudPl.actlist.songsAllPlaylist.removeWhere(
          (song) => song.id == deletedItem.id,
        );

        mscAudPl.reorganizeQueue(songs: mutableSongs);
      },
    );
  }

  String getDateCategory(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final inputDate = DateTime(date.year, date.month, date.day);

    if (inputDate == today) {
      return 'Hoje';
    }

    final startOfWeek = today.subtract(Duration(days: today.weekday - 1));
    final endOfWeek = startOfWeek.add(Duration(days: 6));
    if (inputDate.isAfter(startOfWeek.subtract(const Duration(seconds: 1))) &&
        inputDate.isBefore(endOfWeek.add(const Duration(days: 1)))) {
      return 'Esta semana';
    }

    final lastMonth = DateTime(now.year, now.month - 1, now.day);
    if (inputDate.isAfter(lastMonth)) {
      return 'Último mês';
    }

    if (inputDate.year == now.year) {
      return 'Este ano';
    }

    return DateFormat('dd/MM/yyyy').format(date);
  }

  void scrollToIndex(int index) {
    if (index < 0 || index >= mutableSongs.length) {
      return;
    }

    if (!(widget.withReorder ?? false)) {
      if (_itemScrollController.isAttached) {
        _itemScrollController.scrollTo(
          index: index,
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeInOutCubic,
          alignment: 0.2,
        );
      }
      return;
    }
    if (!_scrollController.hasClients) return;

    final double position = _offsetForIndex(index);
    final maxExtent = _scrollController.position.maxScrollExtent;
    _scrollController.animateTo(
      position.clamp(0.0, maxExtent).toDouble(),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeInOut,
    );
  }

  @override
  void scrollToCurrentSong() {
    final index = mscAudPl.currentIndex.value;
    if (index < 0 ||
        index >= mscAudPl.actlist.getLengthMusicListAtual() ||
        !listaEmUso) {
      return;
    }
    final currentSong = mscAudPl.actlist.getMusicAtual(index);
    if (currentSong == null) return;
    final visibleIndex = mutableSongs.indexWhere(
      (song) => song.id == currentSong.id,
    );
    if (visibleIndex != -1) scrollToIndex(visibleIndex);
  }

  double _offsetForIndex(int index) {
    double offset = index * 65.0;
    if (mode == ModeOrderEnum.manual ||
        (mode != ModeOrderEnum.up && !(widget.showSlices ?? true))) {
      return offset;
    }

    for (var i = 0; i <= index; i++) {
      if (i == 0 ||
          _sliceFor(mutableSongs[i]) != _sliceFor(mutableSongs[i - 1])) {
        offset += 30.0;
      }
    }
    return offset;
  }

  String _sliceFor(MediaItem item) {
    if (mode == ModeOrderEnum.up) {
      if (_upSongIds.contains(item.id)) return 'Up';
      if (_desupSongIds.contains(item.id)) return 'Desup';
      return 'Normal';
    }
    if (mode == ModeOrderEnum.dataZA || mode == ModeOrderEnum.dataAZ) {
      return getDateCategory(DateTime.parse(item.extras?['lastModified']));
    }
    if (mode == ModeOrderEnum.titleZA || mode == ModeOrderEnum.titleAZ) {
      return item.title.isEmpty ? '' : item.title[0].toUpperCase();
    }
    return '';
  }

  Widget _artworkFor(MediaItem item) {
    const placeholder = SizedBox(
      width: 55,
      height: 45,
      child: Icon(Icons.music_note),
    );
    final artUri = item.artUri;
    if (artUri != null && artUri.scheme == 'file') {
      final file = File(artUri.toFilePath());
      ImageAudit.observe(FileImage(file), item, 'list');
      return Image.file(
        file,
        width: 55,
        height: 45,
        fit: BoxFit.cover,
      );
    }
    if (artUri != null &&
        (artUri.scheme == 'http' || artUri.scheme == 'https')) {
      ImageAudit.observe(NetworkImage(artUri.toString()), item, 'list');
      return Image.network(
        artUri.toString(),
        width: 55,
        height: 45,
        fit: BoxFit.cover,
      );
    }
    final songId = item.extras?['songId'];
    if (songId is int) {
      return FutureBuilder(
        future: ArtworkHelper.loadArtwork(songId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done &&
              !snapshot.hasError && snapshot.data == null) {
            ImageAudit.record('list.artwork.empty', item);
          }
          if (snapshot.hasError) {
            ImageAudit.record('list.artwork.future.error', item, snapshot.error,
                snapshot.stackTrace);
          }
          final bytes = snapshot.data;
          if (bytes != null) {
            ImageAudit.observe(MemoryImage(bytes), item, 'list');
            return Image.memory(
              bytes,
              width: 55,
              height: 45,
              fit: BoxFit.cover,
              gaplessPlayback: true,
            );
          }
          return placeholder;
        },
      );
    }
    return placeholder;
  }

  void toggleSelecao(
    ValueNotifier<List<bool>> musicasSelecionadas,
    int index,
  ) async {
    final novaLista = List<bool>.from(musicasSelecionadas.value);
    novaLista[index] = !novaLista[index];
    musicasSelecionadas.value = novaLista;

    if (novaLista[index]) {
      idsSelecoes.add(index);
    } else {
      idsSelecoes.remove(index);
    }

    if (await widget.onSelectMsc?.call(idsSelecoes) ?? false) {
      idsSelecoes = [];
      musicasSelecionadas.value = List.filled(mutableSongs.length, false);
      widget.onSelectMsc?.call(idsSelecoes);
    }
  }

  @override
  Widget build(BuildContext context) {
    bool selecionando = false;

    void onReorder(int oldIndex, int newIndex) async {
      setState(() {
        if (mode != ModeOrderEnum.manual) {
          mode = ModeOrderEnum.manual;
        }
        if (newIndex > oldIndex) newIndex -= 1;
        final item = mutableSongs.removeAt(oldIndex);
        mutableSongs.insert(newIndex, item);
      });

      int id = int.tryParse(widget.idPlaylist.toString()) ?? 0;

      await DatabaseHelper.instance.updatePlaylist(
        id,
        orderMode: enumToInt(mode),
      );

      await DatabaseHelper.instance.updateOrderMusics(mutableSongs, id);

      mscAudPl.reorganizeQueue(songs: mutableSongs);
    }

    return ValueListenableBuilder<int>(
      valueListenable: mscAudPl.currentIndex,
      builder: (context, value, child) {
        if (listaEmUso && value != _lastScrolledIndex) {
          _lastScrolledIndex = value;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final canScroll =
                (widget.withReorder ?? false)
                    ? _scrollController.hasClients
                    : _itemScrollController.isAttached;
            if (mounted && canScroll && listaEmUso) {
              scrollToIndex(value);
            }
          });
        }

        return ValueListenableBuilder<List<bool>>(
          valueListenable: musicasSelecionadas,
          builder: (context, selecionada, child) {
            Widget itemBuilder(BuildContext context, int index) {
              MediaItem item = mutableSongs[index];
              final currentMusic = mscAudPl.actlist.getMusicAtual(value);

              final bool isSelecionada =
                  index < selecionada.length && selecionada[index];

              final bool isTocando =
                  currentMusic != null &&
                  listaEmUso &&
                  mutableSongs[index].id == currentMusic.id;

              Color? corFundo =
                  isSelecionada
                      ? const Color.fromARGB(95, 243, 34, 34)
                      : isTocando
                      ? const Color.fromARGB(96, 243, 159, 34)
                      : null;

              bool showSliceHeader =
                  mode == ModeOrderEnum.up ||
                  (mode != ModeOrderEnum.manual && (widget.showSlices ?? true));

              List<Widget> children = [];

              if (showSliceHeader) {
                final currentSlice = _sliceFor(item);
                final previousSlice =
                    index > 0 ? _sliceFor(mutableSongs[index - 1]) : '';
                showSliceHeader = index == 0 || currentSlice != previousSlice;

                if (showSliceHeader) {
                  children.add(
                    Container(
                      height: 30,
                      width: double.infinity,
                      color: Theme.of(context).appBarTheme.backgroundColor,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      alignment: Alignment.centerLeft,
                      child: Text(
                        currentSlice,
                        style: const TextStyle(
                          color: Color.fromARGB(255, 243, 145, 34),
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  );
                }
              }

              children.add(
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        color: corFundo,
                        height: 65,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () async {
                            if (selecionando) {
                              toggleSelecao(musicasSelecionadas, index);
                              if (!musicasSelecionadas.value.contains(true)) {
                                selecionando = false;
                              }
                            } else {
                              try {
                                if (!listaEmUso) {
                                  setState(() {
                                    listaEmUso = true;
                                  });
                                }
                                widget.onClick?.call(mutableSongs[index]);
                              } catch (e) {
                                log('Erro ao tocar música: $e');
                              }
                            }
                          },
                          onLongPress: () {
                            toggleSelecao(musicasSelecionadas, index);
                            if (selecionando &&
                                !musicasSelecionadas.value.contains(true)) {
                              selecionando = false;
                            } else {
                              selecionando = true;
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(3),
                                  child: _artworkFor(item),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        item.title,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 1,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.artist ?? "Artista desconhecido",
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: Colors.grey,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 1,
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: 30,
                                  height: 65,
                                  child: IconButton(
                                    icon: Icon(
                                      Icons.more_horiz_outlined,
                                      color:
                                          Theme.of(context)
                                              .extension<CustomColors>()!
                                              .textForce,
                                    ),
                                    onPressed: () async {
                                      final tag =
                                          mscAudPl.actlist.viewingPlaylist.tag;
                                      final isUp = await DatabaseHelper.instance
                                          .isLastUped(
                                            idMsc: item.id,
                                            idPlaylist: tag,
                                          );
                                      final isCheck = mscAudPl.checkpoint
                                          .isCheckpoint(
                                            currentMusic: index,
                                            currentSetList: tag,
                                          );

                                      final isDesup = await DatabaseHelper
                                          .instance
                                          .isLastDesuped(
                                            idMsc: item.id,
                                            idPlaylist: tag,
                                          );

                                      final currentItem = mscAudPl.actlist.songsAll.firstWhereOrNull(
                                              (song) => song.id == item.id) ?? item;

                                      showPopupOptions(
                                        context,
                                        item.title,
                                        moreOptions(context, currentItem),
                                        actionState: ActionState(
                                          isUp: isUp,
                                          isCheck: isCheck,
                                          isDesup: isDesup,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    widget.withReorder ?? false
                        ? ReorderableDragStartListener(
                          index: index,
                          child: Container(
                            color: corFundo,
                            width: 25,
                            height: 65,
                            child: Icon(
                              Icons.unfold_more_sharp,
                              color:
                                  Theme.of(
                                    context,
                                  ).extension<CustomColors>()!.textForce,
                            ),
                          ),
                        )
                        : SizedBox.shrink(),
                  ],
                ),
              );

              return Column(
                key: ValueKey(item.id),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: children,
              );
            }

            if (widget.withReorder ?? false) {
              return ReorderableListView.builder(
                onReorder: onReorder,
                scrollController: _scrollController,
                cacheExtent: 650,
                itemCount: mutableSongs.length,
                itemBuilder: itemBuilder,
              );
            }

            return ScrollablePositionedList.builder(
              itemScrollController: _itemScrollController,
              itemCount: mutableSongs.length,
              itemBuilder: itemBuilder,
              minCacheExtent: 650,
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
            );
          },
        );
      },
    );
  }
}
