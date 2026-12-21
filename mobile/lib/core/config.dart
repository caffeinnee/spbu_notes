/// Konfigurasi terpusat untuk aplikasi SPBU Notes.
class ApiConfig {
  /// Base URL backend API.
  /// - Production online backend: 'https://api.spbunotes.my.id/api'
  static const String baseUrl = 'https://api.spbunotes.my.id/api';

  /// Timeout request dalam milidetik.
  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 10);
}
