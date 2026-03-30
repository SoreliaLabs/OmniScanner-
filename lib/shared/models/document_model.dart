import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';

part 'document_model.g.dart';

@HiveType(typeId: 0)
class DocumentModel extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  String name;

  @HiveField(2)
  String pdfPath;

  @HiveField(3)
  List<DocumentPage> pages;

  @HiveField(4)
  DateTime createdAt;

  @HiveField(5)
  DateTime updatedAt;

  @HiveField(6)
  int fileSizeBytes;

  @HiveField(7)
  String? thumbnailPath;

  @HiveField(8)
  String? ocrText;

  @HiveField(9)
  bool isFavorite;

  @HiveField(10)
  String category;

  DocumentModel({
    String? id,
    required this.name,
    required this.pdfPath,
    required this.pages,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.fileSizeBytes = 0,
    this.thumbnailPath,
    this.ocrText,
    this.isFavorite = false,
    this.category = 'General',
  })  : id = id ?? const Uuid().v4(),
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  int get pageCount => pages.length;

  String get formattedSize {
    if (fileSizeBytes < 1024) return '${fileSizeBytes}B';
    if (fileSizeBytes < 1048576) {
      return '${(fileSizeBytes / 1024).toStringAsFixed(1)}KB';
    }
    return '${(fileSizeBytes / 1048576).toStringAsFixed(1)}MB';
  }

  DocumentModel copyWith({
    String? name,
    String? pdfPath,
    List<DocumentPage>? pages,
    DateTime? updatedAt,
    int? fileSizeBytes,
    String? thumbnailPath,
    String? ocrText,
    bool? isFavorite,
    String? category,
  }) {
    return DocumentModel(
      id: id,
      name: name ?? this.name,
      pdfPath: pdfPath ?? this.pdfPath,
      pages: pages ?? this.pages,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
      ocrText: ocrText ?? this.ocrText,
      isFavorite: isFavorite ?? this.isFavorite,
      category: category ?? this.category,
    );
  }
}

@HiveType(typeId: 1)
class DocumentPage extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  String imagePath;

  @HiveField(2)
  int rotation;

  @HiveField(3)
  String? ocrText;

  @HiveField(4)
  String filterApplied;

  DocumentPage({
    String? id,
    required this.imagePath,
    this.rotation = 0,
    this.ocrText,
    this.filterApplied = 'original',
  }) : id = id ?? const Uuid().v4();
}
