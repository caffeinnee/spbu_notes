import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/app_theme.dart';
import '../providers/auth_provider.dart';

/// Halaman Registrasi Akun Karyawan Baru sesuai rancangan antarmuka (docs/ui/).
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final _emailController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _namaLengkapController = TextEditingController();
  final _kotaAsalController = TextEditingController();
  final _nomorHpController = TextEditingController();

  String? _selectedJenisKelamin;
  bool _obscurePassword = true;

  final List<String> _jenisKelaminOptions = ['Laki-laki', 'Perempuan'];

  @override
  void dispose() {
    _emailController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _namaLengkapController.dispose();
    _kotaAsalController.dispose();
    _nomorHpController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedJenisKelamin == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih jenis kelamin terlebih dahulu.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final auth = context.read<AuthProvider>();

    // CATATAN KEAMANAN: Role tidak dikirim dari aplikasi mobile;
    // backend selalu memaksakan role 'karyawan' sesuai SPEC Aturan Wajib 2.
    final success = await auth.register(
      email: _emailController.text.trim(),
      username: _usernameController.text.trim(),
      password: _passwordController.text,
      namaLengkap: _namaLengkapController.text.trim(),
      jenisKelamin: _selectedJenisKelamin!,
      kotaAsal: _kotaAsalController.text.trim(),
      nomorHp: _nomorHpController.text.trim(),
    );

    if (success && mounted) {
      // Sesuai flowchart skripsi: setelah berhasil mendaftar, kembali ke halaman login
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Registrasi akun berhasil! Silakan login.'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: AppTheme.backgroundCream,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Judul Layar Registrasi
                  const Text(
                    'Register New Account',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2E2E2E),
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Container Kartu Gelap (Dark Grey Card)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                    decoration: BoxDecoration(
                      color: AppTheme.darkCard,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(50),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Pesan Error Umum
                        if (auth.errorMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.red.shade900.withAlpha(200),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.redAccent),
                            ),
                            child: Text(
                              auth.errorMessage!,
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Input Email
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: AppTheme.inputDecoration(
                            hintText: 'Email',
                            errorText: auth.fieldErrors['email'],
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) return 'Email wajib diisi';
                            if (!val.contains('@')) return 'Format email tidak valid';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),

                        // Input Username
                        TextFormField(
                          controller: _usernameController,
                          decoration: AppTheme.inputDecoration(
                            hintText: 'Username (untuk login)',
                            errorText: auth.fieldErrors['username'],
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) return 'Username wajib diisi';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),

                        // Input Password
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          decoration: AppTheme.inputDecoration(
                            hintText: 'Password',
                            errorText: auth.fieldErrors['password'],
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword ? Icons.visibility_off : Icons.visibility,
                                color: Colors.grey,
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                            ),
                          ),
                          validator: (val) {
                            if (val == null || val.isEmpty) return 'Password wajib diisi';
                            if (val.length < 6) return 'Password minimal 6 karakter';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),

                        // Input Nama Lengkap
                        TextFormField(
                          controller: _namaLengkapController,
                          decoration: AppTheme.inputDecoration(
                            hintText: 'Nama Lengkap',
                            errorText: auth.fieldErrors['nama_lengkap'],
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) return 'Nama lengkap wajib diisi';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),

                        // Input Jenis Kelamin (Dropdown Form)
                        DropdownButtonFormField<String>(
                          initialValue: _selectedJenisKelamin,
                          dropdownColor: Colors.white,
                          style: const TextStyle(color: Colors.black87, fontSize: 15),
                          decoration: AppTheme.inputDecoration(
                            hintText: 'Pilih Jenis Kelamin',
                            errorText: auth.fieldErrors['jenis_kelamin'],
                          ),
                          items: _jenisKelaminOptions.map((jk) {
                            return DropdownMenuItem<String>(
                              value: jk,
                              child: Text(jk),
                            );
                          }).toList(),
                          onChanged: (val) {
                            setState(() {
                              _selectedJenisKelamin = val;
                            });
                          },
                          validator: (val) => val == null ? 'Pilih jenis kelamin' : null,
                        ),
                        const SizedBox(height: 12),

                        // Input Kota Asal
                        TextFormField(
                          controller: _kotaAsalController,
                          decoration: AppTheme.inputDecoration(
                            hintText: 'Kota Asal',
                            errorText: auth.fieldErrors['kota_asal'],
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) return 'Kota asal wajib diisi';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),

                        // Input Nomor HP
                        TextFormField(
                          controller: _nomorHpController,
                          keyboardType: TextInputType.phone,
                          decoration: AppTheme.inputDecoration(
                            hintText: 'Nomor HP',
                            errorText: auth.fieldErrors['nomor_hp'],
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) return 'Nomor HP wajib diisi';
                            return null;
                          },
                        ),
                        const SizedBox(height: 22),

                        // Tombol DAFTAR
                        SizedBox(
                          height: 52,
                          child: ElevatedButton(
                            onPressed: auth.isLoading ? null : _handleRegister,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryYellow,
                              foregroundColor: Colors.white,
                              elevation: 2,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                            ),
                            child: auth.isLoading
                                ? const SizedBox(
                                    height: 22,
                                    width: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'DAFTAR',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1.1,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Tautan Kembali ke Login
                        Center(
                          child: TextButton(
                            onPressed: () {
                              auth.clearErrors();
                              Navigator.pop(context);
                            },
                            child: const Text(
                              'Sudah punya akun? Login',
                              style: TextStyle(
                                color: Color(0xFFF57F17),
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
