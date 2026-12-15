import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:musync_and/helpers/audio_player_helper.dart';
import 'package:musync_and/helpers/enum_helpers.dart';
import 'package:musync_and/services/actionlist.dart';
import 'package:musync_and/services/audio_player.dart';
import 'package:musync_and/services/ekosystem.dart';
import 'package:musync_and/services/media_atual.dart';

// Módulo player ------------------------------------------------------------------------
Widget buildTrackInfoPanel({required double height}) {
  return Card(
    margin: EdgeInsets.symmetric(vertical: 4),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    elevation: 4,
    child: SizedBox(
      width: double.infinity,
      height: height,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            StreamBuilder<MediaItem?>(
              stream: mscAudPl.mediaItem,
              builder: (context, snapshot) {
                final mediaItem = snapshot.data;
                if (mediaItem == null) return const Text('...');

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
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
  );
}

Widget buildSliderMusic() {
  if (eko.conected.value) {
    return ValueListenableBuilder<MediaAtual>(
      valueListenable: MusyncAudioHandler.mediaAtual,
      builder: (context, value, child) {
        return ValueListenableBuilder<Duration>(
          valueListenable: value.position,
          builder: (context, pos, child) {
            return _buildSlider(context, pos, media: value);
          },
        );
      },
    );
  }

  return StreamBuilder<Duration>(
    stream: mscAudPl.positionStream,
    builder: (context, snapshot) {
      final position = snapshot.data ?? Duration.zero;
      final total = mscAudPl.duration ?? Duration.zero;

      return _buildSlider(context, position, total: total);
    },
  );
}

Widget _buildSlider(
  BuildContext context,
  Duration position, {
  Duration? total,
  MediaAtual? media,
}) {
  final Duration durationTotal = media?.total ?? total ?? Duration.zero;

  final int maxMs = durationTotal.inMilliseconds;
  final int posMs = position.inMilliseconds.clamp(0, maxMs);

  return Column(
    children: [
      SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: 2,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
          overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
        ),
        child: Slider(
          min: 0,
          max: maxMs.toDouble(),
          value: posMs.toDouble(),
          onChanged: (value) {
            final target = Duration(milliseconds: value.toInt());
            if (eko.conected.value) {
              media?.seek(target);
            } else {
              mscAudPl.seek(target);
            }
          },
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              formatDuration(position, false),
              style: const TextStyle(fontFamily: 'Default-Thin'),
            ),
            if (eko.conected.value)
              Text(
                'CONECTADO AO DESKTOP',
                style: TextStyle(
                  fontFamily: 'Default-Thin',
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            Text(
              formatDuration(durationTotal, false),
              style: const TextStyle(fontFamily: 'Default-Thin'),
            ),
          ],
        ),
      ),
    ],
  );
}

// Módulo Play/Pause --------------------------------------------------------------------
Widget buildPlayPauseButton({bool fillHeight = false}) {
  if (eko.conected.value) {
    return ValueListenableBuilder<MediaAtual>(
      valueListenable: MusyncAudioHandler.mediaAtual,
      builder: (context, mediaAtual, child) {
        return ValueListenableBuilder<bool>(
          valueListenable: mediaAtual.isPlaying,
          builder: (context, isPlaying, child) {
            return buildButton(
              icon: Icon(
                isPlaying ? Icons.pause_outlined : Icons.play_arrow_outlined,
                size: 45,
              ),
              onPressed: () {
                mediaAtual.sendPauseAndPlay(!isPlaying);
              },
              aspect: 1,
              flex: 1,
              fillHeight: fillHeight,
            );
          },
        );
      },
    );
  }

  return StreamBuilder<bool>(
    stream: mscAudPl.playingStream,
    builder: (context, snapshot) {
      final isPlaying = snapshot.data ?? false;
      return buildButton(
        icon: Icon(
          isPlaying ? Icons.pause_outlined : Icons.play_arrow_outlined,
          size: 45,
        ),
        onPressed: () {
          isPlaying ? mscAudPl.pause() : mscAudPl.play();
        },
        aspect: 1,
        flex: 1,
        fillHeight: fillHeight,
      );
    },
  );
}

// Módulo aleatório/Repetição -----------------------------------------------------------
Widget buildShuffleRepeatButtons() {
  return Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      buildAudioHandlerButtons(
        ButtonTypes.shuffle,
        fillWidth: true,
      ),
      const SizedBox(width: 10),
      buildAudioHandlerButtons(
        ButtonTypes.repeat,
        fillWidth: true,
      ),
    ],
  );
}

// Módulo anterior/próximo --------------------------------------------------------------
Widget buildPlayerButtons({bool fillHeight = false}) {
  return Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      buildAudioHandlerButtons(
          ButtonTypes.prev,
          fillHeight: fillHeight
      ),
      const SizedBox(width: 10),
      buildPlayPauseButton(fillHeight: fillHeight),
      const SizedBox(width: 10),
      buildAudioHandlerButtons(
          ButtonTypes.next,
          fillHeight: fillHeight
      ),
    ],
  );
}

