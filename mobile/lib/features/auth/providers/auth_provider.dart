import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../core/api_client.dart';
import '../../../core/storage.dart';
import '../models/user_model.dart';

/// Provider pengelola state autentikasi (Login, Register, Logout, Profil).
class AuthProvider with ChangeNotifier {
  final ApiClient _apiClient = ApiClient();

  UserModel? _currentUser;
  bool _isLoading = false;
  bool _isInitialized = false;
  String? _errorMessage;
  Map<String, String> _fieldErrors = {};

  UserModel? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  String? get errorMessage => _errorMessage;
  Map<String, String> get fieldErrors => _fieldErrors;

  AuthProvider() {
    // Daftarkan listener saat sesi token kadaluwarsa (401 dari interceptor)
    _apiClient.onSessionExpired = () {
      _currentUser = null;
      _errorMessage = 'Sesi Anda telah berakhir. Silakan login kembali.';
      notifyListeners();
    };
  }

  void clearErrors() {
    _errorMessage = null;
    _fieldErrors = {};
    notifyListeners();
  }

  /// Memeriksa status autentikasi saat aplikasi pertama kali dibuka.
  Future<void> checkAuth() async {
    final hasToken = await StorageService.hasToken();
    if (!hasToken) {
      _isInitialized = true;
      notifyListeners();
      return;
    }

    try {
      final response = await _apiClient.dio.get('/profile');
      if (response.statusCode == 200 && response.data['user'] != null) {
        _currentUser = UserModel.fromJson(response.data['user'] as Map<String, dynamic>);
      }
    } catch (_) {
      // Jika token sudah tidak valid di server, hapus penyimpanan lokal
      await StorageService.deleteToken();
      _currentUser = null;
    } finally {
      _isInitialized = true;
      notifyListeners();
    }
  }

  /// Login dengan identifier (email atau username) dan password.
  Future<bool> login({required String identifier, required String password}) async {
    _isLoading = true;
    clearErrors();
    notifyListeners();

    try {
      final response = await _apiClient.dio.post('/login', data: {
        'identifier': identifier,
        'password': password,
      });

      if (response.statusCode == 200 && response.data['token'] != null) {
        final token = response.data['token'] as String;
        await StorageService.saveToken(token);

        _currentUser = UserModel.fromJson(response.data['user'] as Map<String, dynamic>);
        _isLoading = false;
        notifyListeners();
        return true;
      }

      _errorMessage = 'Respon tidak valid dari server.';
      _isLoading = false;
      notifyListeners();
      return false;
    } on DioException catch (e) {
      _isLoading = false;
      if (e.response != null) {
        final data = e.response?.data;
        if (data is Map && data.containsKey('message')) {
          _errorMessage = data['message'] as String;
        } else {
          _errorMessage = 'Kredensial login tidak valid.';
        }
      } else {
        _errorMessage = 'Tidak dapat terhubung ke server backend (${e.message}). Pastikan server Laravel aktif.';
      }
      notifyListeners();
      return false;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Terjadi kesalahan tidak terduga: $e';
      notifyListeners();
      return false;
    }
  }

  /// Registrasi akun baru karyawan.
  /// CATATAN KEAMANAN: Role TIDAK PERNAH dikirim dari aplikasi mobile;
  /// server selalu memaksakan role 'karyawan' sesuai SPEC Aturan Wajib 2.
  Future<bool> register({
    required String username,
    required String namaLengkap,
    required String jenisKelamin,
    required String kotaAsal,
    required String nomorHp,
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    clearErrors();
    notifyListeners();

    try {
      final response = await _apiClient.dio.post('/register', data: {
        'username': username,
        'nama_lengkap': namaLengkap,
        'jenis_kelamin': jenisKelamin,
        'kota_asal': kotaAsal,
        'nomor_hp': nomorHp,
        'email': email,
        'password': password,
      });

      _isLoading = false;
      if (response.statusCode == 201) {
        notifyListeners();
        return true;
      }
      return false;
    } on DioException catch (e) {
      _isLoading = false;
      if (e.response?.statusCode == 422 && e.response?.data is Map) {
        final data = e.response!.data as Map;
        _errorMessage = data['message'] as String? ?? 'Validasi formulir gagal.';
        if (data.containsKey('errors') && data['errors'] is Map) {
          final errors = data['errors'] as Map;
          final Map<String, String> mapped = {};
          errors.forEach((key, value) {
            if (value is List && value.isNotEmpty) {
              mapped[key.toString()] = value.first.toString();
            }
          });
          _fieldErrors = mapped;
        }
      } else if (e.response != null && e.response?.data is Map) {
        _errorMessage = e.response!.data['message'] as String? ?? 'Registrasi gagal.';
      } else {
        _errorMessage = 'Gagal terhubung ke server. Periksa koneksi internet Anda.';
      }
      notifyListeners();
      return false;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Terjadi kesalahan: $e';
      notifyListeners();
      return false;
    }
  }

  /// Logout pengguna.
  /// Menghubungi POST /api/logout lalu menghapus token lokal.
  /// Menjamin token lokal tetap terhapus walaupun request gagal.
  Future<void> logout() async {
    _isLoading = true;
    notifyListeners();

    try {
      await _apiClient.dio.post('/logout');
    } catch (_) {
      // Tetap lanjutkan pembersihan token lokal walaupun request jaringan gagal
    } finally {
      await StorageService.deleteToken();
      _currentUser = null;
      _isLoading = false;
      clearErrors();
      notifyListeners();
    }
  }
}
