import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/app_theme.dart';
import '../../../core/error_handler.dart';
import '../providers/notes_provider.dart';
import 'package:provider/provider.dart';

enum PinDialogMode {
  verify, // Verifikasi PIN untuk membuka catatan terkunci
  activate, // Aktivasi PIN baru pada catatan yang belum terkunci
  disable, // Verifikasi PIN saat ini untuk menonaktifkan kunci PIN
}

/// Dialog PIN untuk Verifikasi Catatan Terkunci atau Aktivasi PIN Baru.
/// Mematuhi aturan keamanan:
/// - Validasi 4-6 digit angka di klien.
/// - Menghitung mundur (rate limiter) pada HTTP 429 dan menonaktifkan tombol submit.
/// - PIN TIDAK PERNAH disimpan di storage atau log.
class PinDialog extends StatefulWidget {
  final int noteId;
  final PinDialogMode mode;
  final String noteTitle;
  final int initialRemainingSeconds; // Untuk kebutuhan testing & lockout instan

  const PinDialog({
    super.key,
    required this.noteId,
    this.mode = PinDialogMode.verify,
    this.noteTitle = '',
    this.initialRemainingSeconds = 0,
  });

  @override
  State<PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<PinDialog> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _pinController = TextEditingController();

  bool _isLoading = false;
  bool _obscureText = true;
  String? _errorMessage;
  int _remainingSeconds = 0;
  Timer? _countdownTimer;

  bool get _isLockedOut => _remainingSeconds > 0;

  @override
  void initState() {
    super.initState();
    if (widget.initialRemainingSeconds > 0) {
      _startCountdown(widget.initialRemainingSeconds);
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _pinController.dispose();
    super.dispose();
  }

  void _startCountdown(int seconds) {
    _countdownTimer?.cancel();
    setState(() {
      _remainingSeconds = seconds;
    });

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      setState(() {
        if (_remainingSeconds > 1) {
          _remainingSeconds--;
        } else {
          _remainingSeconds = 0;
          _errorMessage = null;
          timer.cancel();
        }
      });
    });
  }

  Future<void> _handleSubmit() async {
    if (_isLockedOut || _isLoading) return;

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final pin = _pinController.text.trim();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final notesProvider = context.read<NotesProvider>();

      if (widget.mode == PinDialogMode.activate) {
        // Panggil aktivasi PIN
        await notesProvider.setPin(widget.noteId, pin);
        if (mounted) {
          Navigator.pop(context, true);
        }
      } else if (widget.mode == PinDialogMode.disable) {
        // Panggil penonaktifan PIN (memerlukan verifikasi PIN saat ini)
        await notesProvider.disablePin(widget.noteId, pin);
        if (mounted) {
          Navigator.pop(context, true);
        }
      } else {
        // Panggil verifikasi PIN
        await notesProvider.verifyPin(widget.noteId, pin);
        if (mounted) {
          Navigator.pop(context, true);
        }
      }
    } catch (e) {
      if (!mounted) return;

      final appError = ErrorHandler.handle(e);

      setState(() {
        _isLoading = false;

        // HTTP 429: Lockout Rate Limiter
        if (appError.statusCode == 429) {
          final retrySeconds = appError.retryAfterSeconds ?? 300;
          _errorMessage = appError.message;
          _startCountdown(retrySeconds);
        }
        // HTTP 422: PIN Salah
        else if (appError.statusCode == 422) {
          if (appError.remainingAttempts != null) {
            _errorMessage = 'PIN salah. Sisa kesempatan: ${appError.remainingAttempts} kali.';
          } else {
            _errorMessage = appError.message;
          }
        }
        // Error lainnya (403, 409, dll)
        else {
          _errorMessage = appError.message;
        }
      });
    } finally {
      if (mounted && !_isLockedOut) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isActivate = widget.mode == PinDialogMode.activate;
    final isDisable = widget.mode == PinDialogMode.disable;

    return AlertDialog(
      key: const Key('pin_dialog'),
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Icon(
            (isActivate || isDisable) ? Icons.lock_outline : Icons.lock,
            color: const Color(0xFFF57F17),
            size: 24,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isActivate
                  ? 'Kunci Catatan dengan PIN'
                  : (isDisable ? 'Nonaktifkan PIN Catatan' : 'Kunci Catatan'),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.textDark,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isActivate) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.primaryAmber),
                  ),
                  child: const Text(
                    'PIN akan melindungi catatan ini. Anda dapat menonaktifkannya kapan saja dengan memasukkan PIN.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF795548),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Info Lockout Rate Limiter
              if (_isLockedOut) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.redAccent),
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.timer_off, color: Colors.redAccent, size: 28),
                      const SizedBox(height: 6),
                      Text(
                        'Verifikasi terkunci selama:\n$_remainingSeconds detik',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Tombol verifikasi dinonaktifkan sementara.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.red, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ] else if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.redAccent),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(color: Colors.red, fontSize: 12.5),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              Text(
                isActivate
                    ? 'Buat PIN 4 sampai 6 digit angka untuk mengunci catatan:'
                    : (isDisable
                        ? 'Masukkan PIN saat ini untuk menonaktifkan kunci catatan:'
                        : 'Masukkan PIN untuk membuka catatan:'),
                style: const TextStyle(fontSize: 13.5, color: AppTheme.textMuted),
              ),
              const SizedBox(height: 10),

              // Input PIN
              TextFormField(
                key: const Key('pin_input_field'),
                controller: _pinController,
                keyboardType: TextInputType.number,
                obscureText: _obscureText,
                enabled: !_isLockedOut && !_isLoading,
                maxLength: 6,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                ],
                style: const TextStyle(
                  fontSize: 20,
                  letterSpacing: 4,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  hintText: '••••',
                  counterText: '',
                  filled: true,
                  fillColor: _isLockedOut ? Colors.grey.shade200 : AppTheme.backgroundCream,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppTheme.primaryAmber, width: 1.5),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppTheme.primaryAmber, width: 2),
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureText ? Icons.visibility_off : Icons.visibility,
                      color: Colors.grey,
                    ),
                    onPressed: () {
                      setState(() {
                        _obscureText = !_obscureText;
                      });
                    },
                  ),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'PIN wajib diisi';
                  }
                  if (!RegExp(r'^[0-9]{4,6}$').hasMatch(val.trim())) {
                    return 'PIN harus berupa 4 sampai 6 digit angka';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('pin_cancel_button'),
          onPressed: _isLoading ? null : () => Navigator.pop(context, false),
          child: const Text('BATAL', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
        ),
        ElevatedButton(
          key: const Key('pin_submit_button'),
          // NONAKTIFKAN TOMBOL JIKA DALAM MASA LOCKOUT ATAU SEDANG LOADING
          onPressed: (_isLockedOut || _isLoading) ? null : _handleSubmit,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primaryAmber,
            foregroundColor: AppTheme.textDark,
            elevation: 1,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: _isLoading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.textDark),
                )
              : Text(
                  isActivate
                      ? 'SIMPAN PIN'
                      : (isDisable ? 'NONAKTIFKAN' : 'BUKA'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
        ),
      ],
    );
  }
}
