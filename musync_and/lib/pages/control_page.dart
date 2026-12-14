import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:musync_and/widgets/control_actions.dart';
import 'package:musync_and/helpers/audio_player_helper.dart';
import 'package:musync_and/helpers/database_helper.dart';
import 'package:musync_and/helpers/enum_helpers.dart';
import 'package:musync_and/helpers/menu_helper.dart';
import 'package:musync_and/services/ekosystem.dart';
import 'package:musync_and/widgets/sound_control.dart';

class ControlPage extends StatefulWidget {
  const ControlPage({super.key});

  @override
  State<ControlPage> createState() => _ControlPageState();
}

class _ControlPageState extends State<ControlPage> {
  Stream<String> _timeStream() async* {
    yield* Stream.periodic(const Duration(seconds: 1), (_) {
      return DateFormat('HH:mm').format(DateTime.now());
    });
  }

  SwapBtns swapBtns = SwapBtns.playlist;

  @override
  void initState() {
    super.initState();
    swapBtns = eko.conected.value ? SwapBtns.up : SwapBtns.playlist;
  }

  @override
  void dispose() {
    super.dispose();
  }

  Widget _buildMarkerButton({required bool isUp}) {
    return ValueListenableBuilder<int>(
      valueListenable: mscAudPl.currentIndex,
      builder: (context, currentIndex, _) {
        final queue = mscAudPl.actlist.getMediaItemsFromQueue();
        if (currentIndex < 0 || currentIndex >= queue.length) {
          return buildButton(
            Icon(isUp ? Icons.favorite_border : Icons.heart_broken, size: 45),
            () async {
              await mscAudPl.updateSongUpState(isUp: isUp);
            },
            2 / 2,
            1,
          );
        }

        final song = queue[currentIndex];
        final playlistTag = mscAudPl.actlist.atualPlaylist.value.tag;
        return ValueListenableBuilder<int>(
          valueListenable: mscAudPl.queueOrderVersion,
          builder: (context, version, child) => FutureBuilder<bool>(
            future:
                isUp
                    ? DatabaseHelper.instance.isLastUped(
                      idMsc: song.id,
                      idPlaylist: playlistTag,
                    )
                    : DatabaseHelper.instance.isLastDesuped(
                      idMsc: song.id,
                      idPlaylist: playlistTag,
                    ),
            builder: (context, snapshot) {
              final isActive = snapshot.data ?? false;
              return buildButton(
                Icon(
                  isUp
                      ? (isActive ? Icons.favorite : Icons.favorite_border)
                      : Icons.heart_broken,
                  size: 45,
                ),
                () async {
                  await mscAudPl.updateSongUpState(isUp: isUp);
                },
                2 / 2,
                1,
                backgroundColor: isActive ? Theme.of(context).colorScheme.primary : null,
                foregroundColor: isActive ? Theme.of(context).colorScheme.onPrimary : null,
              );
            },
          ),
        );
      },
    );
  }

