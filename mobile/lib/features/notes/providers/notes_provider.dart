import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/api_client.dart';
import '../../../core/error_handler.dart';
import '../models/note_model.dart';

/// Provider pengelola state Catatan Operasional (CRUD, Paginasi, Pencarian Debounce).
class NotesProvider with ChangeNotifier {
  final ApiClient _apiClient = ApiClient();

  List<NoteModel> _notes = [];
  bool _isLoading = false;
  bool _isLoadingMore = false;
  String? _errorMessage;
  int _currentPage = 1;
  int _lastPage = 1;
  String _searchQuery = '';
  Timer? _debounceTimer;

  List<NoteModel> get notes => _notes;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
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

  /// Mengambil daftar catatan dari GET /api/notes dengan dukungan paginasi dan pencarian.
  Future<void> fetchNotes({bool refresh = false, String? query}) async {
    if (refresh) {
      _currentPage = 1;
      _isLoading = true;
      _errorMessage = null;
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
        // Segarkan daftar catatan agar catatan baru langsung tampil di urutan teratas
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
}
