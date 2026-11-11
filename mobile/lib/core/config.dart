/// Konfigurasi terpusat untuk aplikasi SPBU Notes.
class ApiConfig {
  /// Base URL backend API.
  /// - Default emulator Android: 'http://10.0.2.2:8000/api'
  /// - Untuk pengujian di HP fisik: ganti dengan alamat IP Wi-Fi laptop (saat ini: 192.168.1.11).
  static const String baseUrl = 'http://192.168.1.11:8000/api';

  /// Timeout request dalam milidetik.
  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 10);
}
