import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../core/bridge/arch_scan_bridge.dart';
import '../../../data/document_repository.dart';
import '../../../models/document_model.dart';

/// Pure ViewModel for [HomeScreen] managing documents, folders, PIN locks,
/// OCR search filtering, and batch actions without importing Flutter UI.
class HomeViewModel extends ChangeNotifier {
  static int _persistedTabIndex = 0;

  final DocumentRepository _repo;

  List<ScanDocument> _documents = [];
  List<DocFolder> _folders = [];
  final Set<String> _unlockedFolderIds = {};
  final Set<String> _selectedDocIds = {};

  bool _isLoading = true;
  bool _isGridView = false;
  String _searchQuery = '';
  String _selectedCategory = 'Semua';

  HomeViewModel({DocumentRepository? repository})
      : _repo = repository ?? DocumentRepository.instance;

  int get currentTabIndex => _persistedTabIndex;
  List<ScanDocument> get documents => _documents;
  List<DocFolder> get folders => _folders;
  Set<String> get unlockedFolderIds => _unlockedFolderIds;
  Set<String> get selectedDocIds => _selectedDocIds;
  bool get isLoading => _isLoading;
  bool get isGridView => _isGridView;
  String get searchQuery => _searchQuery;
  String get selectedCategory => _selectedCategory;

  bool isDocumentLocked(ScanDocument doc) {
    if (doc.folderId == null) return false;
    final folder = _folders.where((f) => f.id == doc.folderId).firstOrNull;
    if (folder == null || !folder.isLocked) return false;
    return !_unlockedFolderIds.contains(folder.id);
  }

  List<ScanDocument> get visibleDocuments =>
      _documents.where((d) => !isDocumentLocked(d)).toList();

  List<ScanDocument> get filteredHomeDocuments {
    final visible = visibleDocuments;
    if (_searchQuery.isEmpty) return visible;
    final q = _searchQuery.toLowerCase();
    return visible
        .where((d) =>
            d.title.toLowerCase().contains(q) ||
            d.findOcrMatch(_searchQuery) != null)
        .toList();
  }

  DocFolder? get activeFolder {
    if (!_selectedCategory.startsWith('folder:')) return null;
    final id = _selectedCategory.substring('folder:'.length);
    return _folders.where((f) => f.id == id).firstOrNull;
  }

  List<ScanDocument> get categoryDocuments {
    final isFolderSel = _selectedCategory.startsWith('folder:');
    final selectedFolderId =
        isFolderSel ? _selectedCategory.substring('folder:'.length) : null;

    return _documents.where((d) {
      if (_selectedCategory == 'Semua') {
        return !isDocumentLocked(d);
      } else if (_selectedCategory == 'Kartu ID') {
        return !isDocumentLocked(d) &&
            (d.title.toLowerCase().contains('id card') ||
                d.title.toLowerCase().contains('kartu'));
      } else if (selectedFolderId != null) {
        return d.folderId == selectedFolderId && !isDocumentLocked(d);
      }
      return !isDocumentLocked(d);
    }).toList();
  }

  void setTabIndex(int index) {
    _persistedTabIndex = index;
    notifyListeners();
  }

  void toggleGridView() {
    _isGridView = !_isGridView;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setSelectedCategory(String category) {
    _selectedCategory = category;
    notifyListeners();
  }

  void toggleDocSelection(String docId) {
    if (_selectedDocIds.contains(docId)) {
      _selectedDocIds.remove(docId);
    } else {
      _selectedDocIds.add(docId);
    }
    notifyListeners();
  }

  void clearSelection() {
    _selectedDocIds.clear();
    notifyListeners();
  }

  Future<void> refresh() async {
    _isLoading = true;
    notifyListeners();
    final docs = await _repo.loadDocuments();
    final folders = await _repo.loadFolders();
    _documents = docs;
    _folders = folders;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> createFolder({required String name, String? pin}) async {
    final hasPin = pin != null && pin.trim().isNotEmpty;
    final folder = DocFolder(
      id: const Uuid().v4(),
      name: name.trim(),
      pinHash: hasPin ? _repo.hashPin(pin.trim()) : null,
      createdAt: DateTime.now(),
    );
    await _repo.saveFolder(folder);
    await refresh();
  }

  Future<void> deleteFolder(String folderId) async {
    await _repo.deleteFolder(folderId);
    if (_selectedCategory == 'folder:$folderId') {
      _selectedCategory = 'Semua';
    }
    await refresh();
  }

  bool verifyAndUnlockFolder(DocFolder folder, String pin) {
    if (!folder.isLocked) return true;
    final hash = _repo.hashPin(pin.trim());
    if (hash == folder.pinHash) {
      _unlockedFolderIds.add(folder.id);
      notifyListeners();
      return true;
    }
    return false;
  }

  void lockFolder(String folderId) {
    _unlockedFolderIds.remove(folderId);
    if (_selectedCategory == 'folder:$folderId') {
      _selectedCategory = 'Semua';
    }
    notifyListeners();
  }

  Future<void> moveDocumentToFolder(String docId, String? folderId) async {
    await _repo.moveDocumentToFolder(docId, folderId);
    await refresh();
  }

  Future<void> batchDeleteSelected() async {
    for (final id in _selectedDocIds.toList()) {
      await _repo.deleteDocument(id);
    }
    _selectedDocIds.clear();
    await refresh();
  }

  Future<ScanDocument?> batchMergePdf() async {
    if (_selectedDocIds.isEmpty) return null;

    final selectedDocs =
        _documents.where((d) => _selectedDocIds.contains(d.id)).toList();
    final allPages = <ScanPage>[];
    for (final doc in selectedDocs) {
      allPages.addAll(doc.pages);
    }
    if (allPages.isEmpty) return null;

    final appDir = await _repo.appDirectory;
    final pdfDir = Directory('${appDir.path}/pdfs');
    if (!await pdfDir.exists()) await pdfDir.create(recursive: true);

    final mergedId = const Uuid().v4();
    final outPath = '${pdfDir.path}/merged_$mergedId.pdf';
    final pageSpecs = allPages
        .map((p) => PageSpecData(
              imagePath: p.processedImagePath,
              ocrItems: p.ocrItems,
            ))
        .toList();

    final success = _repo.generateSearchablePdf(
      pages: pageSpecs,
      outputPdfPath: outPath,
    );

    if (!success) return null;

    final now = DateTime.now();
    final mergedDoc = ScanDocument(
      id: mergedId,
      title:
          'Merged (${selectedDocs.length} Docs) ${DateFormat('MMM dd').format(now)}',
      createdAt: now,
      updatedAt: now,
      pages: allPages,
      pdfPath: outPath,
    );
    await _repo.saveDocument(mergedDoc);
    _selectedDocIds.clear();
    await refresh();
    return mergedDoc;
  }

  Future<List<String>> collectSelectedPdfPaths() async {
    final paths = <String>[];
    for (final id in _selectedDocIds) {
      final doc = _documents.firstWhere((d) => d.id == id);
      String? p = doc.pdfPath;
      if (p == null || !File(p).existsSync()) {
        p = await _repo.generatePdf(doc);
      }
      if (p != null) paths.add(p);
    }
    return paths;
  }

  Future<int> clearTemporaryCache() async {
    final appDir = await _repo.appDirectory;
    final tempDir = Directory('${appDir.path}/stitched');
    var count = 0;
    if (await tempDir.exists()) {
      for (final f in tempDir.listSync()) {
        try {
          f.deleteSync();
          count++;
        } catch (_) {}
      }
    }
    return count;
  }
}
