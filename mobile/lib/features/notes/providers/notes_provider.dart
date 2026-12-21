import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../core/api_client.dart';
import '../../../core/error_handler.dart';
import '../../../core/file_helper.dart';
import '../models/attachment_model.dart';
import '../models/note_model.dart';

/// Provider pengelola state Catatan Operasional (CRUD, Paginasi, PIN, dan Lampiran).
class NotesProvider with ChangeNotifier {
  final ApiClient _apiClient = ApiClient();

  List<NoteModel> _notes = [];
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasFetched = false;
  String? _errorMessage;
  int _currentPage = 1;
  int _lastPage = 1;
  String _searchQuery = '';
  Timer? _debounceTimer;

  List<NoteModel> get notes => _notes;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasFetched => _hasFetched;
  String? get errorMessage => _errorMessage;
  int get currentPage => _currentPage;
  int get lastPage => _lastPage;
  bool get hasMore => _currentPage < _lastPage;
  String get searchQuery => _searchQuery;

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// Membersihkan seluruh state catatan operasional ke kondisi awal.
  /// Wajib dipanggil saat logout atau pergantian sesi pengguna untuk menjamin
  /// tidak ada kebocoran data (data leak) catatan milik akun sebelumnya.
  void reset() {
    _notes = [];
    _isLoading = false;
    _isLoadingMore = false;
    _hasFetched = false;
    _errorMessage = null;
    _currentPage = 1;
    _lastPage = 1;
    _searchQuery = '';
    _debounceTimer?.cancel();
    notifyListeners();
  }

  /// Mengambil daftar catatan dari GET /api/notes dengan dukungan paginasi dan pencarian.
  Future<void> fetchNotes({bool refresh = false, String? query}) async {
    if (refresh) {
      _currentPage = 1;
      _isLoading = true;
      _errorMessage = null;
      _notes = []; // Bersihkan data seketika saat refresh agar tidak ada display flicker catatan usang
      notifyListeners();
    } else if (_notes.isEmpty) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }

    if (query != null) {
      _searchQuery = query;
    }

