import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/app_theme.dart';
import '../../../core/error_handler.dart';
import '../../notes/models/attachment_model.dart';
import '../../notes/models/note_model.dart';
import '../providers/monitoring_provider.dart';

/// Halaman Detail Monitoring Catatan Karyawan (Mode Baca Saja).
/// CATATAN KEAMANAN (Bab III SPEC.md & Skenario 16-18):
/// - Admin/Manager dapat membaca catatan dan lampiran karyawan tanpa PIN.
/// - Layar ini MURNI BACA SAJA: TIDAK ADA tombol ubah, hapus, kunci PIN, ataupun unggah lampiran.
/// - Tidak ada pemanggilan route PUT, PATCH, DELETE, atau POST.
class MonitoringDetailScreen extends StatefulWidget {
  final NoteModel note;

  const MonitoringDetailScreen({super.key, required this.note});

  @override
  State<MonitoringDetailScreen> createState() => _MonitoringDetailScreenState();
}

class _MonitoringDetailScreenState extends State<MonitoringDetailScreen> {
  late NoteModel _currentNote;
  bool _isLoadingDetail = false;
  List<AttachmentModel> _attachments = [];
  bool _isLoadingAttachments = false;
  int? _downloadingAttachmentId;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _currentNote = widget.note;
    _loadDetailAndAttachments();
  }

  Future<void> _loadDetailAndAttachments() async {
    setState(() {
      _isLoadingDetail = true;
      _isLoadingAttachments = true;
      _errorMessage = null;
    });

    final provider = context.read<MonitoringProvider>();

    try {
      final detail = await provider.fetchNoteDetail(_currentNote.id);
      if (mounted) {
        setState(() {
          _currentNote = detail;
          _isLoadingDetail = false;
        });
      }
    } catch (e) {
      if (mounted) {
        final err = ErrorHandler.handle(e);
        setState(() {
          _errorMessage = err.message;
          _isLoadingDetail = false;
        });
      }
    }

    try {
      final list = await provider.fetchAttachments(_currentNote.id);
      if (mounted) {
        setState(() {
          _attachments = list;
          _isLoadingAttachments = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingAttachments = false);
      }
    }
  }

  Future<void> _handleDownloadAndOpen(AttachmentModel attachment) async {
    setState(() => _downloadingAttachmentId = attachment.id);

    try {
      final provider = context.read<MonitoringProvider>();
      await provider.downloadAndOpenAttachment(_currentNote.id, attachment);
    } catch (e) {
      if (mounted) {
        final err = ErrorHandler.handle(e);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err.message), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _downloadingAttachmentId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final creatorName = _currentNote.creatorName ?? 'Karyawan';
    final creatorUsername = _currentNote.creatorUsername ?? '';

    return Scaffold(
      backgroundColor: AppTheme.backgroundCream,
      appBar: AppBar(
        backgroundColor: AppTheme.primaryAmber,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppTheme.textDark),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Detail Monitoring Catatan',
          style: TextStyle(
            color: AppTheme.textDark,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
      ),
      body: _isLoadingDetail
          ? const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primaryAmber),
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Pesan Error jika ada
                  if (_errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.shade100,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.redAccent),
                      ),
                      child: Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // Card Informasi Identitas Pembuat (Karyawan)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.primaryAmber, width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          radius: 22,
                          backgroundColor: Color(0xFF1565C0),
                          child: Icon(Icons.person, color: Colors.white, size: 24),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                creatorName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: AppTheme.textDark,
                                ),
                              ),
                              if (creatorUsername.isNotEmpty)
                                Text(
                                  '@$creatorUsername (Karyawan)',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFF1565C0),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              const SizedBox(height: 2),
                              Text(
                                'Dibuat: ${_currentNote.formattedDate}',
                                style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Indikator Informasi Status PIN (Khusus Admin: Dibuka Tanpa PIN)
                  if (_currentNote.isPinLocked) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.primaryAmber),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.lock, color: Color(0xFFF57F17), size: 20),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Catatan ini dikunci PIN oleh karyawan. Anda dapat membaca isi catatan sebagai Admin/Manager.',
                              style: TextStyle(fontSize: 12, color: Color(0xFF795548), fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // Judul Catatan
                  Text(
                    _currentNote.judul,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Kontainer Isi Catatan (Mode Baca Saja)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Text(
                      _currentNote.isi ?? '(Isi catatan kosong)',
                      style: const TextStyle(
                        fontSize: 16,
                        height: 1.6,
                        color: AppTheme.textDark,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Daftar Lampiran Berkas Karyawan (Hanya Unduh & Buka, Tanpa Tombol Unggah)
                  _buildAttachmentsSection(),
                ],
              ),
            ),
    );
  }

  Widget _buildAttachmentsSection() {
    if (_isLoadingAttachments) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(12.0),
          child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primaryAmber),
        ),
      );
    }

    if (_attachments.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(color: Color(0xFFE8E0BC), thickness: 1.5),
        const SizedBox(height: 8),
        const Text(
          'Lampiran Catatan Karyawan (Klik untuk Mengunduh):',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.textDark),
        ),
        const SizedBox(height: 10),

        // 1. Foto
        ..._attachments.where((a) => a.isPhoto).map((foto) {
          final isDownloading = _downloadingAttachmentId == foto.id;
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: Colors.blueGrey.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.image, color: Colors.blueAccent, size: 28),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        foto.namaFile,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                      ),
                      const SizedBox(height: 2),
                      Text(foto.formattedSize, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                    ],
                  ),
                ),
                IconButton(
                  icon: isDownloading
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.open_in_new, color: Color(0xFF1565C0)),
                  tooltip: 'Buka Foto',
                  onPressed: isDownloading ? null : () => _handleDownloadAndOpen(foto),
                ),
              ],
            ),
          );
        }),

        // 2. Dokumen
        ..._attachments.where((a) => a.isDocument).map((doc) {
          final isDownloading = _downloadingAttachmentId == doc.id;
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade400),
            ),
            child: Row(
              children: [
                const Icon(Icons.description, color: Color(0xFF455A64), size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doc.namaFile,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                      Text(doc.formattedSize, style: const TextStyle(color: Colors.grey, fontSize: 11.5)),
                    ],
                  ),
                ),
                IconButton(
                  icon: isDownloading
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.download, color: Color(0xFF1565C0)),
                  tooltip: 'Unduh & Buka Dokumen',
                  onPressed: isDownloading ? null : () => _handleDownloadAndOpen(doc),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}
