import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../core/bridge/arch_scan_bridge.dart';
import '../../../data/document_repository.dart';
import '../../../models/document_model.dart';

/// Pure ViewModel for [FilterScreen] handling filter preview processing,
/// rotation, OCR extraction, and document persistence.
class FilterViewModel extends ChangeNotifier {
  final DocumentRepository _repo;
  final String rawImagePath;
  final String? documentId;
  final String? pageId;

  List<Point2D> _corners;
  ScanFilter _selectedFilter;
  int _rotation = 0;
  String? _previewPath;
  bool _isProcessing = false;

  FilterViewModel({
    required this.rawImagePath,
    required List<Point2D> initialCorners,
    required ScanFilter initialFilter,
    this.documentId,
    this.pageId,
    DocumentRepository? repository,
  })  : _corners = List.from(initialCorners),
        _selectedFilter = initialFilter,
        _repo = repository ?? DocumentRepository.instance;

  List<Point2D> get corners => _corners;
  ScanFilter get selectedFilter => _selectedFilter;
  int get rotation => _rotation;
  String? get previewPath => _previewPath;
  bool get isProcessing => _isProcessing;

  void selectFilter(ScanFilter filter) {
    _selectedFilter = filter;
    processPreview();
  }

  void rotate90() {
    _rotation = (_rotation + 90) % 360;
    processPreview();
  }

  void updateCorners(List<Point2D> newCorners) {
    _corners = List.from(newCorners);
    processPreview();
  }

  void updatePreviewPath(String path) {
    _previewPath = path;
    notifyListeners();
  }

  Future<void> processPreview() async {
    _isProcessing = true;
    notifyListeners();

    final appDir = await _repo.appDirectory;
    final tempDir = Directory('${appDir.path}/temp');
    if (!await tempDir.exists()) await tempDir.create(recursive: true);

    final outPath =
        '${tempDir.path}/preview_${DateTime.now().millisecondsSinceEpoch}.jpg';

    final success = _repo.processPage(
      inputPath: rawImagePath,
      outputPath: outPath,
      corners: _corners,
      filter: _selectedFilter,
      rotationDegrees: _rotation,
    );

    _previewPath = success ? outPath : rawImagePath;
    _isProcessing = false;
    notifyListeners();
  }

  Future<ScanDocument?> savePage() async {
    if (_previewPath == null) return null;
    _isProcessing = true;
    notifyListeners();

    final appDir = await _repo.appDirectory;
    final pagesDir = Directory('${appDir.path}/pages');
    if (!await pagesDir.exists()) await pagesDir.create(recursive: true);

    final resolvedPageId = pageId ?? const Uuid().v4();
    final finalPath = '${pagesDir.path}/page_$resolvedPageId.jpg';

    final srcFile = File(_previewPath ?? rawImagePath);
    if (await srcFile.exists()) {
      await srcFile.copy(finalPath);
    }

    final ocrItems = <OcrItem>[];
    try {
      final recognizer = TextRecognizer();
      final recognized =
          await recognizer.processImage(InputImage.fromFilePath(finalPath));
      await recognizer.close();

      for (final block in recognized.blocks) {
        for (final line in block.lines) {
          final text = line.text.trim();
          if (text.isNotEmpty) {
            final rect = line.boundingBox;
            ocrItems.add(OcrItem(
              text: text,
              x: rect.left,
              y: rect.top,
              fontSize: rect.height,
            ));
          }
        }
      }
    } catch (_) {}

    final scanPage = ScanPage(
      id: resolvedPageId,
      rawImagePath: rawImagePath,
      processedImagePath: finalPath,
      corners: _corners,
      filter: _selectedFilter,
      rotationDegrees: _rotation,
      ocrItems: ocrItems,
    );

    final now = DateTime.now();
    ScanDocument targetDoc;
    if (documentId != null) {
      final docs = await _repo.loadDocuments();
      final dIdx = docs.indexWhere((d) => d.id == documentId);
      if (dIdx >= 0) {
        targetDoc = docs[dIdx];
        final pIdx = targetDoc.pages.indexWhere((p) => p.id == resolvedPageId);
        if (pIdx >= 0) {
          targetDoc.pages[pIdx] = scanPage;
        } else {
          targetDoc.pages.add(scanPage);
        }
        targetDoc.updatedAt = now;
      } else {
        targetDoc = ScanDocument(
          id: documentId!,
          title: 'Scan ${DateFormat('MMM dd HH:mm').format(now)}',
          createdAt: now,
          updatedAt: now,
          pages: [scanPage],
        );
      }
    } else {
      targetDoc = ScanDocument(
        id: const Uuid().v4(),
        title: 'Scan ${DateFormat('MMM dd HH:mm').format(now)}',
        createdAt: now,
        updatedAt: now,
        pages: [scanPage],
      );
    }

    await _repo.saveDocument(targetDoc);
    _isProcessing = false;
    notifyListeners();
    return targetDoc;
  }
}