    try {
      final Map<String, dynamic> queryParams = {
        'page': _currentPage,
      };
      if (_searchQuery.trim().isNotEmpty) {
        queryParams['q'] = _searchQuery.trim();
      }

      final response = await _apiClient.dio.get('/notes', queryParameters: queryParams);

      if (response.statusCode == 200 && response.data is Map) {
        final paginated = PaginatedNotes.fromJson(response.data as Map<String, dynamic>);
        _currentPage = paginated.currentPage;
        _lastPage = paginated.lastPage;

        if (refresh || _currentPage == 1) {
          _notes = paginated.notes;
        } else {
          _notes.addAll(paginated.notes);
        }
        _errorMessage = null;
      }
    } catch (e) {
      final appError = ErrorHandler.handle(e);
      _errorMessage = appError.message;
    } finally {
      _isLoading = false;
      _isLoadingMore = false;
      _hasFetched = true;
      notifyListeners();
    }
  }

  /// Pencarian kata kunci dengan debounce 500 ms sesuai spesifikasi.
  void search(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      fetchNotes(refresh: true, query: query);
    });
  }

  /// Memuat halaman berikutnya saat scroll mencapai bawah (infinite scroll).
  Future<void> loadMore() async {
    if (_isLoading || _isLoadingMore || !hasMore) return;

    _isLoadingMore = true;
    _currentPage++;
    notifyListeners();

    await fetchNotes(refresh: false);
  }

  /// Membuat catatan baru lewat POST /api/notes.
  /// CATATAN KEAMANAN: Mengirim HANYA 'judul' dan 'isi'.
  /// user_id, is_pin_locked, pin_hash tidak boleh dikirim dari aplikasi.
  Future<NoteModel?> createNote({
    required String judul,
    required String isi,
  }) async {
    try {
      final response = await _apiClient.dio.post('/notes', data: {
        'judul': judul,
        'isi': isi,
      });

      if (response.statusCode == 201 && response.data['note'] != null) {
        final newNote = NoteModel.fromJson(response.data['note'] as Map<String, dynamic>);
        await fetchNotes(refresh: true);
        return newNote;
      }
      return null;
    } catch (e) {
      throw ErrorHandler.handle(e);
    }
  }

  /// Mengambil detail catatan lewat GET /api/notes/{id}.
  Future<NoteModel> getNoteDetail(int id) async {
    try {
      final response = await _apiClient.dio.get('/notes/$id');
      if (response.statusCode == 200 && response.data['note'] != null) {
        return NoteModel.fromJson(response.data['note'] as Map<String, dynamic>);
      }
      throw const AppError(message: 'Format data catatan tidak valid.');
    } catch (e) {
      throw ErrorHandler.handle(e);
    }
  }

  /// Memperbarui catatan lewat PUT /api/notes/{id}.
  /// Hanya mengirim 'judul' dan 'isi'.
  Future<NoteModel> updateNote(
    int id, {
    required String judul,
    required String isi,
  }) async {
    try {
      final response = await _apiClient.dio.put('/notes/$id', data: {
        'judul': judul,
        'isi': isi,
      });

      if (response.statusCode == 200 && response.data['note'] != null) {
        final updatedNote = NoteModel.fromJson(response.data['note'] as Map<String, dynamic>);
        final index = _notes.indexWhere((n) => n.id == id);
        if (index != -1) {
          _notes[index] = updatedNote;
          notifyListeners();
        }
        return updatedNote;
      }
      throw const AppError(message: 'Gagal memperbarui catatan.');
    } catch (e) {
      throw ErrorHandler.handle(e);
    }
  }

  /// Menghapus catatan lewat DELETE /api/notes/{id}.
  Future<bool> deleteNote(int id) async {
    try {
      final response = await _apiClient.dio.delete('/notes/$id');
      if (response.statusCode == 200) {
        _notes.removeWhere((n) => n.id == id);
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      throw ErrorHandler.handle(e);
    }
  }

  // =========================================================================
  // FITUR PIN CATATAN (Fase 4 & 6c)
  // =========================================================================

  /// Aktivasi PIN pada catatan lewat POST /api/notes/{noteId}/pin.
  /// Payload: {"pin": "1234"}
  Future<void> setPin(int noteId, String pin) async {
    try {
      final response = await _apiClient.dio.post('/notes/$noteId/pin', data: {
        'pin': pin,
      });

      if (response.statusCode == 200) {
        final index = _notes.indexWhere((n) => n.id == noteId);
        if (index != -1) {
          _notes[index] = _notes[index].copyWith(isPinLocked: true);
          notifyListeners();
        }
      }
    } catch (e) {
      throw ErrorHandler.handle(e);
    }
  }

  /// Verifikasi PIN catatan lewat POST /api/notes/{noteId}/verify-pin.
  /// Izin akses sementara berlaku selama 5 menit di backend.
  Future<bool> verifyPin(int noteId, String pin) async {
    try {
      final response = await _apiClient.dio.post('/notes/$noteId/verify-pin', data: {
        'pin': pin,
      });
      return response.statusCode == 200;
    } catch (e) {
      throw ErrorHandler.handle(e);
    }
  }

  /// Menonaktifkan PIN pada catatan lewat DELETE /api/notes/{noteId}/pin.
  /// Memerlukan verifikasi PIN saat ini demi keamanan.
  Future<void> disablePin(int noteId, String pin) async {
    try {
      final response = await _apiClient.dio.delete(
        '/notes/$noteId/pin',
        data: {'pin': pin},
      );

      if (response.statusCode == 200) {
        final index = _notes.indexWhere((n) => n.id == noteId);
        if (index != -1) {
          _notes[index] = _notes[index].copyWith(isPinLocked: false);
          notifyListeners();
        }
      }
    } catch (e) {
      throw ErrorHandler.handle(e);
    }
  }

  // =========================================================================
  // FITUR LAMPIRAN CATATAN (Fase 3 & 6c)
  // =========================================================================

  /// Mengambil daftar lampiran catatan dari GET /api/notes/{noteId}/attachments.
  Future<List<AttachmentModel>> fetchAttachments(int noteId) async {
    try {
      final response = await _apiClient.dio.get('/notes/$noteId/attachments');
      if (response.statusCode == 200 && response.data['attachments'] != null) {
        final list = response.data['attachments'] as List<dynamic>;
        return list.map((a) => AttachmentModel.fromJson(a as Map<String, dynamic>)).toList();
      }
      return [];
    } catch (e) {
      throw ErrorHandler.handle(e);
    }
  }

  /// Mengunggah berkas lampiran lewat POST /api/notes/{noteId}/attachments.
  Future<AttachmentModel> uploadAttachment(int noteId, String filePath) async {
    try {
      final fileName = filePath.split(RegExp(r'[/\\]')).last;
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(filePath, filename: fileName),
      });

      final response = await _apiClient.dio.post(
        '/notes/$noteId/attachments',
        data: formData,
      );

      if (response.statusCode == 201 && response.data['attachment'] != null) {
        return AttachmentModel.fromJson(response.data['attachment'] as Map<String, dynamic>);
      }
      throw const AppError(message: 'Gagal mengunggah berkas lampiran.');
    } catch (e) {
      throw ErrorHandler.handle(e);
    }
  }

  /// Mengunduh lampiran dari private storage dengan token Bearer dan membukanya via open_filex.
  /// CATATAN KEAMANAN: Token TIDAK PERNAH ditempel di URL.
  Future<void> downloadAndOpenAttachment(AttachmentModel attachment) async {
    await FileHelper.downloadAndOpen(
      downloadUrl: '/attachments/${attachment.id}/download',
      fileName: attachment.namaFile,
    );
  }

  /// Menghapus lampiran secara permanen lewat DELETE /api/attachments/{attachmentId}.
  Future<bool> deleteAttachment(int attachmentId) async {
    try {
      final response = await _apiClient.dio.delete('/attachments/$attachmentId');
      return response.statusCode == 200;
    } catch (e) {
      throw ErrorHandler.handle(e);
    }
  }
}
