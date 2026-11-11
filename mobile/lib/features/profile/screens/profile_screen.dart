import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/app_theme.dart';
import '../../auth/providers/auth_provider.dart';

/// Halaman Pengaturan Akun (Profil Pengguna) sesuai Gambar 3.10 & SPEC.md.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _usernameController;
  late final TextEditingController _namaLengkapController;
  late final TextEditingController _kotaAsalController;
  late final TextEditingController _nomorHpController;
  late final TextEditingController _emailController;
  final TextEditingController _passwordController = TextEditingController();

  String? _selectedJenisKelamin;
  bool _obscurePassword = true;
  final List<String> _jenisKelaminOptions = ['Laki-laki', 'Perempuan'];

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    final user = auth.currentUser;

    _usernameController = TextEditingController(text: user?.username ?? '');
    _namaLengkapController = TextEditingController(text: user?.namaLengkap ?? '');
    _kotaAsalController = TextEditingController(text: user?.kotaAsal ?? '');
    _nomorHpController = TextEditingController(text: user?.nomorHp ?? '');
    _emailController = TextEditingController(text: user?.email ?? '');
    _selectedJenisKelamin = user?.jenisKelamin;
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _namaLengkapController.dispose();
    _kotaAsalController.dispose();
    _nomorHpController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleUpdate() async {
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

    // CATATAN KEAMANAN: Role HANYA ditampilkan, TIDAK PERNAH dikirim ke PUT /profile.
    final success = await auth.updateProfile(
      username: _usernameController.text.trim(),
      namaLengkap: _namaLengkapController.text.trim(),
      jenisKelamin: _selectedJenisKelamin!,
      kotaAsal: _kotaAsalController.text.trim(),
      nomorHp: _nomorHpController.text.trim(),
      email: _emailController.text.trim(),
      password: _passwordController.text.isNotEmpty ? _passwordController.text : null,
    );

    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profil berhasil diperbarui!'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.currentUser;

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
          'Pengaturan Akun',
          style: TextStyle(
            color: AppTheme.textDark,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Info Role (Read-only sesuai spesifikasi)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.primaryAmber, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        user?.isAdmin == true ? Icons.admin_panel_settings : Icons.badge,
                        color: user?.isAdmin == true ? Colors.red.shade800 : Colors.blue.shade800,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Role Akun (Hak Akses ABAC)',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMuted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              user?.role.toUpperCase() ?? 'KARYAWAN',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: user?.isAdmin == true
                                    ? Colors.red.shade800
                                    : Colors.blue.shade800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Text(
                        '(Tetap)',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Pesan Error Umum jika ada
                if (auth.errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade100,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.redAccent),
                    ),
                    child: Text(
                      auth.errorMessage!,
                      style: const TextStyle(color: Colors.red, fontSize: 13),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                // Username
                const Text('Username', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _usernameController,
                  decoration: AppTheme.inputDecoration(
                    hintText: 'Username',
                    errorText: auth.fieldErrors['username'],
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) return 'Username wajib diisi';
                    return null;
                  },
                ),
                const SizedBox(height: 14),

                // Nama Lengkap
                const Text('Nama Lengkap', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 6),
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
                const SizedBox(height: 14),

                // Jenis Kelamin
                const Text('Jenis Kelamin', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: _selectedJenisKelamin,
                  dropdownColor: Colors.white,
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
                const SizedBox(height: 14),

                // Kota Asal
                const Text('Kota Asal', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 6),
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
                const SizedBox(height: 14),

                // Nomor HP
                const Text('Nomor HP', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 6),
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
                const SizedBox(height: 14),

                // Email
                const Text('Email', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 6),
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
                const SizedBox(height: 14),

                // Password Baru (Opsional)
                const Text(
                  'Password Baru (Opsional)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Biarkan kosong jika tidak ingin mengganti password.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  decoration: AppTheme.inputDecoration(
                    hintText: 'Masukkan password baru...',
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
                    if (val != null && val.isNotEmpty && val.length < 6) {
                      return 'Password minimal 6 karakter';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 28),

                // Tombol Simpan Perubahan
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: auth.isLoading ? null : _handleUpdate,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryAmber,
                      foregroundColor: AppTheme.textDark,
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: auth.isLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: AppTheme.textDark,
                            ),
                          )
                        : const Text(
                            'SIMPAN PERUBAHAN',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
