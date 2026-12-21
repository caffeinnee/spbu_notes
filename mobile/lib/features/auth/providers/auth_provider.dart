import 'package:flutter/foundation.dart';
import '../../../core/api_client.dart';
import '../../../core/error_handler.dart';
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

  /// Callback opsional yang dipanggil saat sesi pengguna berakhir (logout atau token 401 kadaluwarsa)
  /// untuk membersihkan seluruh state data provider lain.
  VoidCallback? onSessionEnded;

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
      onSessionEnded?.call();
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

  /// Mengambil data profil pengguna terbaru dari GET /api/profile.
  Future<void> fetchProfile() async {
    try {
      final response = await _apiClient.dio.get('/profile');
      if (response.statusCode == 200 && response.data['user'] != null) {
        _currentUser = UserModel.fromJson(response.data['user'] as Map<String, dynamic>);
        notifyListeners();
      }
    } catch (e) {
      final appError = ErrorHandler.handle(e);
      _errorMessage = appError.message;
      notifyListeners();
    }
  }

  /// Login dengan email dan password.
  Future<bool> login({required String email, required String password}) async {
    _isLoading = true;
    clearErrors();
    notifyListeners();

    try {
      final response = await _apiClient.dio.post('/login', data: {
        'email': email,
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
    } catch (e) {
      _isLoading = false;
      final appError = ErrorHandler.handle(e);
      _errorMessage = appError.message;
      notifyListeners();
      return false;
    }
  }

  /// Registrasi akun baru karyawan.
  /// CATATAN KEAMANAN & RANCANGAN UI (Gambar 3.8):
  /// - Pendaftaran murni menggunakan email & identitas pribadi sesuai Gambar 3.8.
  /// - Role TIDAK PERNAH dikirim dari aplikasi mobile; server selalu memaksakan role 'karyawan' (SPEC Aturan Wajib 2).
  Future<bool> register({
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
      final data = <String, dynamic>{
        'nama_lengkap': namaLengkap,
        'jenis_kelamin': jenisKelamin,
        'kota_asal': kotaAsal,
        'nomor_hp': nomorHp,
        'email': email,
        'password': password,
      };

      final response = await _apiClient.dio.post('/register', data: data);

      _isLoading = false;
      if (response.statusCode == 201) {
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      _isLoading = false;
      final appError = ErrorHandler.handle(e);
      _errorMessage = appError.message;
      _fieldErrors = appError.fieldErrors;
      notifyListeners();
      return false;
    }
  }

  /// Memperbarui data profil pengguna lewat PUT /api/profile.
  /// CATATAN KEAMANAN:
  /// - Role TIDAK BISA diubah dan TIDAK dikirim dari aplikasi mobile.
  /// - Password opsional: hanya dikirim bila diisi oleh pengguna.
  Future<bool> updateProfile({
    required String namaLengkap,
    required String jenisKelamin,
    required String kotaAsal,
    required String nomorHp,
    required String email,
    String? password,
  }) async {
    _isLoading = true;
    clearErrors();
    notifyListeners();

    try {
      final Map<String, dynamic> data = {
        'nama_lengkap': namaLengkap,
        'jenis_kelamin': jenisKelamin,
        'kota_asal': kotaAsal,
        'nomor_hp': nomorHp,
        'email': email,
      };

      if (password != null && password.trim().isNotEmpty) {
        data['password'] = password;
      }

      final response = await _apiClient.dio.put('/profile', data: data);

      if (response.statusCode == 200 && response.data['user'] != null) {
        _currentUser = UserModel.fromJson(response.data['user'] as Map<String, dynamic>);
        _isLoading = false;
        notifyListeners();
        return true;
      }

      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      _isLoading = false;
      final appError = ErrorHandler.handle(e);
      _errorMessage = appError.message;
      _fieldErrors = appError.fieldErrors;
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
      onSessionEnded?.call();
      notifyListeners();
    }
  }
}
