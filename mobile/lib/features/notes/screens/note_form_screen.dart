import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../core/app_theme.dart';
import '../../../core/error_handler.dart';
import '../models/attachment_model.dart';
import '../models/note_model.dart';
import '../providers/notes_provider.dart';
import '../widgets/pin_dialog.dart';

/// Halaman Tambah & Ubah Catatan Operasional sesuai Gambar 3.11 & SPEC.md (Fase 6c).
class NoteFormScreen extends StatefulWidget {
  final NoteModel? note; // Bernilai null jika membuat catatan baru

  const NoteFormScreen({super.key, this.note});

  @override
  State<NoteFormScreen> createState() => _NoteFormScreenState();
}

class _NoteFormScreenState extends State<NoteFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _judulController;
  late final TextEditingController _isiController;
  final TextEditingController _newPinController = TextEditingController();

  late NoteModel? _currentNote;
  bool _isSaving = false;
  bool _isLoadingDetail = false;
  bool _isLockWithPin = false; // Checkbox aktivasi PIN saat catatan baru
  bool _obscureNewPin = true;
  String? _errorMessage;

  // State Lampiran (Fase 6c)
  List<AttachmentModel> _attachments = [];
  bool _isLoadingAttachments = false;
  bool _isUploadingAttachment = false;
  int? _downloadingAttachmentId;

  bool get _isEditMode => _currentNote != null;

  @override
  void initState() {
    super.initState();
    _currentNote = widget.note;
    _judulController = TextEditingController(text: _currentNote?.judul ?? '');
    _isiController = TextEditingController(text: _currentNote?.isi ?? '');

    if (_isEditMode) {
      _loadNoteDetailAndAttachments();
    }
  }

  @override
  void dispose() {
    _judulController.dispose();
    _isiController.dispose();
    _newPinController.dispose();
    super.dispose();
  }

  /// Memuat detail isi catatan dan daftar lampiran (dengan penanganan re-verifikasi HTTP 423).
  Future<void> _loadNoteDetailAndAttachments() async {
    if (!_isEditMode) return;

    setState(() {
      _isLoadingDetail = true;
      _isLoadingAttachments = true;
    });

    final provider = context.read<NotesProvider>();

    try {
      final detail = await provider.getNoteDetail(_currentNote!.id);
      if (mounted) {
        _isiController.text = detail.isi ?? '';
        _currentNote = detail;
      }
    } catch (e) {
      final err = ErrorHandler.handle(e);
      // Jika izin buka 5 menit sudah habis (HTTP 423), minta verifikasi PIN kembali
      if (err.statusCode == 423 && mounted) {
        final verified = await _promptReverifyPin();
        if (verified) {
          return _loadNoteDetailAndAttachments();
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err.message), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingDetail = false);
      }
    }

    // Ambil daftar lampiran
    try {
      final list = await provider.fetchAttachments(_currentNote!.id);
      if (mounted) {
        setState(() {
          _attachments = list;
          _isLoadingAttachments = false;
        });
      }
    } catch (e) {
      final err = ErrorHandler.handle(e);
      if (err.statusCode == 423 && mounted) {
        final verified = await _promptReverifyPin();
        if (verified) {
          return _loadNoteDetailAndAttachments();
        }
      }
      if (mounted) {
        setState(() => _isLoadingAttachments = false);
      }
    }
  }

  /// Dialog re-verifikasi PIN jika backend mengembalikan HTTP 423 Locked.
  Future<bool> _promptReverifyPin() async {
    if (!mounted || _currentNote == null) return false;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PinDialog(
        noteId: _currentNote!.id,
        mode: PinDialogMode.verify,
        noteTitle: _currentNote!.judul,
      ),
    );

    return result == true;
  }

  /// Menyimpan catatan (POST baru atau PUT perbarui).
  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final provider = context.read<NotesProvider>();
    final judul = _judulController.text.trim();
    final isi = _isiController.text;

    try {
      if (_isEditMode) {
        // PUT /api/notes/{id} HANYA mengirim judul dan isi
        final updated = await provider.updateNote(_currentNote!.id, judul: judul, isi: isi);
        if (mounted) {
          setState(() => _currentNote = updated);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Catatan berhasil diperbarui!'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context, true);
        }
      } else {
        // Alur Tambah Catatan Baru (Fase 6c):
        // 1. POST /api/notes (hanya judul dan isi)
        final newNote = await provider.createNote(judul: judul, isi: isi);

        if (newNote != null && mounted) {
          // 2. Jika opsi "Kunci dengan PIN" dipilih, panggil POST /api/notes/{id}/pin
          if (_isLockWithPin && _newPinController.text.isNotEmpty) {
            try {
              await provider.setPin(newNote.id, _newPinController.text.trim());
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Catatan dan PIN berhasil disimpan!'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            } catch (pinErr) {
              final appError = ErrorHandler.handle(pinErr);
              if (mounted) {
                // Tampilkan pesan jelas bahwa catatan tersimpan tanpa kunci
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Catatan tersimpan tanpa kunci PIN: ${appError.message}'),
                    backgroundColor: Colors.orange.shade800,
                    duration: const Duration(seconds: 4),
                  ),
                );
              }
            }
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Catatan baru berhasil dibuat!'),
                backgroundColor: Colors.green,
              ),
            );
          }

          if (mounted) {
            Navigator.pop(context, true);
          }
        }
      }
    } catch (e) {
      final appError = ErrorHandler.handle(e);
      // Jika terblokir 423 pada saat update, minta PIN
      if (appError.statusCode == 423 && mounted) {
        final verified = await _promptReverifyPin();
        if (verified) {
          return _handleSave();
        }
      }

      if (mounted) {
        setState(() {
          _errorMessage = appError.message;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(appError.message),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  /// Aktivasi PIN pada catatan yang sudah ada dan belum terkunci.
  Future<void> _handleActivatePinForExistingNote() async {
    if (!_isEditMode || _currentNote!.isPinLocked) return;

    final success = await showDialog<bool>(
      context: context,
      builder: (_) => PinDialog(
        noteId: _currentNote!.id,
        mode: PinDialogMode.activate,
        noteTitle: _currentNote!.judul,
      ),
    );

    if (success == true && mounted) {
      setState(() {
        _currentNote = _currentNote!.copyWith(isPinLocked: true);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Catatan berhasil dikunci dengan PIN!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  /// Hapus catatan secara permanen.
  Future<void> _handleDelete() async {
    if (!_isEditMode) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Catatan'),
        content: const Text('Apakah Anda yakin ingin menghapus catatan ini secara permanen?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _isSaving = true);
    final provider = context.read<NotesProvider>();

    try {
      await provider.deleteNote(_currentNote!.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Catatan berhasil dihapus.'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      final err = ErrorHandler.handle(e);
      if (err.statusCode == 423 && mounted) {
        final verified = await _promptReverifyPin();
        if (verified) {
          return _handleDelete();
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err.message), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  /// Pilih dan unggah lampiran berkas (Foto atau Dokumen).
  Future<void> _pickAndUploadAttachment({required bool isImage}) async {
    if (!_isEditMode) return;

    try {
      final allowedExtensions = isImage
          ? ['jpg', 'jpeg', 'png']
          : ['pdf', 'docx', 'xlsx'];

      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: allowedExtensions,
      );

      if (result == null || result.files.single.path == null) {
        return;
      }

      final filePath = result.files.single.path!;
      final file = File(filePath);

      // Validasi ukuran di sisi klien: maksimal 5 MB
      final fileSizeBytes = await file.length();
      if (!mounted) return;
      if (fileSizeBytes > 5 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ukuran berkas melebihi batas maksimal 5 MB.'),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }

      setState(() => _isUploadingAttachment = true);
      final provider = context.read<NotesProvider>();

      final newAttachment = await provider.uploadAttachment(_currentNote!.id, filePath);

      if (mounted) {
        setState(() {
          _attachments.insert(0, newAttachment);
          _isUploadingAttachment = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Lampiran berhasil diunggah!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploadingAttachment = false);
        final err = ErrorHandler.handle(e);
        if (err.statusCode == 423) {
          final verified = await _promptReverifyPin();
          if (!mounted) return;
          if (verified) {
            return _pickAndUploadAttachment(isImage: isImage);
          }
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err.message), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  /// Unduh dan buka lampiran berkas via open_filex.
  Future<void> _handleDownloadAndOpen(AttachmentModel attachment) async {
    setState(() => _downloadingAttachmentId = attachment.id);

    try {
      final provider = context.read<NotesProvider>();
      await provider.downloadAndOpenAttachment(attachment);
    } catch (e) {
      if (mounted) {
        final err = ErrorHandler.handle(e);
        if (err.statusCode == 423) {
          final verified = await _promptReverifyPin();
          if (!mounted) return;
          if (verified) {
            return _handleDownloadAndOpen(attachment);
          }
        }
        if (!mounted) return;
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
    return Form(
      key: _formKey,
      child: Scaffold(
      backgroundColor: AppTheme.backgroundCream,
      appBar: AppBar(
        backgroundColor: AppTheme.primaryAmber,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppTheme.textDark),
          onPressed: () => Navigator.pop(context),
        ),
        title: TextFormField(
          key: const Key('note_title_input'),
          controller: _judulController,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.textDark,
          ),
          decoration: const InputDecoration(
            hintText: 'Judul Catatan...',
            hintStyle: TextStyle(
              color: Colors.black54,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
            border: InputBorder.none,
          ),
          validator: (val) {
            if (val == null || val.trim().isEmpty) {
              return 'Judul catatan wajib diisi';
            }
            return null;
          },
        ),
        actions: [
          // Aksi Kunci dengan PIN untuk catatan yang sudah ada & belum terkunci
          if (_isEditMode && !_currentNote!.isPinLocked)
            IconButton(
              icon: const Icon(Icons.lock_open, color: AppTheme.textDark),
              tooltip: 'Kunci dengan PIN',
              onPressed: _isSaving ? null : _handleActivatePinForExistingNote,
            )
          else if (_isEditMode && _currentNote!.isPinLocked)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Icon(Icons.lock, color: Color(0xFFF57F17)),
            ),

          if (_isEditMode)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: AppTheme.textDark),
              tooltip: 'Hapus Catatan',
              onPressed: _isSaving ? null : _handleDelete,
            ),
          IconButton(
            key: const Key('note_save_appbar_button'),
            icon: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.textDark),
                  )
                : const Icon(Icons.save, color: AppTheme.textDark),
            tooltip: 'Simpan',
            onPressed: _isSaving ? null : _handleSave,
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: _isLoadingDetail
          ? const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primaryAmber),
              ),
            )
          : Column(
                children: [
                  // Area Editor Catatan (Kertas Bergaris)
                  Expanded(
                    child: Stack(
                      children: [
                        CustomPaint(
                          size: Size.infinite,
                          painter: _NotebookLinedPainter(),
                        ),
                        SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Suntingan timestamp
                              if (_isEditMode) ...[
                                Text(
                                  'Suntingan • ${_currentNote!.formattedDate}',
                                  style: const TextStyle(
                                    color: AppTheme.textMuted,
                                    fontSize: 12.5,
                                  ),
                                ),
                                const SizedBox(height: 10),
                              ],

                              // Form Opsi Aktivasi PIN saat membuat catatan baru
                              if (!_isEditMode) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: AppTheme.primaryAmber, width: 1.5),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          const Icon(Icons.lock_outline, color: Color(0xFFF57F17), size: 20),
                                          const SizedBox(width: 8),
                                          const Expanded(
                                            child: Text(
                                              'Kunci dengan PIN (Opsional)',
                                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                                            ),
                                          ),
                                          Switch(
                                            value: _isLockWithPin,
                                            activeThumbColor: AppTheme.primaryAmber,
                                            onChanged: (val) {
                                              setState(() {
                                                _isLockWithPin = val;
                                                if (!val) _newPinController.clear();
                                              });
                                            },
                                          ),
                                        ],
                                      ),
                                      if (_isLockWithPin) ...[
                                        const Text(
                                          'PIN berupa 4-6 digit angka. PIN tidak dapat diubah setelah diaktifkan.',
                                          style: TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
                                        ),
                                        const SizedBox(height: 8),
                                        TextFormField(
                                          key: const Key('note_new_pin_input'),
                                          controller: _newPinController,
                                          keyboardType: TextInputType.number,
                                          obscureText: _obscureNewPin,
                                          maxLength: 6,
                                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                          decoration: InputDecoration(
                                            hintText: 'Masukkan 4-6 digit PIN...',
                                            counterText: '',
                                            filled: true,
                                            fillColor: AppTheme.backgroundCream,
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                            suffixIcon: IconButton(
                                              icon: Icon(
                                                _obscureNewPin ? Icons.visibility_off : Icons.visibility,
                                                color: Colors.grey,
                                              ),
                                              onPressed: () {
                                                setState(() => _obscureNewPin = !_obscureNewPin);
                                              },
                                            ),
                                          ),
                                          validator: (val) {
                                            if (_isLockWithPin) {
                                              if (val == null || val.trim().isEmpty) {
                                                return 'PIN wajib diisi bila opsi kunci aktif';
                                              }
                                              if (!RegExp(r'^[0-9]{4,6}$').hasMatch(val.trim())) {
                                                return 'PIN harus 4 sampai 6 digit angka';
                                              }
                                            }
                                            return null;
                                          },
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],

                              // Pesan Error bila ada
                              if (_errorMessage != null) ...[
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  margin: const EdgeInsets.only(bottom: 12),
                                  decoration: BoxDecoration(
                                    color: Colors.red.shade100,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: Colors.redAccent),
                                  ),
                                  child: Text(_errorMessage!, style: const TextStyle(color: Colors.red, fontSize: 13)),
                                ),
                              ],

                              // Input Isi Catatan
                              TextFormField(
                                key: const Key('note_content_input'),
                                controller: _isiController,
                                keyboardType: TextInputType.multiline,
                                maxLines: null,
                                minLines: 8,
                                style: const TextStyle(fontSize: 16, height: 1.8, color: AppTheme.textDark),
                                decoration: const InputDecoration(
                                  hintText: 'Tulis catatanmu di sini...',
                                  hintStyle: TextStyle(color: Color(0xFF9E9E9E), fontSize: 16),
                                  border: InputBorder.none,
                                ),
                              ),

                              const SizedBox(height: 16),

                              // Tampilan Daftar Lampiran (Foto & Dokumen sesuai Gambar 3.11)
                              if (_isEditMode) ...[
                                _buildAttachmentsSection(),
                                const SizedBox(height: 16),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Bagian Tombol Upload Lampiran di Bagian Bawah (Sesuai Gambar 3.11)
                  if (_isEditMode) _buildUploadButtonsSection(),
                ],
              ),
      ),
    );
  }

  /// Section Daftar Lampiran Berkas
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
          'Lampiran Berkas:',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.textDark),
        ),
        const SizedBox(height: 8),

        // 1. Lampiran Foto (Thumbnail Kotak dengan Preview)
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
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: Colors.blueGrey.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.image, color: Colors.blueAccent, size: 32),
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

        // 2. Lampiran Dokumen (Format Sesuai UI Gambar 3.11: box putih dengan ikon file)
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
                const Icon(Icons.description, color: Color(0xFF455A64), size: 28),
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

  /// Bagian Tombol Upload Lampiran (Upload Gambar & Upload File) Sesuai Gambar 3.11
  Widget _buildUploadButtonsSection() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.backgroundCream,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            // Tombol UPLOAD GAMBAR
            Expanded(
              child: ElevatedButton.icon(
                key: const Key('btn_upload_gambar'),
                onPressed: (_isUploadingAttachment || _isSaving)
                    ? null
                    : () => _pickAndUploadAttachment(isImage: true),
                icon: const Icon(Icons.add_photo_alternate, size: 20),
                label: const Text(
                  'UPLOAD GAMBAR',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryAmber,
                  foregroundColor: AppTheme.textDark,
                  elevation: 2,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Tombol UPLOAD FILE (Dokumen)
            Expanded(
              child: ElevatedButton.icon(
                key: const Key('btn_upload_file'),
                onPressed: (_isUploadingAttachment || _isSaving)
                    ? null
                    : () => _pickAndUploadAttachment(isImage: false),
                icon: const Icon(Icons.upload_file, size: 20),
                label: const Text(
                  'UPLOAD FILE',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryAmber,
                  foregroundColor: AppTheme.textDark,
                  elevation: 2,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Custom Painter untuk pola garis buku kuning
class _NotebookLinedPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppTheme.noteLineColor
      ..strokeWidth = 1.0;

    const double lineHeight = 28.8;
    const double startY = 48.0;

    for (double y = startY; y < size.height; y += lineHeight) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
