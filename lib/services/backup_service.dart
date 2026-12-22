import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:kottab/data/app_repository.dart';
import 'package:kottab/utils/app_logger.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Writes a backup JSON to a temporary file and hands it to the system
/// share sheet; reads a backup back through the system file picker.
class BackupService {
  const BackupService();

  String fileNameFor(DateTime now) {
    String two(int n) => n.toString().padLeft(2, '0');
    return 'kottab-backup-${now.year}${two(now.month)}${two(now.day)}.json';
  }

  /// Returns true when the share sheet was presented.
  Future<bool> exportToShareSheet(Map<String, dynamic> document, DateTime now) =>
      shareDocument(document, fileName: fileNameFor(now), subject: 'نسخة احتياطية من كتّاب');

  /// Shares [document] as a JSON file. Returns true when the sheet opened.
  Future<bool> shareDocument(Map<String, dynamic> document, {required String fileName, required String subject}) async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$fileName');
      await file.writeAsString(const JsonEncoder.withIndent('  ').convert(document));
      final result = await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/json')],
          subject: subject,
        ),
      );
      return result.status != ShareResultStatus.unavailable;
    } catch (e, st) {
      AppLogger.e('Export failed', error: e, stackTrace: st);
      return false;
    }
  }

  /// Lets the user pick a backup file. Returns `null` when cancelled;
  /// throws [ImportFormatException] when the file is not a valid backup.
  Future<Map<String, dynamic>?> pickBackupDocument() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.any,
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return null;
    final f = picked.files.single;
    final bytes = f.bytes ?? (f.path != null ? await File(f.path!).readAsBytes() : null);
    if (bytes == null) throw const ImportFormatException('تعذّر قراءة الملف');
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic>) {
        throw const ImportFormatException('الملف ليس نسخة احتياطية من كتّاب');
      }
      return decoded;
    } on ImportFormatException {
      rethrow;
    } catch (_) {
      throw const ImportFormatException('الملف ليس ملف JSON صالحًا');
    }
  }
}