Widget buildAudioHandlerButtons(
  ButtonTypes type, {
  bool fillWidth = false,
  bool fillHeight = false,
}) {
  switch (type) {
    case ButtonTypes.next:
      return ValueListenableBuilder<ModeShuffleEnum>(
        valueListenable: mscAudPl.shuffleMode,
        builder: (context, value, child) {
          return buildButton(
            icon: value != ModeShuffleEnum.shuffleOptional
                ? Icon(Icons.keyboard_double_arrow_right_sharp, size: 45)
                : Image.asset(
                  'assets/dice.png',
                  color: Theme.of(context).colorScheme.primary,
                  colorBlendMode: BlendMode.srcIn,
                  width: 45,
                ),
            onPressed: () async => await mscAudPl.skipToNext(),
            aspect: 1,
            flex: 1,
            fillHeight: fillHeight,
          );
        },
      );
    case ButtonTypes.prev:
      return buildButton(
        icon: Icon(Icons.keyboard_double_arrow_left_sharp, size: 45),
        onPressed: () async => await mscAudPl.skipToPrevious(),
        aspect: 1,
        flex: 1,
        fillHeight: fillHeight,
      );
    case ButtonTypes.shuffle:
      return ValueListenableBuilder<ModeShuffleEnum>(
        valueListenable: mscAudPl.shuffleMode,
        builder: (context, value, child) {
          return buildButton(
            icon: value != ModeShuffleEnum.shuffleOptional
                ? Icon(
                  value == ModeShuffleEnum.shuffleNormal
                      ? Icons.shuffle
                      : Icons.arrow_right_alt_rounded,
                  size: 45,
                )
                : Image.asset(
                  'assets/dice.png',
                  color: Theme.of(context).colorScheme.primary,
                  colorBlendMode: BlendMode.srcIn,
                  width: 45,
                ),
            onPressed: () => mscAudPl.setShuffleModeEnabled(),
            aspect: 3 / 2,
            flex: 2,
            fillWidth: fillWidth,
          );
        },
      );
    case ButtonTypes.repeat:
      return ValueListenableBuilder<ModeLoopEnum>(
        valueListenable: mscAudPl.loopMode,
        builder: (context, value, child) {
          return buildButton(
            icon: Icon(
              value == ModeLoopEnum.off
                  ? Icons.arrow_right_alt_rounded
                  : value == ModeLoopEnum.all
                  ? Icons.repeat_rounded
                  : Icons.repeat_one_rounded,
              size: 45,
            ),
            onPressed: () => mscAudPl.setLoopModeEnabled(),
            aspect: 3 / 2,
            flex: 2,
            fillWidth: fillWidth,
          );
        },
      );
  }
}

Widget buildButton({
  required Widget icon,
  required VoidCallback onPressed,
  required double aspect,
  required int flex,
  Color? backgroundColor,
  Color? foregroundColor,
  bool fillWidth = false,
  bool fillHeight = false,
}) {
  final button = ElevatedButton(
    style: ElevatedButton.styleFrom(
      padding: const EdgeInsets.all(15),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
    ),
    onPressed: onPressed,
    child: icon,
  );

  final child = fillWidth
          ? SizedBox.expand(child: button)
          : fillHeight
          ? SizedBox(height: double.infinity, child: button)
          : AspectRatio(aspectRatio: aspect, child: button);

  return Expanded(flex: flex, child: child);
}

// Módulo Relógio/Playlist --------------------------------------------------------------
Widget buildPlaylistStatusPanel() {
  return ValueListenableBuilder<SetList>(
    valueListenable: mscAudPl.actlist.atualPlaylist,
    builder: (context, playlist, _) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _clockVisor(),
          _playlistInfo(playlist),
        ],
      );
    },
  );
}

Widget _playlistInfo(SetList playlist) {
  return Expanded(
    flex: 1,
    child: Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(children: [
                titleText(playlist.title, 20),
                titleText(playlist.subtitle, 13),
              ]),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: _playlistCounter(),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _playlistCounter() {
  return StreamBuilder<List<MediaItem>>(
    stream: mscAudPl.queue,
    initialData: mscAudPl.queue.value,
    builder: (context, queueSnapshot) {
      final musicCount = queueSnapshot.data?.length ?? 0;
      return ValueListenableBuilder<int>(
        valueListenable: mscAudPl.currentIndex,
        builder: (context, currentIndex, _) {
          final colors = Theme.of(context).colorScheme;
          final trackNumber = currentIndex >= 0 && currentIndex < musicCount
              ? currentIndex + 1
              : 0;

          return SizedBox(
            width: 50,
            height: 48,
            child: Stack(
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
                    child: Align(
                      alignment: Alignment.bottomRight,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 4, right: 4),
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
                    '$trackNumber',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: colors.onPrimary,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

Widget _clockVisor() {
  return Expanded(
    flex: 1,
    child: Card(
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: StreamBuilder<DateTime>(
        stream: Stream<DateTime>.periodic(const Duration(seconds: 1), (_) => DateTime.now()),
        initialData: DateTime.now(),
        builder: (context, snapshot) {
          final now = snapshot.data ?? DateTime.now();
          final colors = Theme.of(context).colorScheme;

          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                DateFormat('HH:mm').format(now),
                style: const TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Digital',
                ),
              ),
              Text(
                DateFormat("d 'de' MMM 'de' y", 'pt_BR').format(now),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Digital',
                  color: colors.primary,
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
