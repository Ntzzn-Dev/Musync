class FolderDto {
  FolderDto({
    required this.name,
    required Iterable<String> absolutePaths
  }) : absolutePaths = List.unmodifiable(absolutePaths);

  final String name;
  final List<String> absolutePaths;

  String getAbsolutePath() {
    return absolutePaths.join('\n');
  }
}
