import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:musync_and/helpers/audio_player_helper.dart';
import 'package:musync_and/services/folder_visibility.dart';

enum SetListType { main, view, atual }

class ActionList {
  List<MediaItem> songsAll = [];
  List<MediaItem> songsAllPlaylist = [];
  List<SetItem> queueList = [];

  SetList mainPlaylist = SetList();
  SetList viewingPlaylist = SetList();
  ValueNotifier<SetList> atualPlaylist = ValueNotifier(SetList());

  bool queueIsEmpty() {
    final List<MusicItem> songs = queueList.whereType<MusicItem>().toList();
    return songs.isEmpty;
  }

  int getLengthActionsListAtual() {
    return queueList.length;
  }

  MediaItem? getMusicAtual(int index) {
    final songs = queueList.whereType<MusicItem>().toList();
    if (index < 0 || index >= songs.length) return null;
    return songs[index].mediaItem;
  }

  List<MediaItem> getMediaItemsFromQueue() {
    return queueList.whereType<MusicItem>().map((m) => m.mediaItem).toList();
  }

  int getLengthMusicListAtual() {
    final List<MusicItem> songs = queueList.whereType<MusicItem>().toList();
    return songs.length;
  }

  void setMusicListAtual(List<MediaItem> songs) {
    queueList
      ..clear()
      ..addAll(songs.map((media) => MusicItem(mediaItem: media)));
  }

  void updateMediaItem(MediaItem updatedItem) {
    for (var index = 0; index < queueList.length; index++) {
      final item = queueList[index];
      if (item is MusicItem && item.mediaItem.id == updatedItem.id) {
        item.mediaItem = updatedItem;
      }
    }
    _replaceById(songsAll, updatedItem);
    _replaceById(songsAllPlaylist, updatedItem);
  }

  void _replaceById(List<MediaItem> songs, MediaItem updatedItem) {
    final index = songs.indexWhere((item) => item.id == updatedItem.id);
    if (index >= 0) songs[index] = updatedItem;
  }

  void setSetList(SetListType type, SetList list) {
    switch (type) {
      case SetListType.main:
        mainPlaylist = list;
        break;
      case SetListType.view:
        viewingPlaylist = list;
        break;
      case SetListType.atual:
        atualPlaylist.value = atualPlaylist.value.copyWith(
          subtitle: list.subtitle,
          title: list.title,
          tag: list.tag,
        );
        break;
    }
  }

  void addDownloadedSong(MediaItem song, String filePath) {
    if (!songsAll.any((item) => item.id == song.id)) {
      songsAll.add(song);
    }

    final downloadedFolder = FolderVisibility.getFolderName(filePath);
    if (mainPlaylist.tag == downloadedFolder &&
        !songsAllPlaylist.any((item) => item.id == song.id)) {
      songsAllPlaylist.add(song);
    }
  }
}

class SetItem {
  Future<void> execute() async {}
}

class MusicItem extends SetItem {
  MediaItem mediaItem;

  MusicItem({required this.mediaItem});

  @override
  Future<void> execute() async {
    final src = ProgressiveAudioSource(Uri.parse(mediaItem.id));
    await mscAudPl.executeMusic(src, mediaItem);
  }
}

class ActionItem extends SetItem {
  final void Function() action;

  ActionItem(this.action);

  @override
  Future<void> execute() async {
    action();
  }
}

class SetList {
  String tag;
  String title;
  String subtitle;

  SetList({this.tag = '/Todas', this.title = 'Todas', this.subtitle = '=---='});

  SetList copyWith({String? tag, String? title, String? subtitle}) {
    return SetList(
      tag: tag ?? this.tag,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
    );
  }

  factory SetList.fromMap(Map<String, dynamic> map) {
    return SetList(
      tag: map['tag'],
      title: map['title'],
      subtitle: map['subtitle'],
    );
  }
}
