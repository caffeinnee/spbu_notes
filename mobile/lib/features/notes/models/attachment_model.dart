/// Model data Lampiran Catatan Operasional sesuai tabel attachments di SPEC.md.
class AttachmentModel {
  final int id;
  final int noteId;
  final String namaFile;
  final String pathFile;
  final String jenisFile; // 'foto' atau 'dokumen'
  final String mimeType;
  final int ukuranFile; // dalam byte
  final DateTime createdAt;
  final DateTime updatedAt;

  AttachmentModel({
    required this.id,
    required this.noteId,
    required this.namaFile,
    required this.pathFile,
    required this.jenisFile,
    required this.mimeType,
    required this.ukuranFile,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isPhoto => jenisFile == 'foto' || mimeType.startsWith('image/');
  bool get isDocument => !isPhoto;

  /// Format ukuran file manusiawi (KB / MB)
  String get formattedSize {
    if (ukuranFile < 1024) {
      return '$ukuranFile B';
    } else if (ukuranFile < 1024 * 1024) {
      return '${(ukuranFile / 1024).toStringAsFixed(1)} KB';
    } else {
      return '${(ukuranFile / (1024 * 1024)).toStringAsFixed(2)} MB';
    }
  }

  factory AttachmentModel.fromJson(Map<String, dynamic> json) {
    return AttachmentModel(
      id: json['id'] as int,
      noteId: json['note_id'] as int? ?? 0,
      namaFile: json['nama_file'] as String? ?? 'berkas',
      pathFile: json['path_file'] as String? ?? '',
      jenisFile: json['jenis_file'] as String? ?? 'dokumen',
      mimeType: json['mime_type'] as String? ?? 'application/octet-stream',
      ukuranFile: json['ukuran_file'] as int? ?? 0,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'note_id': noteId,
      'nama_file': namaFile,
      'path_file': pathFile,
      'jenis_file': jenisFile,
      'mime_type': mimeType,
      'ukuran_file': ukuranFile,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}
