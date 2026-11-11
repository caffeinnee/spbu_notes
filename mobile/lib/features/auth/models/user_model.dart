/// Model data pengguna yang diterima dari backend.
class UserModel {
  final int id;
  final String username;
  final String namaLengkap;
  final String? jenisKelamin;
  final String? kotaAsal;
  final String? nomorHp;
  final String email;
  final String role; // 'karyawan' atau 'admin_manager'

  UserModel({
    required this.id,
    required this.username,
    required this.namaLengkap,
    this.jenisKelamin,
    this.kotaAsal,
    this.nomorHp,
    required this.email,
    required this.role,
  });

  bool get isAdmin => role == 'admin_manager';
  bool get isKaryawan => role == 'karyawan';

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] as int,
      username: json['username'] as String? ?? '',
      namaLengkap: json['nama_lengkap'] as String? ?? '',
      jenisKelamin: json['jenis_kelamin'] as String?,
      kotaAsal: json['kota_asal'] as String?,
      nomorHp: json['nomor_hp'] as String?,
      email: json['email'] as String? ?? '',
      role: json['role'] as String? ?? 'karyawan',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'username': username,
      'nama_lengkap': namaLengkap,
      'jenis_kelamin': jenisKelamin,
      'kota_asal': kotaAsal,
      'nomor_hp': nomorHp,
      'email': email,
      'role': role,
    };
  }
}