  Widget buildExtraPlayerButtons(ExtraButtonTypes type) {
    switch (type) {
      case ExtraButtonTypes.nextBtn:
        switch (swapBtns) {
          case SwapBtns.up:
            return _buildMarkerButton(isUp: false);
          case SwapBtns.playlist:
            return buildButton(
              Icon(Icons.keyboard_double_arrow_right_sharp, size: 45),
              () async {
                await mscAudPl.skipPlaylist(true);
                setState(() {});
              },
              2 / 2,
              1,
            );
          case SwapBtns.checkpoint:
            return ValueListenableBuilder<int>(
              valueListenable: mscAudPl.currentIndex,
              builder: (_, currentMusic, __) {
                final isSelected = mscAudPl.checkpoint.isCheckpoint(
                  currentMusic: currentMusic,
                  currentSetList: mscAudPl.actlist.atualPlaylist.value.tag,
                );

                return buildButton(
                  Icon(Icons.adjust, size: 45),
                  () async {
                    mscAudPl.checkpoint.setNewLast(
                      idMusic: mscAudPl.currentIndex.value,
                      idSetList: mscAudPl.actlist.atualPlaylist.value.tag,
                    );
                    setState(() {});
                  },
                  2 / 2,
                  1,
                  backgroundColor: isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.surfaceContainerHighest,
                  foregroundColor: isSelected ? Theme.of(context).colorScheme.surfaceContainerHighest : Theme.of(context).colorScheme.primary,
                );
              },
            );
        }
      case ExtraButtonTypes.prevBtn:
        switch (swapBtns) {
          case SwapBtns.up:
            return _buildMarkerButton(isUp: true);
          case SwapBtns.playlist:
            return buildButton(
              Icon(Icons.keyboard_double_arrow_left_sharp, size: 45),
              () async {
                await mscAudPl.skipPlaylist(false);
                setState(() {});
              },
              2 / 2,
              1,
            );
          case SwapBtns.checkpoint:
            return buildButton(
              Icon(Icons.track_changes_rounded, size: 45),
              () async {
                loadAnyPlaylist(
                  ultimaPlaylist: mscAudPl.checkpoint.idSetList,
                  ultimaMusica: mscAudPl.checkpoint.idMusic,
                );
                setState(() {});
              },
              2 / 2,
              1,
            );
        }
      case ExtraButtonTypes.modal:
        return buildButton(
          Icon(Icons.swap_horiz_rounded, size: 45),
          () async {
            setState(() {
              swapBtns = enumNext(swapBtns, SwapBtns.values);
              if (eko.conected.value && swapBtns == SwapBtns.playlist) {
                showSnack(
                  'Indisponível enquanto conectado ao desktop',
                  context,
                );
                swapBtns = enumNext(swapBtns, SwapBtns.values);
              }
            });
          },
          2 / 2,
          1,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top),
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Stack(
          children: [
            Column(
              children: [
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 4,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    height: 130,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        StreamBuilder<MediaItem?>(
                          stream: mscAudPl.mediaItem,
                          builder: (context, snapshot) {
                            final mediaItem = snapshot.data;

                            if (mediaItem == null) {
                              return const Text("...");
                            }
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 0,
                              ),
                              child: Column(
                                children: [
                                  titleText(mediaItem.title, 20),
                                  titleText(mediaItem.artist ?? '', 13),
                                ],
                              ),
                            );
                          },
                        ),
                        buildSliderMusic(),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    buildAudioHandlerButtons(ButtonTypes.prev),
                    const SizedBox(width: 10),
                    buildPlayPauseButton(),
                    const SizedBox(width: 10),
                    buildAudioHandlerButtons(ButtonTypes.next),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    buildAudioHandlerButtons(ButtonTypes.shuffle),
                    const SizedBox(width: 10),
                    buildAudioHandlerButtons(ButtonTypes.repeat),
                  ],
                ),
                const SizedBox(height: 10),
                SoundControl(),
                const SizedBox(height: 10),
                ValueListenableBuilder(
                  valueListenable: mscAudPl.actlist.atualPlaylist,
                  builder: (context, playlist, _) {
                    return SizedBox(
                      height: 130,
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: Card(
                              elevation: 6,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    alignment: Alignment.center,
                                    child: StreamBuilder<String>(
                                      stream: _timeStream(),
                                      builder: (context, snapshot) {
                                        final time = snapshot.data ?? '--:--';

                                        return Text(
                                          time,
                                          style: const TextStyle(
                                            fontSize: 42,
                                            fontWeight: FontWeight.bold,
                                            fontFamily: "Digital",
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                  Container(
                                    alignment: Alignment.center,
                                    child: Text(
                                      DateFormat(
                                        "d 'de' MMM 'de' y",
                                        "pt_BR",
                                      ).format(DateTime.now()),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        fontFamily: "Digital",
                                        color: Theme.of(context).colorScheme.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Card(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              elevation: 4,
                              child: Padding(
                                padding: EdgeInsets.symmetric(vertical: 15),
                                child: Column(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                        vertical: 0,
                                      ),
                                      child: Column(
                                        children: [
                                          titleText(playlist.title, 20),
                                          titleText(playlist.subtitle, 13),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 22.0,
                                          ),
                                          child: StreamBuilder<List<MediaItem>>(
                                            stream: mscAudPl.queue,
                                            initialData: mscAudPl.queue.value,
                                            builder: (context, queueSnapshot) {
                                              final musicCount =
                                                  queueSnapshot.data?.length ?? 0;
                                              return ValueListenableBuilder<int>(
                                                valueListenable: mscAudPl.currentIndex,
                                                builder: (context, currentIndex, _) {
                                                  final colors = Theme.of(context).colorScheme;
                                                  return Stack(
                                                    clipBehavior: Clip.none,
                                                    children: [
                                                      Positioned(
                                                        left: 10,
                                                        top: 7,
                                                        child: Container(
                                                          width: 40,
                                                          height: 40,
                                                          alignment: Alignment.center,
                                                          decoration: BoxDecoration(
                                                            color: colors.primaryContainer,
                                                            shape: BoxShape.circle,
                                                          ),
                                                          child: Padding(
                                                            padding: const EdgeInsets.only(
                                                              bottom: 4,
                                                              right: 4,
                                                            ),
                                                            child: Align(
                                                              alignment: Alignment.bottomRight,
                                                              child: Text(
                                                                '$musicCount',
                                                                style: TextStyle(
                                                                  fontSize: 15,
                                                                  fontWeight: FontWeight.bold,
                                                                  color: colors.primary,
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      Container(
                                                        width: 32,
                                                        height: 32,
                                                        alignment: Alignment.center,
                                                        decoration: BoxDecoration(
                                                          color: colors.primary,
                                                          shape: BoxShape.circle,
                                                        ),
                                                        child: Text(
                                                          '${currentIndex + 1}',
                                                          style: TextStyle(
                                                            fontWeight: FontWeight.bold,
                                                            color: colors.onPrimary,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  );
                                                },
                                              );
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    buildExtraPlayerButtons(ExtraButtonTypes.prevBtn),
                    const SizedBox(width: 10),
                    buildExtraPlayerButtons(ExtraButtonTypes.modal),
                    const SizedBox(width: 10),
                    buildExtraPlayerButtons(ExtraButtonTypes.nextBtn),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
