import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'config.dart';
import 'storage.dart';

/// Klien HTTP Dio terpusat dengan penanganan token otomatis dan error 401.
class ApiClient {
  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;

  late final Dio dio;

  /// Callback opsional yang dipanggil saat terjadi HTTP 401 pada request terautentikasi.
  VoidCallback? onSessionExpired;

  ApiClient._internal() {
    dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: ApiConfig.connectTimeout,
        receiveTimeout: ApiConfig.receiveTimeout,
        headers: {
          'Accept': 'application/json',
        },
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // Tambahkan token Sanctum ke header jika tersedia
          final token = await StorageService.getToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (DioException error, handler) async {
          // Jika backend membalas 401 pada permintaan terautentikasi (bukan dari endpoint login/register):
          final isAuthEndpoint = error.requestOptions.path.contains('/login') ||
              error.requestOptions.path.contains('/register');

          if (error.response?.statusCode == 401 && !isAuthEndpoint) {
            // Hapus token lokal yang sudah tidak valid
            await StorageService.deleteToken();

            // Panggil callback agar aplikasi mengarahkan pengguna kembali ke halaman login
            onSessionExpired?.call();
          }

          return handler.next(error);
        },
      ),
    );
  }
}
