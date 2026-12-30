import 'package:flutter/material.dart';
import 'package:musync_and/helpers/audio_player_helper.dart';
import 'package:musync_and/helpers/up_desup_playlist_helper.dart';
import 'package:musync_and/helpers/enum_helpers.dart';
import 'package:musync_and/services/ekosystem.dart';
import 'package:musync_and/widgets/control_widgets.dart';

class ControlSwapWidgets extends StatefulWidget {
  const ControlSwapWidgets({super.key});

  @override
  State<ControlSwapWidgets> createState() => _ControlSwapWidgetsState();
}

class _ControlSwapWidgetsState extends State<ControlSwapWidgets> {
  SwapBtns swapBtns = eko.conected.value ? SwapBtns.up : SwapBtns.playlist;

  Widget _buildMarkerButton({required bool isUp}) {
    return ValueListenableBuilder<int>(
      valueListenable: mscAudPl.currentIndex,
      builder: (context, currentIndex, _) {
        final queue = mscAudPl.actlist.getMediaItemsFromQueue();
        if (currentIndex < 0 || currentIndex >= queue.length) {
          return buildButton(
            icon: Icon(isUp ? Icons.favorite_border : Icons.heart_broken_outlined, size: 45),
            onPressed: () async {
              await mscAudPl.updateSongUpState(isUp: isUp);
              if (mounted) setState(() {});
            },
            aspect: 1,
            flex: 1,
          );
        }

        final song = queue[currentIndex];
        final playlistTag = mscAudPl.actlist.atualPlaylist.value.tag;
        return ValueListenableBuilder<int>(
          valueListenable: mscAudPl.queueOrderVersion,
          builder: (context, _, __) => FutureBuilder<bool>(
            future: UpDesupPlaylistHelper.isLatest(
              playlistId: playlistTag,
              musicId: song.id,
              isUp: isUp,
            ),
            builder: (context, snapshot) {
              final isActive = snapshot.data ?? false;
              final colors = Theme.of(context).colorScheme;
              return buildButton(
                icon: Icon(
                  isUp
                      ? (isActive ? Icons.favorite : Icons.favorite_border)
                      : Icons.heart_broken_outlined,
                  size: 45,
                ),
                onPressed: () async {
                  await mscAudPl.updateSongUpState(isUp: isUp);
                  if (mounted) setState(() {});
                },
                aspect: 1,
                flex: 1,
                backgroundColor: isActive ? colors.primary : null,
                foregroundColor: isActive ? colors.onPrimary : null,
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildExtraButton(ExtraButtonTypes type) {
    switch (type) {
      case ExtraButtonTypes.prevBtn:
        return _prevActions();
      case ExtraButtonTypes.modal:
        return buildButton(
          icon: const Icon(Icons.swap_horiz_rounded, size: 45),
          onPressed: () {
            setState(() {
              swapBtns = enumNext(swapBtns, SwapBtns.values);
              if (eko.conected.value && swapBtns == SwapBtns.playlist) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Indisponível enquanto conectado ao desktop',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
                swapBtns = enumNext(swapBtns, SwapBtns.values);
              }
            });
          },
          aspect: 1,
          flex: 1,
        );
      case ExtraButtonTypes.nextBtn:
        return _nextActions();
    }
  }

  Widget _prevActions(){
    switch (swapBtns) {
      case SwapBtns.up:
        return _buildMarkerButton(isUp: true);
      case SwapBtns.playlist:
        return buildButton(
          icon: const Icon(Icons.keyboard_double_arrow_left_sharp, size: 45),
          onPressed: () async {
            await mscAudPl.skipPlaylist(false);
            setState(() {});
          },
          aspect: 1,
          flex: 1,
        );
      case SwapBtns.checkpoint:
        return buildButton(
          icon: const Icon(Icons.track_changes_rounded, size: 45),
          onPressed: () async {
            loadAnyPlaylist(
              ultimaPlaylist: mscAudPl.checkpoint.idSetList,
              ultimaMusica: mscAudPl.checkpoint.idMusic,
            );
            setState(() {});
          },
          aspect: 1,
          flex: 1,
        );
    }
  }

  Widget _nextActions(){
    switch (swapBtns) {
      case SwapBtns.up:
        return _buildMarkerButton(isUp: false);
      case SwapBtns.playlist:
        return buildButton(
          icon: const Icon(Icons.keyboard_double_arrow_right_sharp, size: 45),
          onPressed: () async {
            await mscAudPl.skipPlaylist(true);
            setState(() {});
          },
          aspect: 1,
          flex: 1,
        );
      case SwapBtns.checkpoint:
        return ValueListenableBuilder<int>(
          valueListenable: mscAudPl.currentIndex,
          builder: (context, currentMusic, _) {
            final isSelected = mscAudPl.checkpoint.isCheckpoint(
              currentMusic: currentMusic,
              currentSetList: mscAudPl.actlist.atualPlaylist.value.tag,
            );
            final colors = Theme.of(context).colorScheme;
            return buildButton(
              icon: const Icon(Icons.adjust, size: 45),
              onPressed: () {
                mscAudPl.checkpoint.setNewLast(
                  idMusic: mscAudPl.currentIndex.value,
                  idSetList: mscAudPl.actlist.atualPlaylist.value.tag,
                );
                setState(() {});
              },
              aspect: 1,
              flex: 1,
              backgroundColor:
              isSelected ? colors.primary : colors.surfaceContainerHighest,
              foregroundColor:
              isSelected ? colors.surfaceContainerHighest : colors.primary,
            );
          },
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildExtraButton(ExtraButtonTypes.prevBtn),
        const SizedBox(width: 10),
        _buildExtraButton(ExtraButtonTypes.modal),
        const SizedBox(width: 10),
        _buildExtraButton(ExtraButtonTypes.nextBtn),
      ],
    );
  }
}
