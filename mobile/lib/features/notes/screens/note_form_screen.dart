import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/app_theme.dart';
import '../../../core/error_handler.dart';
import '../models/note_model.dart';
import '../providers/notes_provider.dart';

/// Halaman Tambah & Ubah Catatan Operasional sesuai rancangan desain buku bergaris.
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

  bool _isSaving = false;
  bool _isLoadingDetail = false;
  String? _errorMessage;

  bool get _isEditMode => widget.note != null;

  @override
  void initState() {
    super.initState();
    _judulController = TextEditingController(text: widget.note?.judul ?? '');
    _isiController = TextEditingController(text: widget.note?.isi ?? '');

    // Jika mode edit dan isi belum dimuat (misal dari daftar yang tidak membawa isi lengkap):
    if (_isEditMode && widget.note?.isi == null && !widget.note!.isPinLocked) {
      _loadNoteDetail();
    }
  }

  @override
  void dispose() {
    _judulController.dispose();
    _isiController.dispose();
    super.dispose();
  }

  Future<void> _loadNoteDetail() async {
    setState(() => _isLoadingDetail = true);
    try {
      final provider = context.read<NotesProvider>();
      final detail = await provider.getNoteDetail(widget.note!.id);
      if (mounted) {
        _isiController.text = detail.isi ?? '';
      }
    } catch (e) {
      if (mounted) {
        final err = ErrorHandler.handle(e);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err.message), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingDetail = false);
      }
    }
  }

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
        // CATATAN KEAMANAN: PUT /api/notes/{id} HANYA mengirim judul dan isi
        await provider.updateNote(widget.note!.id, judul: judul, isi: isi);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Catatan berhasil diperbarui!'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context, true);
        }
      } else {
        // CATATAN KEAMANAN: POST /api/notes HANYA mengirim judul dan isi
        await provider.createNote(judul: judul, isi: isi);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Catatan baru berhasil dibuat!'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context, true);
        }
      }
    } catch (e) {
      if (mounted) {
        final appError = ErrorHandler.handle(e);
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
      await provider.deleteNote(widget.note!.id);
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
      if (mounted) {
        final err = ErrorHandler.handle(e);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
          : Form(
              key: _formKey,
              child: Stack(
                children: [
                  // Pola kertas bergaris kuning sesuai rancangan antarmuka
                  CustomPaint(
                    size: Size.infinite,
                    painter: _NotebookLinedPainter(),
                  ),

                  // Konten Teks
                  SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Teks Suntingan / Tanggal
                        if (_isEditMode) ...[
                          Text(
                            'Suntingan • ${widget.note!.formattedDate}',
                            style: const TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // Pesan Error jika ada
                        if (_errorMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.all(10),
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: Colors.red.shade100,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.redAccent),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.error_outline, color: Colors.redAccent, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _errorMessage!,
                                    style: const TextStyle(color: Colors.red, fontSize: 13),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // Input Isi Catatan (Multilined)
                        TextFormField(
                          key: const Key('note_content_input'),
                          controller: _isiController,
                          keyboardType: TextInputType.multiline,
                          maxLines: null,
                          minLines: 12,
                          style: const TextStyle(
                            fontSize: 16,
                            height: 1.8,
                            color: AppTheme.textDark,
                          ),
                          decoration: const InputDecoration(
                            hintText: 'Tulis catatanmu di sini...',
                            hintStyle: TextStyle(
                              color: Color(0xFF9E9E9E),
                              fontSize: 16,
                            ),
                            border: InputBorder.none,
                          ),
                        ),

                        const SizedBox(height: 80), // Ruang untuk floating button
                      ],
                    ),
                  ),
                ],
              ),
            ),
      // Floating Action Button Simpan (Sesuai rancangan tombol disket kuning di bawah)
      floatingActionButton: FloatingActionButton(
        key: const Key('note_save_fab_button'),
        onPressed: _isSaving ? null : _handleSave,
        backgroundColor: AppTheme.primaryAmber,
        elevation: 3,
        shape: const CircleBorder(),
        child: _isSaving
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
              )
            : const Icon(Icons.save, color: Colors.white, size: 26),
      ),
    );
  }
}

/// Custom Painter untuk menggambar garis-garis buku catatan kuning.
class _NotebookLinedPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppTheme.noteLineColor
      ..strokeWidth = 1.0;

    const double lineHeight = 28.8; // Menyesuaikan tinggi baris font (16 * 1.8)
    const double startY = 48.0;

    for (double y = startY; y < size.height; y += lineHeight) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
