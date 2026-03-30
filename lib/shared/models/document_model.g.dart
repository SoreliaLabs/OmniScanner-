// GENERATED CODE - DO NOT MODIFY BY HAND
// This is a manual stub for DocumentModel Hive adapters.
// Run: flutter pub run build_runner build --delete-conflicting-outputs
// to regenerate properly.

part of 'document_model.dart';

class DocumentModelAdapter extends TypeAdapter<DocumentModel> {
  @override
  final int typeId = 0;

  @override
  DocumentModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return DocumentModel(
      id: fields[0] as String?,
      name: fields[1] as String,
      pdfPath: fields[2] as String,
      pages: (fields[3] as List).cast<DocumentPage>(),
      createdAt: fields[4] as DateTime?,
      updatedAt: fields[5] as DateTime?,
      fileSizeBytes: fields[6] as int,
      thumbnailPath: fields[7] as String?,
      ocrText: fields[8] as String?,
      isFavorite: fields[9] as bool,
      category: fields[10] as String,
    );
  }

  @override
  void write(BinaryWriter writer, DocumentModel obj) {
    writer
      ..writeByte(11)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.pdfPath)
      ..writeByte(3)
      ..write(obj.pages)
      ..writeByte(4)
      ..write(obj.createdAt)
      ..writeByte(5)
      ..write(obj.updatedAt)
      ..writeByte(6)
      ..write(obj.fileSizeBytes)
      ..writeByte(7)
      ..write(obj.thumbnailPath)
      ..writeByte(8)
      ..write(obj.ocrText)
      ..writeByte(9)
      ..write(obj.isFavorite)
      ..writeByte(10)
      ..write(obj.category);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DocumentModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;

  @override
  int get hashCode => typeId.hashCode;
}

class DocumentPageAdapter extends TypeAdapter<DocumentPage> {
  @override
  final int typeId = 1;

  @override
  DocumentPage read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return DocumentPage(
      id: fields[0] as String?,
      imagePath: fields[1] as String,
      rotation: fields[2] as int,
      ocrText: fields[3] as String?,
      filterApplied: fields[4] as String,
    );
  }

  @override
  void write(BinaryWriter writer, DocumentPage obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.imagePath)
      ..writeByte(2)
      ..write(obj.rotation)
      ..writeByte(3)
      ..write(obj.ocrText)
      ..writeByte(4)
      ..write(obj.filterApplied);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DocumentPageAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;

  @override
  int get hashCode => typeId.hashCode;
}
