import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/api_client.dart';
import '../../../core/error_handler.dart';
import '../../../core/file_helper.dart';
import '../../notes/models/attachment_model.dart';
import '../../notes/models/note_model.dart';

/// Provider pengelola state Menu Monitoring Khusus Admin/Manager.
/// HANYA menyediakan operasi baca (GET). Tidak ada route atau metode mutasi (POST, PUT, DELETE).
class MonitoringProvider with ChangeNotifier {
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

  /// Membersihkan seluruh state monitoring ke kondisi awal.
  /// Wajib dipanggil saat logout atau pergantian sesi.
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

  /// Mengambil daftar catatan seluruh karyawan dari GET /api/monitoring/notes.
  Future<void> fetchMonitoringNotes({bool refresh = false, String? query}) async {
    if (refresh) {
      _currentPage = 1;
      _isLoading = true;
      _errorMessage = null;
      _notes = []; // Bersihkan data lama saat refresh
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

      final response = await _apiClient.dio.get('/monitoring/notes', queryParameters: queryParams);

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

  /// Pencarian dengan debounce 500 ms (mencari kata kunci pada judul/isi atau identitas pembuat).
  void search(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      fetchMonitoringNotes(refresh: true, query: query);
    });
  }

  /// Paginasi scroll berikutnya.
  Future<void> loadMore() async {
    if (_isLoading || _isLoadingMore || !hasMore) return;

    _isLoadingMore = true;
    _currentPage++;
    notifyListeners();

    await fetchMonitoringNotes(refresh: false);
  }

  /// Mengambil detail catatan karyawan dari GET /api/monitoring/notes/{id}.
  Future<NoteModel> fetchNoteDetail(int id) async {
    try {
      final response = await _apiClient.dio.get('/monitoring/notes/$id');
      if (response.statusCode == 200 && response.data['note'] != null) {
        return NoteModel.fromJson(response.data['note'] as Map<String, dynamic>);
      }
      throw const AppError(message: 'Format data catatan tidak valid.');
    } catch (e) {
      throw ErrorHandler.handle(e);
    }
  }

  /// Mengambil daftar lampiran catatan karyawan dari GET /api/monitoring/notes/{noteId}/attachments.
  Future<List<AttachmentModel>> fetchAttachments(int noteId) async {
    try {
      final response = await _apiClient.dio.get('/monitoring/notes/$noteId/attachments');
      if (response.statusCode == 200 && response.data['attachments'] != null) {
        final list = response.data['attachments'] as List<dynamic>;
        return list.map((a) => AttachmentModel.fromJson(a as Map<String, dynamic>)).toList();
      }
      return [];
    } catch (e) {
      throw ErrorHandler.handle(e);
    }
  }

  /// Mengunduh dan membuka berkas lampiran lewat endpoint scoped:
  /// GET /api/monitoring/notes/{noteId}/attachments/{attachmentId}/download.
  /// Memanfaatkan helper FileHelper yang sama dengan Bearer token via interceptor.
  Future<void> downloadAndOpenAttachment(int noteId, AttachmentModel attachment) async {
    await FileHelper.downloadAndOpen(
      downloadUrl: '/monitoring/notes/$noteId/attachments/${attachment.id}/download',
      fileName: attachment.namaFile,
    );
  }
}
