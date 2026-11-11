import 'package:dio/dio.dart';

/// Struktur objek error yang telah diterjemahkan secara ramah dan konsisten.
class AppError {
  final String message;
  final int? statusCode;
  final Map<String, String> fieldErrors;

  const AppError({
    required this.message,
    this.statusCode,
    this.fieldErrors = const {},
  });

  @override
  String toString() => message;
}

/// Helper terpusat untuk menerjemahkan response error dari backend / jaringan.
class ErrorHandler {
  static AppError handle(dynamic error) {
    if (error is DioException) {
      final response = error.response;
      final statusCode = response?.statusCode;

      // 1. Kegagalan Jaringan / Timeout
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.connectionError) {
        return const AppError(
          message: 'Gagal terhubung ke server. Pastikan server Laravel aktif dan perangkat berada dalam jaringan yang sama.',
          statusCode: null,
        );
      }

      // 2. Tanggapan HTTP dari Backend
      if (response != null) {
        final data = response.data;

        // HTTP 422 Unprocessable Content (Validasi Formulir)
        if (statusCode == 422) {
          final Map<String, String> fieldErrors = {};
          String mainMessage = 'Data formulir tidak valid. Silakan periksa kembali.';

          if (data is Map) {
            if (data.containsKey('message') && data['message'] is String) {
              mainMessage = data['message'] as String;
            }
            if (data.containsKey('errors') && data['errors'] is Map) {
              final rawErrors = data['errors'] as Map;
              rawErrors.forEach((key, val) {
                if (val is List && val.isNotEmpty) {
                  fieldErrors[key.toString()] = val.first.toString();
                } else if (val is String) {
                  fieldErrors[key.toString()] = val;
                }
              });
            }
          }

          return AppError(
            message: mainMessage,
            statusCode: 422,
            fieldErrors: fieldErrors,
          );
        }

        // HTTP 403 Forbidden (Otorisasi ABAC)
        if (statusCode == 403) {
          return AppError(
            message: _extractMessage(data) ??
                'Akses ditolak (403): Anda tidak berhak mengakses atau memodifikasi catatan ini sesuai kebijakan ABAC.',
            statusCode: 403,
          );
        }

        // HTTP 423 Locked (Catatan Terkunci PIN)
        if (statusCode == 423) {
          return AppError(
            message: _extractMessage(data) ??
                'Catatan terkunci dengan PIN. Silakan verifikasi PIN terlebih dahulu untuk membuka.',
            statusCode: 423,
          );
        }

        // HTTP 404 Not Found
        if (statusCode == 404) {
          return AppError(
            message: _extractMessage(data) ??
                'Catatan tidak ditemukan atau sudah dihapus dari server.',
            statusCode: 404,
          );
        }

        // HTTP 401 Unauthorized
        if (statusCode == 401) {
          return AppError(
            message: _extractMessage(data) ??
                'Sesi autentikasi telah berakhir. Silakan login kembali.',
            statusCode: 401,
          );
        }

        // HTTP 409 Conflict
        if (statusCode == 409) {
          return AppError(
            message: _extractMessage(data) ??
                'Konflik data: Catatan ini sudah memiliki PIN aktif.',
            statusCode: 409,
          );
        }

        // HTTP 429 Too Many Requests
        if (statusCode == 429) {
          return AppError(
            message: _extractMessage(data) ??
                'Terlalu banyak percobaan. Harap tunggu beberapa menit sebelum mencoba lagi.',
            statusCode: 429,
          );
        }

        // HTTP 500 Server Error
        if (statusCode != null && statusCode >= 500) {
          return const AppError(
            message: 'Terjadi kesalahan pada server backend. Silakan hubungi admin atau coba lagi nanti.',
            statusCode: 500,
          );
        }

        // Fallback untuk respons lainnya dengan pesan backend
        final customMsg = _extractMessage(data);
        if (customMsg != null) {
          return AppError(
            message: customMsg,
            statusCode: statusCode,
          );
        }
      }

      return AppError(
        message: 'Terjadi kesalahan komunikasi (${error.message}).',
        statusCode: statusCode,
      );
    }

    if (error is AppError) {
      return error;
    }

    return AppError(
      message: 'Terjadi kesalahan: ${error.toString()}',
      statusCode: null,
    );
  }

  static String? _extractMessage(dynamic data) {
    if (data is Map && data.containsKey('message') && data['message'] is String) {
      return data['message'] as String;
    }
    return null;
  }
}
