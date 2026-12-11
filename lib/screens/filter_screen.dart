import 'dart:io';
import 'package:flutter/material.dart';
import '../core/bridge/arch_scan_bridge.dart';
import '../core/theme/arch_theme.dart';
import '../features/filter/viewmodel/filter_viewmodel.dart';
import 'crop_screen.dart';
import 'document_detail_screen.dart';
import 'erase_screen.dart';

class FilterScreen extends StatefulWidget {
  final String rawImagePath;
  final List<Point2D> corners;
  final String? documentId;
  final String? pageId;

  const FilterScreen({
    super.key,
    required this.rawImagePath,
    required this.corners,
    this.documentId,
    this.pageId,
  });

  @override
  State<FilterScreen> createState() => _FilterScreenState();
}

class _FilterScreenState extends State<FilterScreen> {
  late final FilterViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = FilterViewModel(
      rawImagePath: widget.rawImagePath,
      initialCorners: widget.corners,
      initialFilter: ThemeService.instance.defaultFilter,
      documentId: widget.documentId,
      pageId: widget.pageId,
    );
    _viewModel.processPreview();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _adjustCrop() async {
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => CropScreen(
          imagePath: widget.rawImagePath,
          documentId: widget.documentId,
          pageId: widget.pageId,
        ),
      ),
    );
  }

  Future<void> _openEraser() async {
    final preview = _viewModel.previewPath;
    if (preview == null) return;
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => EraseScreen(imagePath: preview)),
    );
    if (result != null) {
      _viewModel.updatePreviewPath(result);
    }
  }

  Future<void> _savePage() async {
    final doc = await _viewModel.savePage();
    if (doc == null || !mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => DocumentDetailScreen(documentId: doc.id),
      ),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Sempurnakan Pindaian'),
            actions: [
              IconButton(
                icon: const Icon(Icons.crop),
                tooltip: 'Sesuaikan Potongan',
                onPressed: _adjustCrop,
              ),
              IconButton(
                icon: const Icon(Icons.rotate_right),
                tooltip: 'Putar 90°',
                onPressed: _viewModel.rotate90,
              ),
              IconButton(
                icon: const Icon(Icons.auto_fix_high),
                tooltip: 'Hapus Coretan / Noda',
                onPressed: _openEraser,
              ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: _viewModel.isProcessing
                      ? Center(
                          child: CircularProgressIndicator(
                              color: theme.colorScheme.primary),
                        )
                      : (_viewModel.previewPath != null
                          ? InteractiveViewer(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: Image.file(
                                  File(_viewModel.previewPath!),
                                  fit: BoxFit.contain,
                                ),
                              ),
                            )
                          : const Center(
                              child: Text('Gagal memuat pratinjau',
                                  style: TextStyle(color: Colors.white70)),
                            )),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  border: Border(
                    top: BorderSide(color: theme.dividerColor, width: 0.8),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: ScanFilter.values.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, idx) {
                          final filter = ScanFilter.values[idx];
                          final isSelected = _viewModel.selectedFilter == filter;
                          return ChoiceChip(
                            label: Text(filter.label),
                            selected: isSelected,
                            selectedColor: theme.colorScheme.primary,
                            labelStyle: TextStyle(
                              color: isSelected
                                  ? Colors.white
                                  : theme.colorScheme.onSurface,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              fontSize: 12,
                            ),
                            onSelected: (_) => _viewModel.selectFilter(filter),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _viewModel.isProcessing ? null : _savePage,
                          icon: const Icon(Icons.check),
                          label: const Text('Simpan Halaman'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
