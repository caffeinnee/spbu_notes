import 'package:flutter/material.dart';
import '../../../core/app_theme.dart';
import '../models/note_model.dart';

/// Widget Kartu Catatan sesuai spesifikasi terukur antarmuka (UI):
/// - Margin horizontal 10 dp, tinggi minimal 83 dp, warna putih, sudut membulat 12 dp, bayangan tipis.
/// - Ikon di kiri (lebar 58 dp, SizedBox tetap, fit contain) memakai assets/images/ikon_catatan.png.
/// - Judul bold 17 sp, tanggal abu format dd-MM-yyyy HH:mm.
/// - Menampilkan nama pembuat (nama_lengkap & email) bila tersedia (pada menu Monitoring).
/// - Ikon gembok untuk catatan yang terkunci PIN.
/// - Tombol lingkaran abu-abu (#949494) dengan panah putih di kanan.
class NoteCardWidget extends StatelessWidget {
  final NoteModel note;
  final VoidCallback onTap;

  const NoteCardWidget({
    super.key,
    required this.note,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 83),
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.cardWhite,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                // Ikon Catatan di kiri: lebar tetap 58 dp, fit contain
                SizedBox(
                  width: 58,
                  height: 58,
                  child: Image.asset(
                    'assets/images/ikon_catatan.png',
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF5C6BC0),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.note_alt, color: Colors.white, size: 30),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 12),

                // Judul, Pembuat (opsional), & Tanggal Catatan
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              note.judul,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textDark,
                              ),
                            ),
                          ),
                          // Ikon gembok untuk catatan terkunci PIN
                          if (note.isPinLocked) ...[
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.lock,
                              key: Key('note_card_lock_icon'),
                              size: 18,
                              color: Color(0xFFF57F17),
                            ),
                          ],
                        ],
                      ),
                      // Identitas pembuat (khusus menu Monitoring)
                      if (note.creatorName != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          note.creatorEmail != null
                              ? '${note.creatorName} (${note.creatorEmail})'
                              : note.creatorName!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1565C0),
                          ),
                        ),
                      ],
                      const SizedBox(height: 3),
                      Text(
                        note.formattedDate,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                // Tombol Panah Bulat Abu-abu (#949494) dengan Panah Putih
                Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                    color: AppTheme.arrowCircleGrey,
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.arrow_forward_ios,
                      size: 13,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
