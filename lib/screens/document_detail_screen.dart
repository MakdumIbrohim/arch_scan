import 'dart:io';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../core/theme/arch_theme.dart';
import '../features/document_detail/viewmodel/document_detail_viewmodel.dart';
import '../features/document_detail/widgets/pdf_export_sheet.dart';
import '../models/document_model.dart';
import '../widgets/signature_pad.dart';
import 'camera_scan_screen.dart';
import 'crop_screen.dart';
import 'erase_screen.dart';
import 'ocr_screen.dart';

class DocumentDetailScreen extends StatefulWidget {
  final String documentId;

  const DocumentDetailScreen({super.key, required this.documentId});

  @override
  State<DocumentDetailScreen> createState() => _DocumentDetailScreenState();
}

class _DocumentDetailScreenState extends State<DocumentDetailScreen> {
  late final DocumentDetailViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = DocumentDetailViewModel(documentId: widget.documentId);
    _viewModel.loadDocument();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _deletePage(int index) async {
    final doc = _viewModel.document;
    if (doc == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        title: const Text('Hapus Halaman?'),
        content: Text(
          doc.pages.length <= 1
              ? 'Menghapus halaman terakhir akan menghapus seluruh dokumen ini.'
              : 'Hapus halaman ${index + 1} dari dokumen ini?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child:
                const Text('Hapus', style: TextStyle(color: ArchTheme.danger)),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    final wasLast = doc.pages.length <= 1;
    await _viewModel.deletePage(index);
    if (wasLast && mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _renameDocument() async {
    final doc = _viewModel.document;
    if (doc == null) return;

    final ctrl = TextEditingController(text: doc.title);
    final newTitle = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        title: const Text('Ubah Nama Dokumen'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Masukkan judul dokumen'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (newTitle != null && newTitle.trim().isNotEmpty) {
      await _viewModel.renameDocument(newTitle);
    }
  }

  Future<void> _exportPdf() async {
    final config = await showPdfExportSheet(context);
    if (config == null || !mounted) return;

    final pdfPath = await _viewModel.exportPdf(config);
    if (!mounted) return;

    if (pdfPath != null) {
      final bytes =
          File(pdfPath).existsSync() ? File(pdfPath).lengthSync() : 0;
      final sizeLabel = bytes >= 1024 * 1024
          ? '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB'
          : '${(bytes / 1024).toStringAsFixed(1)} KB';

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Theme.of(context).colorScheme.surface,
          title: Row(
            children: [
              Icon(Icons.picture_as_pdf,
                  color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 8),
              const Text('PDF Berhasil Dibuat'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  'Format: ${config.paperSize.code.toUpperCase()} • ${config.quality.code.toUpperCase()} ($sizeLabel)'),
              const SizedBox(height: 8),
              SelectableText(
                pdfPath,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontFamily: 'monospace',
                  fontSize: 12,
                ),
              ),
            ],
          ),
          actions: [
            TextButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _shareDocument();
              },
              icon: Icon(Icons.share,
                  color: Theme.of(context).colorScheme.primary),
              label: const Text('Bagikan'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Selesai'),
            ),
          ],
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal membuat berkas PDF')),
      );
    }
  }

  Future<void> _shareDocument() async {
    final pdfPath = await _viewModel.ensureShareablePdf();
    final doc = _viewModel.document;
    if (pdfPath != null && doc != null && mounted) {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(pdfPath)],
          text: 'Shared PDF: ${doc.title}',
        ),
      );
    }
  }

  Future<void> _exportLongImage() async {
    final imgPath = await _viewModel.exportLongImage();
    final doc = _viewModel.document;
    if (imgPath != null && doc != null && mounted) {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(imgPath)],
          text: '${doc.title} (Gambar Panjang)',
        ),
      );
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal membuat gambar panjang')),
      );
    }
  }

  Future<void> _exportDocx() async {
    final doc = _viewModel.document;
    if (doc == null) return;
    try {
      final outPath = await _viewModel.exportDocx();
      if (outPath != null && mounted) {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(outPath)],
            text: '${doc.title} (Word .docx)',
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal ekspor Word (.docx): $e')),
        );
      }
    }
  }

  Future<void> _splitPagesPdf() async {
    final doc = _viewModel.document;
    if (doc == null || doc.pages.isEmpty) return;

    final selectedIndices = <int>{0};
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Split / Pilih Halaman PDF'),
          content: SizedBox(
            width: 340,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: doc.pages.length,
              itemBuilder: (ctx, idx) {
                return CheckboxListTile(
                  value: selectedIndices.contains(idx),
                  title: Text('Halaman ${idx + 1}'),
                  onChanged: (v) {
                    setDlgState(() {
                      if (v == true) {
                        selectedIndices.add(idx);
                      } else {
                        selectedIndices.remove(idx);
                      }
                    });
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: selectedIndices.isEmpty
                  ? null
                  : () => Navigator.pop(ctx, true),
              child: Text('Ekspor (${selectedIndices.length} Hal.)'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;
    final sorted = selectedIndices.toList()..sort();
    final outPath = await _viewModel.splitPagesPdf(sorted);
    if (!mounted) return;

    if (outPath != null) {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(outPath)],
          text:
              '${doc.title} (Halaman ${sorted.map((i) => i + 1).join(", ")})',
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal memisahkan halaman PDF')),
      );
    }
  }

  void _extractText() {
    final doc = _viewModel.document;
    if (doc == null || doc.pages.isEmpty) return;
    final paths = doc.pages.map((p) => p.processedImagePath).toList();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OcrScreen(
          initialImagePath: paths.first,
          batchImagePaths: paths.length > 1 ? paths : null,
          batchTitle: doc.title,
        ),
      ),
    );
  }

  Future<void> _exportAllPagesAsImages() async {
    final doc = _viewModel.document;
    if (doc == null || doc.pages.isEmpty) return;
    final files = doc.pages.map((p) => XFile(p.processedImagePath)).toList();
    await SharePlus.instance.share(
      ShareParams(files: files, text: 'Halaman Dokumen: ${doc.title}'),
    );
  }

  Future<void> _signPage(ScanPage page) async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SignaturePadModal(
        onSignatureSaved: (sigPath) async {
          final success = await _viewModel.signPage(page, sigPath);
          if (success && mounted) {
            imageCache.clear();
            imageCache.clearLiveImages();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Tanda tangan berhasil dibubuhkan ke halaman!'),
              ),
            );
          }
        },
      ),
    );
  }

  void _showPageActionSheet(ScanPage page, int index) {
    final doc = _viewModel.document!;
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  children: [
                    Text(
                      'Halaman ${index + 1}',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const Spacer(),
                    Text(
                      '${page.filter.label} • ${page.rotationDegrees}°',
                      style: const TextStyle(
                          fontSize: 12, color: ArchTheme.textSecondary),
                    ),
                  ],
                ),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.crop_rotate, color: ArchTheme.blue),
                title: const Text('Potong Ulang & Filter'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CropScreen(
                        imagePath: page.rawImagePath,
                        documentId: doc.id,
                        pageId: page.id,
                      ),
                    ),
                  );
                  _viewModel.loadDocument();
                },
              ),
              ListTile(
                leading: const Icon(Icons.auto_fix_high, color: ArchTheme.teal),
                title: const Text('Hapus Coretan / Noda (Magic Eraser)'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final res = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) =>
                          EraseScreen(imagePath: page.processedImagePath),
                    ),
                  );
                  if (res == true && mounted) {
                    imageCache.clear();
                    imageCache.clearLiveImages();
                    _viewModel.loadDocument();
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.edit_document,
                    color: Color(0xFF10B981)),
                title: const Text('Bubuhkan Tanda Tangan'),
                onTap: () {
                  Navigator.pop(ctx);
                  _signPage(page);
                },
              ),
              ListTile(
                leading: const Icon(Icons.text_fields, color: ArchTheme.amber),
                title: const Text('Ekstrak Teks / Tabel (OCR)'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          OcrScreen(initialImagePath: page.processedImagePath),
                    ),
                  );
                },
              ),
              ListTile(
                leading:
                    const Icon(Icons.delete_outline, color: ArchTheme.danger),
                title: const Text('Hapus Halaman',
                    style: TextStyle(color: ArchTheme.danger)),
                onTap: () {
                  Navigator.pop(ctx);
                  _deletePage(index);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        if (_viewModel.isLoading) {
          return Scaffold(
            body: Center(
              child:
                  CircularProgressIndicator(color: theme.colorScheme.primary),
            ),
          );
        }

        final doc = _viewModel.document;
        if (doc == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Dokumen Tidak Ditemukan')),
            body: const Center(child: Text('Dokumen ini telah dihapus')),
          );
        }

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            title: GestureDetector(
              onTap: _renameDocument,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      doc.title,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.edit,
                      size: 14, color: ArchTheme.textSecondary),
                ],
              ),
            ),
            actions: [
              IconButton(
                icon: Icon(
                  _viewModel.isGridView
                      ? Icons.view_list_outlined
                      : Icons.grid_view_outlined,
                  size: 22,
                ),
                tooltip:
                    _viewModel.isGridView ? 'Mode Daftar' : 'Mode Kotak (Grid)',
                onPressed: _viewModel.toggleGridView,
              ),
              IconButton(
                onPressed: _viewModel.isGenerating ? null : _shareDocument,
                icon: const Icon(Icons.share_outlined, size: 22),
                tooltip: 'Bagikan',
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, size: 22),
                onSelected: (val) {
                  if (val == 'pdf') _exportPdf();
                  if (val == 'docx') _exportDocx();
                  if (val == 'split_pdf') _splitPagesPdf();
                  if (val == 'long_img') _exportLongImage();
                  if (val == 'ocr') _extractText();
                  if (val == 'images') _exportAllPagesAsImages();
                },
                itemBuilder: (ctx) => const [
                  PopupMenuItem(
                    value: 'pdf',
                    child: Row(children: [
                      Icon(Icons.picture_as_pdf_outlined, size: 18),
                      SizedBox(width: 10),
                      Text('Ekspor Berkas PDF'),
                    ]),
                  ),
                  PopupMenuItem(
                    value: 'docx',
                    child: Row(children: [
                      Icon(Icons.description_outlined, size: 18),
                      SizedBox(width: 10),
                      Text('Ekspor ke Word (.docx)'),
                    ]),
                  ),
                  PopupMenuItem(
                    value: 'split_pdf',
                    child: Row(children: [
                      Icon(Icons.call_split_outlined, size: 18),
                      SizedBox(width: 10),
                      Text('Split / Pilih Halaman PDF'),
                    ]),
                  ),
                  PopupMenuItem(
                    value: 'long_img',
                    child: Row(children: [
                      Icon(Icons.view_agenda_outlined, size: 18),
                      SizedBox(width: 10),
                      Text('Jadikan Gambar Panjang'),
                    ]),
                  ),
                  PopupMenuItem(
                    value: 'ocr',
                    child: Row(children: [
                      Icon(Icons.text_fields_outlined, size: 18),
                      SizedBox(width: 10),
                      Text('Lapisan Teks OCR'),
                    ]),
                  ),
                  PopupMenuItem(
                    value: 'images',
                    child: Row(children: [
                      Icon(Icons.photo_library_outlined, size: 18),
                      SizedBox(width: 10),
                      Text('Bagikan Gambar Halaman'),
                    ]),
                  ),
                ],
              ),
            ],
          ),
          body: _viewModel.isGridView
              ? _buildGridView(doc)
              : _buildListView(doc),
          bottomNavigationBar: Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border:
                  Border(top: BorderSide(color: theme.dividerColor, width: 0.8)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildBottomAction(
                  icon: Icons.camera_alt_outlined,
                  label: 'Tambah',
                  color: theme.colorScheme.primary,
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CameraScanScreen(documentId: doc.id),
                      ),
                    );
                    _viewModel.loadDocument();
                  },
                ),
                _buildBottomAction(
                  icon: Icons.picture_as_pdf,
                  label: 'PDF',
                  color: const Color(0xFFEF4444),
                  onTap: _exportPdf,
                ),
                _buildBottomAction(
                  icon: Icons.share,
                  label: 'Bagikan',
                  color: const Color(0xFF3B82F6),
                  onTap: _shareDocument,
                ),
                _buildBottomAction(
                  icon: Icons.sort,
                  label: 'Urutan',
                  color: const Color(0xFF10B981),
                  onTap: () {
                    if (_viewModel.isGridView) _viewModel.toggleGridView();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                            'Tahan dan geser ikon (≡) untuk mengubah urutan halaman'),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomAction({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 3),
            Text(label,
                style:
                    const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }

  Widget _buildGridView(ScanDocument doc) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 220,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
        childAspectRatio: 0.68,
      ),
      itemCount: doc.pages.length,
      itemBuilder: (context, index) {
        final page = doc.pages[index];
        return GestureDetector(
          onTap: () => _showPageActionSheet(page, index),
          child: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(14)),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.file(File(page.processedImagePath),
                            fit: BoxFit.cover),
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${index + 1}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        page.filter.label,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: ArchTheme.textSecondary,
                        ),
                      ),
                      const Icon(Icons.more_horiz,
                          size: 16, color: ArchTheme.textSecondary),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildListView(ScanDocument doc) {
    return ReorderableListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: doc.pages.length,
      onReorderItem: _viewModel.reorderPages,
      itemBuilder: (context, index) {
        final page = doc.pages[index];
        return Card(
          key: ValueKey(page.id),
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(
                File(page.processedImagePath),
                width: 48,
                height: 68,
                fit: BoxFit.cover,
              ),
            ),
            title: Text(
              'Halaman ${index + 1}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            subtitle: Text(
              '${page.filter.label} • ${page.rotationDegrees}°',
              style:
                  const TextStyle(color: ArchTheme.textSecondary, fontSize: 12),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  tooltip: 'Kelola Halaman',
                  onPressed: () => _showPageActionSheet(page, index),
                ),
                const Icon(Icons.drag_handle, color: ArchTheme.textSecondary),
              ],
            ),
          ),
        );
      },
    );
  }
}
