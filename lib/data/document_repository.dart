import 'dart:io';
import '../core/bridge/arch_scan_bridge.dart';
import '../models/document_model.dart';
import '../services/document_storage.dart';
import '../services/docx_exporter.dart';

/// Data-layer repository abstracting local document storage, native PDF/image
/// processing via [ArchScanBridge], and Word (.docx) export.
class DocumentRepository {
  static final DocumentRepository instance = DocumentRepository();

  final DocumentStorageService _storage;
  final ArchScanBridge _bridge;

  DocumentRepository({
    DocumentStorageService? storage,
    ArchScanBridge? bridge,
  })  : _storage = storage ?? DocumentStorageService.instance,
        _bridge = bridge ?? ArchScanBridge.instance;

  Future<Directory> get appDirectory => _storage.appDirectory;

  Future<List<ScanDocument>> loadDocuments() => _storage.loadDocuments();

  Future<void> saveDocument(ScanDocument doc) => _storage.saveDocument(doc);

  Future<void> deleteDocument(String id) => _storage.deleteDocument(id);

  Future<List<DocFolder>> loadFolders() => _storage.loadFolders();

  Future<void> saveFolder(DocFolder folder) => _storage.saveFolder(folder);

  Future<void> deleteFolder(String folderId) => _storage.deleteFolder(folderId);

  Future<void> moveDocumentToFolder(String docId, String? folderId) =>
      _storage.moveDocumentToFolder(docId, folderId);

  String hashPin(String pin) => DocumentStorageService.hashPin(pin);

  Future<String?> generatePdf(
    ScanDocument doc, {
    PdfSettings? settings,
  }) =>
      _storage.generatePdfForDocument(doc, settings: settings);

  Future<String?> stitchLongImage(ScanDocument doc) =>
      _storage.stitchDocumentToLongImage(doc);

  Future<String> exportDocx({
    required String outputPath,
    required String title,
    required List<DocxPageContent> pages,
  }) =>
      DocxExporter.exportToDocx(
        outputPath: outputPath,
        title: title,
        pages: pages,
      );

  bool generateConfiguredPdf({
    required List<PageSpecData> pages,
    required PdfSettings settings,
    required String outputPdfPath,
  }) =>
      _bridge.generateConfiguredPdf(
        pages: pages,
        settings: settings,
        outputPdfPath: outputPdfPath,
      );

  bool generateSearchablePdf({
    required List<PageSpecData> pages,
    required String outputPdfPath,
  }) =>
      _bridge.generateSearchablePdf(
        pages: pages,
        outputPdfPath: outputPdfPath,
      );

  bool processPage({
    required String inputPath,
    required String outputPath,
    required List<Point2D> corners,
    required ScanFilter filter,
    required int rotationDegrees,
  }) =>
      _bridge.processPage(
        inputPath: inputPath,
        outputPath: outputPath,
        corners: corners,
        filter: filter,
        rotationDegrees: rotationDegrees,
      );

  bool compositeOverlay({
    required String basePath,
    required String overlayPath,
    required String outputPath,
    required double normX,
    required double normY,
    required double scale,
  }) =>
      _bridge.compositeOverlay(
        basePath: basePath,
        overlayPath: overlayPath,
        outputPath: outputPath,
        normX: normX,
        normY: normY,
        scale: scale,
      );
}
