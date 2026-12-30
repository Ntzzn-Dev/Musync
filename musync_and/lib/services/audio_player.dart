import 'dart:async';
import 'dart:developer';
import 'dart:math' as mt;
import 'package:collection/collection.dart';
import 'package:musync_and/helpers/enum_helpers.dart';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:musync_and/helpers/preferences_helper.dart';
import 'package:musync_and/helpers/artwork_helper.dart';
import 'package:musync_and/audit/image_flow/image_audit.dart';
import 'package:musync_and/services/actionlist.dart';
import 'package:musync_and/helpers/audio_player_helper.dart';
import 'package:musync_and/helpers/database_helper.dart';
import 'package:musync_and/services/ekosystem.dart';
import 'package:musync_and/services/media_atual.dart';
import 'package:musync_and/services/playlists.dart';
import 'package:musync_and/utils/lastlist.dart';

class MusyncAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  AudioPlayer audPl = AudioPlayer();
  ValueNotifier<int> currentIndex = ValueNotifier(0);
  final ValueNotifier<int> queueOrderVersion = ValueNotifier(0);
  final _equality = const DeepCollectionEquality();

  final actlist = ActionList();
  LastList checkpoint = LastList.initEmpty();

  late List<Playlists> playlists;

  static late ValueNotifier<MediaAtual> mediaAtual;

  void reorganizeSongsAtual(Map<String, dynamic> ordem) {
    //songsAtual.sort((a, b) {
    //  final posA = ordem[a.id.split('/').last] ?? 0;
    //  final posB = ordem[b.id.split('/').last] ?? 0;
    //  return posA.compareTo(posB);
    //});
  }

  MediaControl get shuffleButton {
    switch (shuffleMode.value) {
      case ModeShuffleEnum.shuffleOff:
        return MediaControl.custom(
          androidIcon: 'drawable/ic_random_off',
          label: 'Aleatorizar Off',
          name: 'random',
        );
      case ModeShuffleEnum.shuffleNormal:
        return MediaControl.custom(
          androidIcon: 'drawable/ic_random_on',
          label: 'Aleatorizar On',
          name: 'random',
        );
      case ModeShuffleEnum.shuffleOptional:
        return MediaControl.custom(
          androidIcon: 'drawable/ic_random_opcional',
          label: 'Aleatorizar Optional',
          name: 'random',
        );
    }
  }

  String? _lastUpedId;
  String? _upPlaylistTag;
  int _upRequest = 0;

  Future<void> refreshUpButton() async {
    final request = ++_upRequest;
    final tag = actlist.atualPlaylist.value.tag;
    if (_upPlaylistTag != tag) {
      _upPlaylistTag = tag;
      if (_lastUpedId != null) {
        _lastUpedId = null;
        _broadcastState();
      }
    }
    try {
      final id = await DatabaseHelper.instance.lastUpedId(tag);
      if (request != _upRequest || id == _lastUpedId) return;
      _lastUpedId = id;
      _broadcastState();
    } catch (error, stackTrace) {
      log('Erro ao atualizar o botão Upar: $error', stackTrace: stackTrace);
    }
  }

  MediaControl get _upButton {
    final lastUped = _lastUpedId != null && _lastUpedId == mediaItem.value?.id;
    return MediaControl.custom(
      androidIcon:
          lastUped ? 'drawable/ic_up_pressed' : 'drawable/ic_up_default',
      label: 'Upar',
      name: 'up',
    );
  }

  ProgressiveAudioSource? _loadingSource;

  void _broadcastState([PlaybackEvent? event]) {
    // setAudioSource emite idle antes de loading. O audio_service encerra
    // o serviço ao receber idle, inclusive durante uma troca de faixa.
    final state = audPl.processingState;
    final switching = _loadingSource != null && state == ProcessingState.idle;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          shuffleButton,
          MediaControl.skipToPrevious,
          if (audPl.playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
          _upButton,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
          MediaAction.custom,
        },
        processingState:
            const {
              ProcessingState.idle: AudioProcessingState.idle,
              ProcessingState.loading: AudioProcessingState.loading,
              ProcessingState.buffering: AudioProcessingState.buffering,
              ProcessingState.ready: AudioProcessingState.ready,
              ProcessingState.completed: AudioProcessingState.completed,
            }[switching ? ProcessingState.loading : state]!,
        playing: audPl.playing,
        updatePosition: audPl.position,
        bufferedPosition: audPl.bufferedPosition,
        speed: audPl.speed,
        queueIndex: event?.currentIndex ?? audPl.currentIndex,
      ),
    );
  }

  @override
  Future customAction(String name, [Map<String, dynamic>? extras]) async {
    switch (name) {
      case 'random':
        setShuffleModeEnabled();
        break;
      case 'up':
        await updateSongUpState(isUp: true);
        break;
      default:
        log('Ação customizada desconhecida: $name');
    }
  }

  Future<List<MediaItem>?> updateSongUpState({
    String? playlistTag,
    MediaItem? song,
    required bool isUp,
    bool bulk = false,
    bool updateQueue = true,
  }) async {
    final tag = playlistTag ?? actlist.atualPlaylist.value.tag;
    final MediaItem targetSong;
    if (song != null) {
      targetSong = song;
    } else {
      final index = currentIndex.value;
      final currentSongs = actlist.getMediaItemsFromQueue();
      if (index < 0 || index >= currentSongs.length) return null;
      targetSong = currentSongs[index];
    }

    if (isUp) {
      if (bulk) {
        await DatabaseHelper.instance.upInPlaylistForBulk(
          tag,
          targetSong.id,
          targetSong.title,
        );
      } else {
        await DatabaseHelper.instance.upInPlaylist(
          tag,
          targetSong.id,
          targetSong.title,
        );
      }
    } else {
      await DatabaseHelper.instance.desupInPlaylist(
        tag,
        targetSong.id,
        targetSong.title,
      );
    }

    if (updateQueue && tag == actlist.atualPlaylist.value.tag) {
      unawaited(refreshUpButton());
    }

    final playlistId = int.tryParse(tag);
    if (playlistId != null) {
      await DatabaseHelper.instance.updatePlaylist(
        playlistId,
        orderMode: enumToInt(ModeOrderEnum.up),
      );
    }

    if (!updateQueue || tag != actlist.atualPlaylist.value.tag) return null;

    final reordered = await DatabaseHelper.instance.reorderToUp(
      tag,
      actlist.getMediaItemsFromQueue(),
    );
    if (reordered.isEmpty) return null;

    reorganizeQueue(songs: reordered);
    if (actlist.viewingPlaylist.tag == tag) {
      actlist.songsAllPlaylist = reordered;
    }

    queueOrderVersion.value++;
    return reordered;
  }

  Future<void> searchPlaylists() async {
    playlists = await DatabaseHelper.instance.searchPlaylists();

    if (!playlists.any((pl) => pl.title == actlist.mainPlaylist.title)) {
      int id = int.tryParse(actlist.mainPlaylist.tag) ?? 0;

      playlists.insert(
        0,
        Playlists(
          id: id,
          title: actlist.mainPlaylist.title,
          subtitle: actlist.mainPlaylist.subtitle,
          orderMode: 0,
        ),
      );
    }

    if (!playlists.any((pl) => pl.title == actlist.atualPlaylist.value.title)) {
      int id = int.tryParse(actlist.atualPlaylist.value.tag) ?? -1;

      playlists.insert(
        0,
        Playlists(
          id: id,
          title: actlist.atualPlaylist.value.title,
          subtitle: actlist.atualPlaylist.value.subtitle,
          orderMode: 0,
        ),
      );
    }
  }

  Future<void> skipPlaylist(bool next) async {
    await searchPlaylists();
    List<int> idsPls = playlists.map((pl) => pl.id).toList();

    int currentIndex = idsPls.indexOf(
      int.tryParse(actlist.atualPlaylist.value.tag) ?? 0,
    );
    if (actlist.atualPlaylist.value.tag == actlist.mainPlaylist.tag) {
      currentIndex = 1;
    }

    final nextIndex = (currentIndex + (next ? 1 : -1)) % idsPls.length;
    final idNext = idsPls[nextIndex];

    final nextPlaylist = playlists.firstWhere((pl) => pl.id == idNext);

    actlist.setSetList(
      SetListType.atual,
      SetList(
        title: nextPlaylist.title,
        subtitle: nextPlaylist.subtitle,
        tag: nextPlaylist.id.toString(),
      ),
    );

    List<MediaItem> newsongs = await nextPlaylist.findMusics();

    if (newsongs.isEmpty) newsongs = actlist.songsAllPlaylist;

    await recreateQueue(songs: newsongs);
  }

  void savePl(SetList setList) async {
    await PreferencesHelper.setLastPlaylist(setList.tag);

    actlist.setSetList(SetListType.atual, setList);
  }

  void saveInd(int mscInd) async {
    await PreferencesHelper.setLastMusic(mscInd);
  }

  Future<void> setCurrentTrack({int? index}) async {
    if (index != null) {
      saveInd(index);
    } else {
      index = 0;
    }
    if (actlist.queueIsEmpty()) return;
    currentIndex.value = index;
    final item = actlist.queueList[index];
    await item.execute();
  }

  Future<void> executeMusic(ProgressiveAudioSource src, MediaItem item) async {
    _loadingSource = src;
    ImageAudit.record('notification.publish.executeMusic', item);
    mediaItem.add(item);
    unawaited(_resolveAndPublishArt(item));
    try {
      await audPl.setAudioSource(src);
    } on PlayerInterruptedException {
      // Outra faixa ou um comando de parada interrompeu o carregamento.
    } on PlayerException catch (error, stackTrace) {
      log('Erro ao carregar a música: $error', stackTrace: stackTrace);
      if (_loadingSource == src) await pause();
    } finally {
      if (_loadingSource == src) {
        _loadingSource = null;
        if (audPl.processingState == ProcessingState.idle) _broadcastState();
      }
    }
  }

  Future<void> _resolveAndPublishArt(MediaItem item) async {
    if (item.artUri != null || item.extras?['songId'] is! int) return;
    try {
      final resolved = await ArtworkHelper.withArtUri(item);
      if (mediaItem.value?.id == item.id && resolved.artUri != null) {
        actlist.updateMediaItem(resolved);
        ImageAudit.record('notification.publish.resolved', resolved);
        mediaItem.add(resolved);
        musyncMediaUpdateNotifier.notifyMediaChanged(resolved);
      }
    } catch (error, stackTrace) {
      ImageAudit.record('notification.resolve.error', item, error, stackTrace);
      log('Erro ao resolver capa da música: $error', stackTrace: stackTrace);
    }
  }

  Future<void> initSongs({required List<MediaItem> songs}) async {
    actlist.setSetList(SetListType.atual, actlist.mainPlaylist);
    actlist.setMusicListAtual(songs);
    _resolveArtworkUris(songs);
    final initialItem = actlist.getMusicAtual(0);

    if (initialItem != null) {
      mediaAtual = ValueNotifier(MediaAtual.fromMediaItem(initialItem));
    }

    await searchPlaylists();

    actlist.atualPlaylist.addListener(refreshUpButton);
    unawaited(refreshUpButton());
    audPl.playbackEventStream.listen(_broadcastState);

    unawaited(setCurrentTrack());

    queue.add(actlist.getMediaItemsFromQueue());

    audPl.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) {
        playNext(true);
      }
    });
  }

  Future<void> _resolveArtworkUris(List<MediaItem> songs) async {
    await Future.wait(
      songs.map((song) async {
        if (song.artUri != null || song.extras?['songId'] is! int) return;
        try {
          final resolved = await ArtworkHelper.withArtUri(song);
          if (resolved.artUri != null) {
            actlist.updateMediaItem(resolved);
            if (mediaItem.value?.id == resolved.id) {
              ImageAudit.record('notification.publish.batch', resolved);
              mediaItem.add(resolved);
              musyncMediaUpdateNotifier.notifyMediaChanged(resolved);
            }
          }
        } catch (error, stackTrace) {
          ImageAudit.record('notification.batch.error', song, error, stackTrace);
        }
      }),
    );
  }

  Future<bool> recreateQueue({required List<MediaItem> songs}) async {
    final currentQueue = queue.value;
    final currentSetListQueue = actlist.getMediaItemsFromQueue();
    if (_equality.equals(
          songs.map((e) => e.id).toList(),
          currentQueue.map((e) => e.id).toList(),
        ) &&
        _equality.equals(
          songs.map((e) => e.id).toList(),
          currentSetListQueue.map((e) => e.id).toList(),
        )) {
      log('Fila já está atualizada, não será recriada.');
      return false;
    }

    final idAtual =
        (actlist.queueList[currentIndex.value] as MusicItem).mediaItem.id;

    actlist.setMusicListAtual(songs);

    if (eko.conected.value) {
      eko.sendMessage({'action': 'request_data', 'data': ''});

      queue.add(songs);
    } else {
      final indiceNewList = actlist.queueList.indexWhere(
        (e) => (e as MusicItem).mediaItem.id == idAtual,
      );

      unawaited(setCurrentTrack(index: indiceNewList != -1 ? indiceNewList : 0));

      queue.add(songs);

      if (shuffleMode.value != ModeShuffleEnum.shuffleOff) {
        reshuffle();
      }
    }
    return true;
  }

  void reorganizeQueue({required List<MediaItem> songs}) {
    MediaItem? songAtual = actlist.getMusicAtual(
      currentIndex.value == -1 ? 0 : currentIndex.value,
    );

    actlist.setMusicListAtual(songs);

    if (songs.isEmpty) {
      currentIndex.value = 0;
    } else {
      final newIndex =
          songAtual == null
              ? -1
              : songs.indexWhere((song) => song.id == songAtual.id);
      currentIndex.value = newIndex == -1 ? 0 : newIndex;
    }

    queue.add(songs);

    if (songs.isNotEmpty && shuffleMode.value != ModeShuffleEnum.shuffleOff) {
      reshuffle();
    }
  }

  Stream<Duration> get positionStream => audPl.positionStream;

  Stream<PlayerState> get playerStateStream => audPl.playerStateStream;

  Duration? get position => audPl.position;

  Duration? get duration => audPl.duration;

  Stream<bool> get playingStream => audPl.playingStream;

  ValueNotifier<ModeShuffleEnum> shuffleMode = ValueNotifier<ModeShuffleEnum>(
    ModeShuffleEnum.shuffleOff,
  );

  ValueNotifier<ModeLoopEnum> loopMode = ValueNotifier<ModeLoopEnum>(
    ModeLoopEnum.off,
  );

  void setShuffleModeEnabled() {
    shuffleMode.value = enumNext(shuffleMode.value, ModeShuffleEnum.values);
    reshuffle();
    _broadcastState();

    if (eko.conected.value) {
      eko.sendEkoShuffle(shuffleMode.value);
    }
  }

  ModeShuffleEnum isShuffleEnabled() {
    return shuffleMode.value;
  }

  void setLoopModeEnabled() {
    loopMode.value = enumNext(loopMode.value, ModeLoopEnum.values);
    if (eko.conected.value) {
      eko.sendEkoLoop(loopMode.value);
    }
  }

  ModeLoopEnum isLoopEnabled() {
    return loopMode.value;
  }

  @override
  Future<void> play() async {
    _idleTimer?.cancel();
    if (!audPl.playing) await audPl.play();
  }

  @override
  Future<void> pause() async {
    await audPl.pause();
    if (modoDeEnergia == 1) {
      _startIdleTimer();
    }
  }

  @override
  Future<void> stop() async {
    _idleTimer?.cancel();
    _loadingSource = null;
    await audPl.stop();
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) async {
    await audPl.seek(position);
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (eko.conected.value) {
      sendMediaIndex(index);
    } else {
      unawaited(setCurrentTrack(index: index));
      if (shuffleMode.value != ModeShuffleEnum.shuffleOff) {
        reshuffle();
      }
      unawaited(play());
    }
  }

  void sendMediaIndexShuffleOutOfLimits(String first, String last) {
    final min = actlist.songsAllPlaylist.indexWhere((msc) => msc.id == first);

    final max = actlist.songsAllPlaylist.indexWhere((msc) => msc.id == last);

    if (min == -1 || max == -1) {
      return;
    }

    final random = mt.Random();
    final index =
        min +
        random.nextInt(max - min + 1); //CORRIGIR PARA ITENS DA SEGUNDA METADE
    log(index.toString());
    sendMediaIndex(index);
  }

  void sendMediaIndex(int index) {
    if (eko.conected.value) {
      int indexRelative = index - Ekosystem.indexInitial;
      eko.sendMessage({
        'action': 'newindex',
        'data': indexRelative,
        'DEVE SER APAGADO': '',
        'index': index,
        'indexInicial': Ekosystem.indexInitial,
      });
      log('$indexRelative ${Ekosystem.indexInitial}');
    }

    //setMediaIndex(index);
  }

  void setMediaIndex(int index) {
    final item = actlist.getMusicAtual(index);
    if (item == null) return;

    musyncMediaUpdateNotifier.notifyMediaChanged(item);

    currentIndex.value = index;
    ImageAudit.record('notification.publish.setMediaIndex', item);
    mediaItem.add(item);
    _broadcastState();
    _resolveAndPublishArt(item);
  }

  @override
  Future<void> skipToNext() async {
    await playNext(false);
  }

  @override
  Future<void> skipToPrevious() async {
    if (audPl.position > Duration(seconds: 5)) {
      await audPl.seek(Duration.zero);
    } else {
      await playPrevious();
    }
  }

  /* MODO BALACEADO */
  Timer? _idleTimer;

  static const Duration idleTimeout = Duration(hours: 1);

  void _startIdleTimer() {
    _idleTimer?.cancel();
    _idleTimer = Timer(idleTimeout, () async {

      final isPlaying = audPl.playing;

      if (!isPlaying) {
        await _shutdownService();
      }
    });
  }

  Future<void> _shutdownService() async {
    _idleTimer?.cancel();

    await stop();
  }
}

class MusyncMediaUpdateNotifier extends ChangeNotifier {
  late MediaItem _lastUpdate;

  MediaItem get lastUpdate => _lastUpdate;

  void notifyMediaChanged(MediaItem value) {
    _lastUpdate = value;
    notifyListeners();
  }
}

final musyncMediaUpdateNotifier = MusyncMediaUpdateNotifier();
