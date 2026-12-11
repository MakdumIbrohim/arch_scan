import 'package:flutter_test/flutter_test.dart';
import 'package:arch_scan/core/bridge/arch_scan_bridge.dart';
import 'package:arch_scan/data/document_repository.dart';
import 'package:arch_scan/features/home/viewmodel/home_viewmodel.dart';
import 'package:arch_scan/models/document_model.dart';

class _InMemoryDocumentRepository extends DocumentRepository {
  final List<ScanDocument> _docs = [];
  final List<DocFolder> _folders = [];

  @override
  Future<List<ScanDocument>> loadDocuments() async => List.from(_docs);

  @override
  Future<void> saveDocument(ScanDocument doc) async {
    final idx = _docs.indexWhere((d) => d.id == doc.id);
    if (idx >= 0) {
      _docs[idx] = doc;
    } else {
      _docs.add(doc);
    }
  }

  @override
  Future<void> deleteDocument(String id) async {
    _docs.removeWhere((d) => d.id == id);
  }

  @override
  Future<List<DocFolder>> loadFolders() async => List.from(_folders);

  @override
  Future<void> saveFolder(DocFolder folder) async {
    final idx = _folders.indexWhere((f) => f.id == folder.id);
    if (idx >= 0) {
      _folders[idx] = folder;
    } else {
      _folders.add(folder);
    }
  }

  @override
  Future<void> deleteFolder(String folderId) async {
    _folders.removeWhere((f) => f.id == folderId);
    for (final d in _docs) {
      if (d.folderId == folderId) d.folderId = null;
    }
  }

  @override
  Future<void> moveDocumentToFolder(String docId, String? folderId) async {
    final idx = _docs.indexWhere((d) => d.id == docId);
    if (idx >= 0) {
      _docs[idx].folderId = folderId;
    }
  }
}

void main() {
  test('HomeViewModel filters OCR text and hides locked folder documents', () async {
    final repo = _InMemoryDocumentRepository();
    final now = DateTime.now();

    final publicDoc = ScanDocument(
      id: 'doc-1',
      title: 'Catatan Kuliah',
      createdAt: now,
      updatedAt: now,
      pages: [
        ScanPage(
          id: 'p1',
          rawImagePath: 'raw1.jpg',
          processedImagePath: 'proc1.jpg',
          corners: const [
            Point2D(0, 0),
            Point2D(1, 0),
            Point2D(1, 1),
            Point2D(0, 1),
          ],
          ocrItems: const [
            OcrItem(text: 'Algoritma Pemrograman Mobile Flutter', x: 0, y: 0),
          ],
        ),
      ],
    );

    final privateDoc = ScanDocument(
      id: 'doc-2',
      title: 'KTP Pribadi',
      createdAt: now,
      updatedAt: now,
      pages: const [],
    );

    await repo.saveDocument(publicDoc);
    await repo.saveDocument(privateDoc);

    final vm = HomeViewModel(repository: repo);
    await vm.createFolder(name: 'Privat', pin: '1234');
    final folderId = vm.folders.first.id;
    await vm.moveDocumentToFolder('doc-2', folderId);

    // Locked document should be hidden from visibleDocuments & search
    expect(vm.visibleDocuments.length, 1);
    expect(vm.visibleDocuments.first.id, 'doc-1');

    // Full-text OCR search should match 'Flutter' even though it's not in title
    vm.setSearchQuery('Flutter');
    expect(vm.filteredHomeDocuments.length, 1);
    expect(vm.filteredHomeDocuments.first.id, 'doc-1');
    expect(publicDoc.findOcrMatch('Flutter'), contains('Flutter'));

    // Wrong PIN fails, right PIN unlocks
    expect(vm.verifyAndUnlockFolder(vm.folders.first, '0000'), isFalse);
    expect(vm.verifyAndUnlockFolder(vm.folders.first, '1234'), isTrue);
    expect(vm.visibleDocuments.length, 2);
  });
}
