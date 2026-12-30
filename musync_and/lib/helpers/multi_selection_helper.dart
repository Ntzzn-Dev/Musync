import 'package:flutter/material.dart';
import 'package:musync_and/themes.dart';

class MultiSelectionHelper extends ChangeNotifier {
  MultiSelectionHelper();

  void Function(List<String>)? _onSelectionChanged;
  final Set<String> _selectedIds = {};

  List<String> get selectedIds => List.unmodifiable(_selectedIds);
  bool get isSelecting => _selectedIds.isNotEmpty;

  bool isSelected(String musicId) => _selectedIds.contains(musicId);

  void setOnSelectionChanged(void Function(List<String>) callback) {
    _onSelectionChanged = callback;
  }

  PopupMenuButton<String> buildMoreOptions(
    BuildContext context, {
    required Future<bool> Function(List<String>) onAddToPlaylist,
    required Future<void> Function(List<String>, bool) onUpDesup,
    required Future<bool> Function(List<String>) onDelete,
  }) {
    final ids = selectedIds;
    final textColor = Theme.of(context).extension<CustomColors>()?.textForce;

    return PopupMenuButton<String>(
      icon: const Icon(Icons.queue_music_rounded),
      onSelected: (action) async {
        var completed = false;
        switch (action) {
          case 'addtoplaylist':
            completed = await onAddToPlaylist(ids);
            break;
          case 'upall':
            await onUpDesup(ids, true);
            completed = true;
            break;
          case 'desupall':
            await onUpDesup(ids, false);
            completed = true;
            break;
          case 'delete':
            completed = await onDelete(ids);
            break;
        }
        if (completed) clear();
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'addtoplaylist',
          child: Text('Adicionar à Playlist', style: TextStyle(color: textColor)),
        ),
        PopupMenuItem(
          value: 'upall',
          child: Text('Upar todas as músicas', style: TextStyle(color: textColor)),
        ),
        PopupMenuItem(
          value: 'desupall',
          child: Text('Desupar todas as músicas', style: TextStyle(color: textColor)),
        ),
        PopupMenuItem(
          value: 'delete',
          child: Text('Apagar', style: TextStyle(color: textColor)),
        ),
      ],
    );
  }

  void toggle(String musicId) {
    if (!_selectedIds.add(musicId)) {
      _selectedIds.remove(musicId);
    }
    _notifySelectionChanged();
  }

  void retain(Iterable<String> musicIds) {
    final visibleIds = musicIds.toSet();
    final previousLength = _selectedIds.length;

    _selectedIds.removeWhere((id) => !visibleIds.contains(id));
    if (_selectedIds.length != previousLength) {
      _notifySelectionChanged();
    }
  }

  void clear() {
    if (_selectedIds.isEmpty) return;
    _selectedIds.clear();
    _notifySelectionChanged();
  }

  void _notifySelectionChanged() {
    notifyListeners();
    _onSelectionChanged?.call(selectedIds);
  }
}
