import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'api_client.dart';
import 'error_handler.dart';

/// Helper bersama untuk mengunduh berkas dari backend dan membukanya via open_filex.
/// Menjamin token Bearer Sanctum tetap terproteksi via interceptor Dio dan tidak di URL.
class FileHelper {
  static Future<void> downloadAndOpen({
    required String downloadUrl,
    required String fileName,
  }) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final sanitizedFileName = fileName.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
      final savePath = '${tempDir.path}/$sanitizedFileName';

      // Unduh menggunakan ApiClient().dio (interceptor otomatis menyertakan Bearer token)
      await ApiClient().dio.download(
        downloadUrl,
        savePath,
      );

      // Buka berkas dengan aplikasi penampil sistem (open_filex)
      final result = await OpenFilex.open(savePath);
      if (result.type != ResultType.done) {
        throw AppError(message: 'Tidak dapat membuka berkas: ${result.message}');
      }
    } catch (e) {
      throw ErrorHandler.handle(e);
    }
  }

  /// Membuka berkas lokal yang belum diunggah ke backend.
  static Future<void> openLocal(String filePath) async {
    try {
      final result = await OpenFilex.open(filePath);
      if (result.type != ResultType.done) {
        throw AppError(message: 'Tidak dapat membuka berkas: ${result.message}');
      }
    } catch (e) {
      throw ErrorHandler.handle(e);
    }
  }
}
