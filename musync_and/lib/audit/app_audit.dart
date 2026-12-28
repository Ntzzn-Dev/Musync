import 'auditor.dart';
import 'image_flow/image_investigator.dart';
import 'package:musync_and/audit/image_flow/image_loading_flow.dart';
import 'local_auditor.dart';

/// Register future audit flows here.
final Auditor appAuditor = LocalAuditor({AuditFlowIds.images: ImageLoadingFlow()}, beforeExport: ImageInvestigator.drain);
