import 'package:kottab/services/backup_service.dart';

/// Stands in for the share sheet and the file picker.
class FakeBackup extends BackupService {
  const FakeBackup(this.picked, {this.available = true});

  final Map<String, dynamic>? picked;
  final bool available;

  static final List<Map<String, dynamic>> exported = [];
  static final List<String> exportedNames = [];

  @override
  Future<bool> exportToShareSheet(Map<String, dynamic> document, DateTime now) async {
    exported.add(document);
    exportedNames.add(fileNameFor(now));
    return available;
  }

  /// Documents handed over with [shareDocument].
  static final List<Map<String, dynamic>> shared = [];

  @override
  Future<bool> shareDocument(Map<String, dynamic> document, {required String fileName, required String subject}) async {
    shared.add(document);
    return available;
  }

  @override
  Future<Map<String, dynamic>?> pickBackupDocument() async => picked;
}
