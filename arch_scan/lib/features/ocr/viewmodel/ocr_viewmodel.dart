import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../../../data/document_repository.dart';
import '../../../services/docx_exporter.dart';

enum OcrDisplayMode { text, table }

/// Pure ViewModel for OCR extraction, 2D spatial table clustering,
/// and CSV/TSV/DOCX export without importing Flutter UI.
class OcrViewModel extends ChangeNotifier {
  final DocumentRepository _repo;
  final TextRecognizer _textRecognizer = TextRecognizer();

  String? _imagePath;
  bool _isProcessing = false;
  int _batchCurrent = 0;
  int _batchTotal = 0;
  String _extractedText = '';
  OcrDisplayMode _displayMode = OcrDisplayMode.text;
  List<List<String>> _tableData = [];

  OcrViewModel({DocumentRepository? repository})
      : _repo = repository ?? DocumentRepository.instance;

  String? get imagePath => _imagePath;
  bool get isProcessing => _isProcessing;
  int get batchCurrent => _batchCurrent;
  int get batchTotal => _batchTotal;
  String get extractedText => _extractedText;
  OcrDisplayMode get displayMode => _displayMode;
  List<List<String>> get tableData => _tableData;

  void setDisplayMode(OcrDisplayMode mode) {
    _displayMode = mode;
    notifyListeners();
  }

  void updateText(String value) {
    _extractedText = value;
  }

  void updateTableCell(int row, int col, String value) {
    if (row >= 0 &&
        row < _tableData.length &&
        col >= 0 &&
        col < _tableData[row].length) {
      _tableData[row][col] = value;
    }
  }

  Future<void> runSingleOcr(String path) async {
    _imagePath = path;
    _isProcessing = true;
    _batchCurrent = 0;
    _batchTotal = 1;
    notifyListeners();

    try {
      final inputImage = InputImage.fromFilePath(path);
      final recognizedText = await _textRecognizer.processImage(inputImage);
      final fullText = recognizedText.text.trim();
      final table = parseTabularStructure(recognizedText);

      if (fullText.isEmpty) {
        _extractedText = 'Tidak ada teks yang terdeteksi pada gambar ini.';
        _tableData = [];
      } else {
        _extractedText = fullText;
        _tableData = table;
      }
    } catch (e) {
      _extractedText = 'Gagal memproses OCR: $e';
      _tableData = [];
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }

  Future<void> runBatchOcr(List<String> paths) async {
    if (paths.isEmpty) return;
    _imagePath = paths.first;
    _isProcessing = true;
    _batchCurrent = 0;
    _batchTotal = paths.length;
    notifyListeners();

    final buffer = StringBuffer();
    final combinedTable = <List<String>>[];

    try {
      for (var i = 0; i < paths.length; i++) {
        _batchCurrent = i + 1;
        notifyListeners();

        final inputImage = InputImage.fromFilePath(paths[i]);
        final recognizedText = await _textRecognizer.processImage(inputImage);
        final pageText = recognizedText.text.trim();

        buffer.writeln('=== Halaman ${i + 1} ===');
        buffer.writeln(
            pageText.isEmpty ? '(Tidak ada teks terdeteksi)' : pageText);
        if (i < paths.length - 1) buffer.writeln();

        combinedTable.addAll(parseTabularStructure(recognizedText));
      }

      _extractedText = buffer.toString().trim();
      _tableData = combinedTable;
    } catch (e) {
      _extractedText = 'Gagal memproses Batch OCR: $e';
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }

  /// 2D spatial clustering of ML Kit [TextLine] bounding boxes into rows/columns.
  List<List<String>> parseTabularStructure(RecognizedText recognizedText) {
    final allLines = <TextLine>[];
    for (final block in recognizedText.blocks) {
      allLines.addAll(block.lines);
    }
    if (allLines.isEmpty) return [];

    allLines.sort((a, b) => a.boundingBox.top.compareTo(b.boundingBox.top));

    final rows = <List<TextLine>>[];
    for (final line in allLines) {
      var addedToRow = false;
      for (final row in rows) {
        final rowAvgTop =
            row.map((l) => l.boundingBox.top).reduce((a, b) => a + b) /
                row.length;
        final rowAvgHeight =
            row.map((l) => l.boundingBox.height).reduce((a, b) => a + b) /
                row.length;
        final diff = (line.boundingBox.top - rowAvgTop).abs();
        if (diff <= (rowAvgHeight * 0.75).clamp(12.0, 45.0)) {
          row.add(line);
          addedToRow = true;
          break;
        }
      }
      if (!addedToRow) rows.add([line]);
    }

    var maxCols = 0;
    final matrix = <List<String>>[];
    for (final row in rows) {
      row.sort((a, b) => a.boundingBox.left.compareTo(b.boundingBox.left));
      final cells = row.map((l) => l.text.trim()).toList();
      if (cells.length > maxCols) maxCols = cells.length;
      matrix.add(cells);
    }

    for (final row in matrix) {
      while (row.length < maxCols) {
        row.add('');
      }
    }
    return matrix;
  }

  String buildTsvString() =>
      _tableData.map((row) => row.join('\t')).join('\n');

  String buildCsvString() {
    return _tableData.map((row) {
      return row.map((cell) {
        final escaped = cell.replaceAll('"', '""');
        return '"$escaped"';
      }).join(',');
    }).join('\n');
  }

  Future<String> exportCsvFile() async {
    final dir = await _repo.appDirectory;
    final csvDir = Directory('${dir.path}/exports');
    if (!await csvDir.exists()) await csvDir.create(recursive: true);
    final outPath =
        '${csvDir.path}/table_${DateTime.now().millisecondsSinceEpoch}.csv';
    await File(outPath).writeAsString(buildCsvString());
    return outPath;
  }

  Future<String> exportDocxFile({required String title}) async {
    final dir = await _repo.appDirectory;
    final docxDir = Directory('${dir.path}/docx');
    if (!await docxDir.exists()) await docxDir.create(recursive: true);
    final outPath =
        '${docxDir.path}/ocr_${DateTime.now().millisecondsSinceEpoch}.docx';
    return _repo.exportDocx(
      outputPath: outPath,
      title: title,
      pages: [DocxPageContent(text: _extractedText)],
    );
  }

  @override
  void dispose() {
    _textRecognizer.close();
    super.dispose();
  }
}
