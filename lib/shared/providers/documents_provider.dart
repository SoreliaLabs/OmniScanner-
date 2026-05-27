import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/document_model.dart';

final documentsBoxProvider = Provider<Box<DocumentModel>>((ref) {
  return Hive.box<DocumentModel>('documents');
});

final documentsProvider = StateNotifierProvider<DocumentsNotifier, List<DocumentModel>>((ref) {
  final box = ref.watch(documentsBoxProvider);
  return DocumentsNotifier(box);
});

final searchQueryProvider = StateProvider<String>((ref) => '');

final filteredDocumentsProvider = Provider<List<DocumentModel>>((ref) {
  final docs = ref.watch(documentsProvider);
  final query = ref.watch(searchQueryProvider).toLowerCase();
  if (query.isEmpty) return docs;
  return docs.where((d) {
    return d.name.toLowerCase().contains(query) ||
        (d.ocrText?.toLowerCase().contains(query) ?? false);
  }).toList();
});

class DocumentsNotifier extends StateNotifier<List<DocumentModel>> {
  final Box<DocumentModel> _box;

  DocumentsNotifier(this._box) : super(_box.values.toList().reversed.toList());

  void _refresh() {
    state = _box.values.toList().reversed.toList();
  }

  Future<void> addDocument(DocumentModel doc) async {
    await _box.put(doc.id, doc);
    _refresh();
  }

  Future<void> deleteDocument(String id) async {
    await _box.delete(id);
    _refresh();
  }

  Future<void> updateDocument(DocumentModel doc) async {
    await _box.put(doc.id, doc);
    _refresh();
  }

  Future<void> updateDocumentOcr(String id, String ocrText) async {
    final doc = _box.get(id);
    if (doc != null) {
      final updated = doc.copyWith(ocrText: ocrText);
      await _box.put(id, updated);
      _refresh();
    }
  }

  Future<void> toggleFavorite(String id) async {
    final doc = _box.get(id);
    if (doc != null) {
      final updated = doc.copyWith(isFavorite: !doc.isFavorite);
      await _box.put(id, updated);
      _refresh();
    }
  }
}
