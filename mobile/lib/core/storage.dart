import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Pengelola penyimpanan aman di sisi klien menggunakan flutter_secure_storage.
/// Sesuai SPEC: Password TIDAK PERNAH disimpan di perangkat; hanya token Sanctum yang disimpan aman.
class StorageService {
  static const _storage = FlutterSecureStorage();

  static const String _keyToken = 'sanctum_auth_token';

  /// Menyimpan token autentikasi Sanctum.
  static Future<void> saveToken(String token) async {
    await _storage.write(key: _keyToken, value: token);
  }

  /// Mengambil token autentikasi Sanctum.
  static Future<String?> getToken() async {
    return await _storage.read(key: _keyToken);
  }

  /// Menghapus token autentikasi (saat logout atau token kadaluwarsa).
  static Future<void> deleteToken() async {
    await _storage.delete(key: _keyToken);
  }

  /// Memeriksa apakah token tersimpan di perangkat.
  static Future<bool> hasToken() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }
}
