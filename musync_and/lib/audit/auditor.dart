/// A complete value is passed through unchanged to its flow's auditor.
class AuditEvent {
  final String flow;
  final String action;
  final Object? data;
  final Object? error;
  final StackTrace? stackTrace;
  final DateTime time;

  AuditEvent(this.flow, this.action, this.data, [this.error, this.stackTrace])
    : time = DateTime.now().toUtc();
}

abstract final class AuditFlowIds {
  static const images = 'images';
}

abstract interface class Auditor {
  bool isFlowEnabled(String flow);
  void setFlowEnabled(String flow, bool enabled);
  void record(AuditEvent event);
  Future<String> exportText();
}

/// Implement one flow per diagnostic domain. Return only exportable metadata.
abstract interface class AuditFlow {
  Object? describe(Object? data);
  String? repeatKey(String action, Object? data);
}

abstract interface class AuditEnricher {
  Future<Object?> enrich(String action, Object? description, DateTime time);
}

abstract interface class AuditFindings {
  Map<String, Object?>? finding(Map<String, dynamic> event);
}

abstract interface class AuditExportFilter {
  bool includeInExport(Map<String, dynamic> event);
}
