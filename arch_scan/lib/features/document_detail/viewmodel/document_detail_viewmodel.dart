import 'dart:io';
import 'package:flutter/foundation.dart';
import '../../../core/bridge/arch_scan_bridge.dart';
import '../../../core/theme/arch_theme.dart';
import '../../../data/document_repository.dart';
import '../../../models/document_model.dart';
import '../../../services/docx_exporter.dart';

/// Pure ViewModel for [DocumentDetailScreen] managing document pages,
/// reordering, renaming, and PDF/DOCX/LongImage exports.
class DocumentDetailViewModel extends ChangeNotifier {
  final String documentId;
  final DocumentRepository _repo;

  ScanDocument? _document;
  bool _isLoading = true;
  bool _isGenerating = false;
  bool _isGridView = false;

  DocumentDetailViewModel({
    required this.documentId,
    DocumentRepository? repository,
  }) : _repo = repository ?? DocumentRepository.instance;

  ScanDocument? get document => _document;
  bool get isLoading => _isLoading;
  bool get isGenerating => _isGenerating;
  bool get isGridView => _isGridView;

  void toggleGridView() {
    _isGridView = !_isGridView;
    notifyListeners();
  }

  Future<void> loadDocument() async {
    _isLoading = true;
    notifyListeners();
    final docs = await _repo.loadDocuments();
    _document = docs.where((d) => d.id == documentId).firstOrNull;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> deletePage(int index) async {
    if (_document == null) return;
    _document!.pages.removeAt(index);
    _document!.updatedAt = DateTime.now();
    if (_document!.pages.isEmpty) {
      await _repo.deleteDocument(_document!.id);
    } else {
      await _repo.saveDocument(_document!);
    }
    notifyListeners();
  }

  Future<void> reorderPages(int oldIndex, int newIndex) async {
    if (_document == null) return;
    final item = _document!.pages.removeAt(oldIndex);
    _document!.pages.insert(newIndex, item);
    _document!.updatedAt = DateTime.now();
    await _repo.saveDocument(_document!);
    notifyListeners();
  }

  Future<void> renameDocument(String newTitle) async {
    if (_document == null || newTitle.trim().isEmpty) return;
    _document!.title = newTitle.trim();
    _document!.updatedAt = DateTime.now();
    await _repo.saveDocument(_document!);
    notifyListeners();
  }

  Future<String?> exportPdf(PdfSettings settings) async {
    if (_document == null || _document!.pages.isEmpty) return null;
    _isGenerating = true;
    notifyListeners();
    final path = await _repo.generatePdf(_document!, settings: settings);
    _isGenerating = false;
    notifyListeners();
    return path;
  }

  Future<String?> ensureShareablePdf() async {
    if (_document == null || _document!.pages.isEmpty) return null;
    var pdfPath = _document!.pdfPath;
    if (pdfPath == null || !File(pdfPath).existsSync()) {
      _isGenerating = true;
      notifyListeners();
      pdfPath = await _repo.generatePdf(_document!);
      _isGenerating = false;
      notifyListeners();
    }
    return pdfPath;
  }

  Future<String?> exportDocx() async {
    if (_document == null || _document!.pages.isEmpty) return null;
    _isGenerating = true;
    notifyListeners();
    try {
      final dir = await _repo.appDirectory;
      final docxDir = Directory('${dir.path}/docx');
      if (!await docxDir.exists()) await docxDir.create(recursive: true);
      final outPath = '${docxDir.path}/${_document!.id}.docx';
      final pages = _document!.pages
          .map((p) => DocxPageContent(
                imagePath: p.processedImagePath,
                text: p.ocrItems.map((e) => e.text).join(' '),
              ))
          .toList();
      return await _repo.exportDocx(
        outputPath: outPath,
        title: _document!.title,
        pages: pages,
      );
    } finally {
      _isGenerating = false;
      notifyListeners();
    }
  }

  Future<String?> splitPagesPdf(List<int> sortedIndices) async {
    if (_document == null || sortedIndices.isEmpty) return null;
    _isGenerating = true;
    notifyListeners();
    try {
      final dir = await _repo.appDirectory;
      final pdfDir = Directory('${dir.path}/pdfs');
      if (!await pdfDir.exists()) await pdfDir.create(recursive: true);

      final pageSpecs = sortedIndices
          .map((idx) => _document!.pages[idx])
          .map((p) => PageSpecData(
                imagePath: p.processedImagePath,
                ocrItems: p.ocrItems,
              ))
          .toList();

      final outPath =
          '${pdfDir.path}/${_document!.id}_split_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final ok = _repo.generateConfiguredPdf(
        pages: pageSpecs,
        settings: PdfSettings(
          paperSize: ThemeService.instance.defaultPaperSize,
          quality: ThemeService.instance.defaultQuality,
        ),
        outputPdfPath: outPath,
      );
      return ok ? outPath : null;
    } finally {
      _isGenerating = false;
      notifyListeners();
    }
  }

  Future<String?> exportLongImage() async {
    if (_document == null || _document!.pages.isEmpty) return null;
    return _repo.stitchLongImage(_document!);
  }

  Future<bool> signPage(ScanPage page, String sigPath) async {
    if (_document == null) return false;
    final success = _repo.compositeOverlay(
      basePath: page.processedImagePath,
      overlayPath: sigPath,
      outputPath: page.processedImagePath,
      normX: 0.55,
      normY: 0.70,
      scale: 0.9,
    );
    if (success) {
      _document!.updatedAt = DateTime.now();
      await _repo.saveDocument(_document!);
      notifyListeners();
    }
    return success;
  }
}
