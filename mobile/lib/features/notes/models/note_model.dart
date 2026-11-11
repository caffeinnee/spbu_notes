/// Model data Catatan Operasional sesuai tabel notes di SPEC.md.
class NoteModel {
  final int id;
  final int userId;
  final String judul;
  final String? isi; // Bernilai null jika catatan terkunci PIN pada daftar reguler
  final bool isPinLocked;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? creatorName; // Khusus endpoint Monitoring: nama_lengkap pembuat
  final String? creatorUsername; // Khusus endpoint Monitoring: username pembuat

  NoteModel({
    required this.id,
    required this.userId,
    required this.judul,
    this.isi,
    required this.isPinLocked,
    required this.createdAt,
    required this.updatedAt,
    this.creatorName,
    this.creatorUsername,
  });

  /// Format tanggal abu sesuai spesifikasi: dd-MM-yyyy HH:mm
  String get formattedDate {
    final local = createdAt.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    final y = local.year.toString();
    final h = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$d-$m-$y $h:$min';
  }

  factory NoteModel.fromJson(Map<String, dynamic> json) {
    return NoteModel(
      id: json['id'] as int,
      userId: json['user_id'] as int? ?? 0,
      judul: json['judul'] as String? ?? '',
      isi: json['isi'] as String?,
      isPinLocked: (json['is_pin_locked'] == true ||
          json['is_pin_locked'] == 1 ||
          json['is_pin_locked'] == '1'),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      creatorName: json['user'] is Map ? json['user']['nama_lengkap'] as String? : null,
      creatorUsername: json['user'] is Map ? json['user']['username'] as String? : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'judul': judul,
      'isi': isi,
      'is_pin_locked': isPinLocked,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      if (creatorName != null) 'creator_name': creatorName,
      if (creatorUsername != null) 'creator_username': creatorUsername,
    };
  }

  NoteModel copyWith({
    int? id,
    int? userId,
    String? judul,
    String? isi,
    bool? isPinLocked,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? creatorName,
    String? creatorUsername,
  }) {
    return NoteModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      judul: judul ?? this.judul,
      isi: isi ?? this.isi,
      isPinLocked: isPinLocked ?? this.isPinLocked,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      creatorName: creatorName ?? this.creatorName,
      creatorUsername: creatorUsername ?? this.creatorUsername,
    );
  }
}

/// Struktur data pembungkus respons paginasi dari Laravel.
class PaginatedNotes {
  final int currentPage;
  final int lastPage;
  final int total;
  final List<NoteModel> notes;

  PaginatedNotes({
    required this.currentPage,
    required this.lastPage,
    required this.total,
    required this.notes,
  });

  bool get hasMore => currentPage < lastPage;

  factory PaginatedNotes.fromJson(Map<String, dynamic> json) {
    final rawList = json['data'] as List<dynamic>? ?? [];
    final notes = rawList
        .map((item) => NoteModel.fromJson(item as Map<String, dynamic>))
        .toList();

    return PaginatedNotes(
      currentPage: json['current_page'] as int? ?? 1,
      lastPage: json['last_page'] as int? ?? 1,
      total: json['total'] as int? ?? 0,
      notes: notes,
    );
  }
}
