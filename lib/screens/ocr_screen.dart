import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import '../core/theme/arch_theme.dart';
import '../features/ocr/viewmodel/ocr_viewmodel.dart';
import '../features/ocr/widgets/ocr_table_view.dart';

class OcrScreen extends StatefulWidget {
  final String? initialImagePath;
  final List<String>? batchImagePaths;
  final String? batchTitle;

  const OcrScreen({
    super.key,
    this.initialImagePath,
    this.batchImagePaths,
    this.batchTitle,
  });

  @override
  State<OcrScreen> createState() => _OcrScreenState();
}

class _OcrScreenState extends State<OcrScreen> {
  final OcrViewModel _viewModel = OcrViewModel();
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _textCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _viewModel.addListener(_syncController);
    final batch = widget.batchImagePaths;
    if (batch != null && batch.length > 1) {
      _viewModel.runBatchOcr(batch);
    } else if (batch != null && batch.length == 1) {
      _viewModel.runSingleOcr(batch.first);
    } else if (widget.initialImagePath != null) {
      _viewModel.runSingleOcr(widget.initialImagePath!);
    }
  }

  void _syncController() {
    if (_textCtrl.text != _viewModel.extractedText) {
      _textCtrl.text = _viewModel.extractedText;
    }
  }

  @override
  void dispose() {
    _viewModel.removeListener(_syncController);
    _viewModel.dispose();
    _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final picked = await _picker.pickImage(source: source);
    if (picked != null) {
      _viewModel.runSingleOcr(picked.path);
    }
  }

  void _copyToClipboard() {
    if (_textCtrl.text.isEmpty) return;
    Clipboard.setData(ClipboardData(text: _textCtrl.text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Teks disalin ke clipboard')),
    );
  }

  Future<void> _copyAsTsv() async {
    if (_viewModel.tableData.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: _viewModel.buildTsvString()));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tabel disalin! Siap ditempel (Paste) ke Excel / Sheets.'),
        ),
      );
    }
  }

  Future<void> _exportAsCsv() async {
    if (_viewModel.tableData.isEmpty) return;
    try {
      final outPath = await _viewModel.exportCsvFile();
      if (mounted) {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(outPath)],
            text: 'Tabel Hasil OCR dari ArchScan (.csv)',
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengekspor CSV: $e')),
        );
      }
    }
  }

  Future<void> _exportAsDocx() async {
    _viewModel.updateText(_textCtrl.text.trim());
    if (_viewModel.extractedText.isEmpty) return;
    try {
      final outPath = await _viewModel.exportDocxFile(
        title: widget.batchTitle ?? 'Hasil OCR ArchScan',
      );
      if (mounted) {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(outPath)],
            text: 'Dokumen Word (.docx) dari ArchScan',
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal ekspor Word: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Ekstraksi Teks & Tabel (OCR)'),
            actions: [
              IconButton(
                icon: const Icon(Icons.copy),
                tooltip: 'Salin Teks',
                onPressed: _copyToClipboard,
              ),
              IconButton(
                icon: const Icon(Icons.share),
                tooltip: 'Bagikan Teks',
                onPressed: () {
                  if (_textCtrl.text.isNotEmpty) {
                    SharePlus.instance.share(
                      ShareParams(
                        text: _textCtrl.text,
                        subject: 'Hasil OCR ArchScan',
                      ),
                    );
                  }
                },
              ),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    if (_viewModel.imagePath != null)
                      Container(
                        width: 80,
                        height: 100,
                        margin: const EdgeInsets.only(right: 16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: theme.dividerColor),
                          image: DecorationImage(
                            image: FileImage(File(_viewModel.imagePath!)),
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ElevatedButton.icon(
                            onPressed: () => _pickImage(ImageSource.camera),
                            icon: const Icon(Icons.camera_alt_outlined),
                            label: const Text('Ambil Foto OCR'),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () => _pickImage(ImageSource.gallery),
                            icon: const Icon(Icons.photo_library_outlined),
                            label: const Text('Pilih dari Galeri'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: SegmentedButton<OcrDisplayMode>(
                  segments: const [
                    ButtonSegment(
                      value: OcrDisplayMode.text,
                      icon: Icon(Icons.description_outlined),
                      label: Text('Teks Biasa'),
                    ),
                    ButtonSegment(
                      value: OcrDisplayMode.table,
                      icon: Icon(Icons.grid_on),
                      label: Text('Tabel ke Excel'),
                    ),
                  ],
                  selected: {_viewModel.displayMode},
                  onSelectionChanged: (val) =>
                      _viewModel.setDisplayMode(val.first),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: theme.dividerColor),
                  ),
                  child: _viewModel.isProcessing
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              CircularProgressIndicator(
                                  color: theme.colorScheme.primary),
                              const SizedBox(height: 12),
                              Text(
                                _viewModel.batchTotal > 1
                                    ? 'Memproses Batch OCR: Halaman ${_viewModel.batchCurrent} / ${_viewModel.batchTotal}...'
                                    : 'Memindai struktur teks & tabel...',
                                style: const TextStyle(
                                    color: ArchTheme.textSecondary),
                              ),
                            ],
                          ),
                        )
                      : _viewModel.displayMode == OcrDisplayMode.text
                          ? Column(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _textCtrl,
                                    maxLines: null,
                                    expands: true,
                                    onChanged: _viewModel.updateText,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 13,
                                      color: isDark
                                          ? ArchTheme.darkTextPrimary
                                          : ArchTheme.lightTextPrimary,
                                    ),
                                    decoration: const InputDecoration(
                                      hintText:
                                          'Teks hasil OCR akan muncul di sini...',
                                      border: InputBorder.none,
                                    ),
                                  ),
                                ),
                                if (_textCtrl.text.trim().isNotEmpty) ...[
                                  const Divider(height: 12),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      ElevatedButton.icon(
                                        onPressed: _exportAsDocx,
                                        icon: const Icon(
                                            Icons.description_outlined,
                                            size: 16),
                                        label: const Text('Ekspor Word (.docx)',
                                            style: TextStyle(fontSize: 12)),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            )
                          : OcrTableView(
                              viewModel: _viewModel,
                              onCopyTsv: _copyAsTsv,
                              onExportCsv: _exportAsCsv,
                            ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
