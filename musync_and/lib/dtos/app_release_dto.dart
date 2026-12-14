class AppReleaseDto {
  const AppReleaseDto({
    required this.version,
    required this.notes,
    required this.downloadUrl,
  });

  final String version;
  final String notes;
  final String downloadUrl;
}
