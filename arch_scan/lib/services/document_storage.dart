import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../core/bridge/arch_scan_bridge.dart';
import '../models/document_model.dart';

class DocumentStorageService {
  static final DocumentStorageService instance = DocumentStorageService._();
  DocumentStorageService._();

  Directory? _appDir;

  Future<Directory> get appDirectory async {
    if (_appDir != null) return _appDir!;
    try {
      _appDir = await getApplicationDocumentsDirectory();
    } catch (_) {
      // Fallback for desktop test environment
      final dir = Directory('.arch_scan_data');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      _appDir = dir;
    }
    return _appDir!;
  }

  Future<File> get _indexFile async {
    final dir = await appDirectory;
    return File('${dir.path}/documents.json');
  }

  Future<File> get _foldersFile async {
    final dir = await appDirectory;
    return File('${dir.path}/folders.json');
  }

  /// Deterministic salted FNV-1a 64-bit hash for offline folder PIN lock.
  static String hashPin(String pin) {
    final bytes = utf8.encode('arch_scan_pin_v1:$pin');
    var hash = 0xcbf29ce484222325;
    for (final b in bytes) {
      hash ^= b;
      hash = (hash * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
    }
    return hash.toRadixString(16).padLeft(16, '0');
  }

  Future<List<DocFolder>> loadFolders() async {
    try {
      final file = await _foldersFile;
      if (!await file.exists()) return [];
      final content = await file.readAsString();
      if (content.trim().isEmpty) return [];
      final List<dynamic> list = jsonDecode(content);
      return list
          .map((item) => DocFolder.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveFolder(DocFolder folder) async {
    final folders = await loadFolders();
    final idx = folders.indexWhere((f) => f.id == folder.id);
    if (idx >= 0) {
      folders[idx] = folder;
    } else {
      folders.add(folder);
    }
    final file = await _foldersFile;
    await file.writeAsString(jsonEncode(folders.map((f) => f.toJson()).toList()));
  }

  Future<void> deleteFolder(String folderId) async {
    final folders = await loadFolders();
    folders.removeWhere((f) => f.id == folderId);
    final file = await _foldersFile;
    await file.writeAsString(jsonEncode(folders.map((f) => f.toJson()).toList()));

    // Unassign documents that were inside this folder
    final docs = await loadDocuments();
    var changed = false;
    for (final doc in docs) {
      if (doc.folderId == folderId) {
        doc.folderId = null;
        changed = true;
      }
    }
    if (changed) {
      await _writeDocuments(docs);
    }
  }

  Future<void> moveDocumentToFolder(String docId, String? folderId) async {
    final docs = await loadDocuments();
    final idx = docs.indexWhere((d) => d.id == docId);
    if (idx >= 0) {
      docs[idx].folderId = folderId;
      docs[idx].updatedAt = DateTime.now();
      await _writeDocuments(docs);
    }
  }

  Future<List<ScanDocument>> loadDocuments() async {
    try {
      final file = await _indexFile;
      if (!await file.exists()) return [];

      final content = await file.readAsString();
      if (content.trim().isEmpty) return [];

      final List<dynamic> list = jsonDecode(content);
      final docs = list.map((item) => ScanDocument.fromJson(item as Map<String, dynamic>)).toList();
      // Sort newest first
      docs.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return docs;
    } catch (e) {
      // ignore: avoid_print
      print('Error loading documents: $e');
      return [];
    }
  }

  Future<void> saveDocument(ScanDocument doc) async {
    final docs = await loadDocuments();
    final idx = docs.indexWhere((d) => d.id == doc.id);
    if (idx >= 0) {
      docs[idx] = doc;
    } else {
      docs.insert(0, doc);
    }
    await _writeDocuments(docs);
  }

  Future<void> deleteDocument(String id) async {
    final docs = await loadDocuments();
    final toDelete = docs.where((d) => d.id == id).toList();
    for (final doc in toDelete) {
      // Delete page files
      for (final p in doc.pages) {
        try {
          final fRaw = File(p.rawImagePath);
          if (fRaw.existsSync()) fRaw.deleteSync();
          final fProc = File(p.processedImagePath);
          if (fProc.existsSync()) fProc.deleteSync();
        } catch (_) {}
      }
      if (doc.pdfPath != null) {
        try {
          final fPdf = File(doc.pdfPath!);
          if (fPdf.existsSync()) fPdf.deleteSync();
        } catch (_) {}
      }
    }

    docs.removeWhere((d) => d.id == id);
    await _writeDocuments(docs);
  }

  Future<void> _writeDocuments(List<ScanDocument> docs) async {
    final file = await _indexFile;
    final jsonString = jsonEncode(docs.map((d) => d.toJson()).toList());
    await file.writeAsString(jsonString);
  }

  Future<String?> generatePdfForDocument(
    ScanDocument doc, {
    PdfSettings? settings,
  }) async {
    if (doc.pages.isEmpty) return null;

    final dir = await appDirectory;
    final pdfDir = Directory('${dir.path}/pdfs');
    if (!await pdfDir.exists()) {
      await pdfDir.create(recursive: true);
    }

    final outPath = '${pdfDir.path}/${doc.id}.pdf';
    final pageSpecs = doc.pages
        .map((p) => PageSpecData(
              imagePath: p.processedImagePath,
              ocrItems: p.ocrItems,
            ))
        .toList();

    final pdfSettings = settings ?? const PdfSettings();
    final success = ArchScanBridge.instance.generateConfiguredPdf(
      pages: pageSpecs,
      settings: pdfSettings,
      outputPdfPath: outPath,
    );

    if (success) {
      doc.pdfPath = outPath;
      doc.updatedAt = DateTime.now();
      await saveDocument(doc);
      return outPath;
    }
    return null;
  }

  Future<String?> stitchDocumentToLongImage(ScanDocument doc) async {
    if (doc.pages.isEmpty) return null;
    final dir = await appDirectory;
    final imgDir = Directory('${dir.path}/stitched');
    if (!await imgDir.exists()) await imgDir.create(recursive: true);

    final outPath = '${imgDir.path}/${doc.id}_long.jpg';
    final imagePaths = doc.pages.map((p) => p.processedImagePath).toList();

    final success = ArchScanBridge.instance.stitchLongImage(
      imagePaths: imagePaths,
      outputPath: outPath,
    );
    return success ? outPath : null;
  }
}
