import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/arch_theme.dart';
import '../../../models/document_model.dart';
import '../../../screens/camera_scan_screen.dart';
import '../../../screens/document_detail_screen.dart';
import '../../../screens/id_card_scan_screen.dart';
import '../../../screens/id_photo_screen.dart';
import '../../../screens/ocr_screen.dart';
import '../viewmodel/home_viewmodel.dart';

class HomeTabView extends StatelessWidget {
  final HomeViewModel viewModel;
  final VoidCallback onImportImages;
  final VoidCallback onImportFiles;
  final VoidCallback onOpenSignature;

  const HomeTabView({
    super.key,
    required this.viewModel,
    required this.onImportImages,
    required this.onImportFiles,
    required this.onOpenSignature,
  });

  @override
  Widget build(BuildContext context) {
    final filtered = viewModel.filteredHomeDocuments;

    return RefreshIndicator(
      color: ArchTheme.textPrimary,
      onRefresh: viewModel.refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 90),
        children: [
          // 1. Search Bar
          TextField(
            decoration: InputDecoration(
              hintText: 'Cari judul atau isi dokumen',
              hintStyle: TextStyle(
                color: Theme.of(context).brightness == Brightness.dark
                    ? ArchTheme.darkTextSecondary
                    : ArchTheme.lightTextSecondary,
                fontSize: 14,
              ),
              prefixIcon: Icon(
                Icons.search,
                color: Theme.of(context).brightness == Brightness.dark
                    ? ArchTheme.darkTextSecondary
                    : ArchTheme.lightTextSecondary,
                size: 20,
              ),
              filled: true,
              fillColor: Theme.of(context).colorScheme.surface,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: Theme.of(context).colorScheme.primary,
                  width: 1.5,
                ),
              ),
            ),
            onChanged: viewModel.setSearchQuery,
          ),
          const SizedBox(height: 16),

          // 2. Hero Card + Impor + 4 Quick Tools
          _buildHeroAndQuickActions(context),
          const SizedBox(height: 22),

          // 3. Section Header: "Terkini"
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Terkini',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.1,
                ),
              ),
              Text(
                '${filtered.length} dokumen',
                style: const TextStyle(
                    color: ArchTheme.textSecondary, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 4. Documents List or Empty State
          if (viewModel.isLoading)
            Padding(
              padding: const EdgeInsets.all(40.0),
              child: Center(
                child: CircularProgressIndicator(
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            )
          else if (filtered.isEmpty)
            _buildEmptyState(context)
          else if (viewModel.isGridView)
            _buildGridView(context, filtered)
          else
            _buildListView(context, filtered),
        ],
      ),
    );
  }

  Widget _buildHeroAndQuickActions(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final surface = Theme.of(context).colorScheme.surface;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final darkerPrimary = Color.lerp(primary, Colors.black, 0.2) ?? primary;

    final tools = [
      (
        icon: Icons.description_outlined,
        label: 'Alat PDF',
        onTap: () => viewModel.setTabIndex(2),
      ),
      (
        icon: Icons.badge_outlined,
        label: 'Kartu ID',
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const IdCardScanScreen()),
          );
          viewModel.refresh();
        },
      ),
      (
        icon: Icons.edit_outlined,
        label: 'Tanda tangan',
        onTap: onOpenSignature,
      ),
      (
        icon: Icons.qr_code_scanner,
        label: 'Scan QR',
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const CameraScanScreen(initialMode: 'Kode QR'),
            ),
          );
        },
      ),
    ];

    return Column(
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CameraScanScreen()),
              );
              viewModel.refresh();
            },
            child: Ink(
              height: 152,
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [primary, darkerPrimary],
                ),
              ),
              child: CustomPaint(
                painter: _ScannerCornerPainter(),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Scan dokumen',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Buka kamera',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _ActionPillButton(
                label: 'Impor foto',
                surface: surface,
                onSurface: onSurface,
                onTap: onImportImages,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ActionPillButton(
                label: 'Impor file',
                surface: surface,
                onSurface: onSurface,
                onTap: onImportFiles,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        _ExpandableQuickTools(
          tools: [
            ...tools,
            (
              icon: Icons.portrait_outlined,
              label: 'Pas Foto',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const IdPhotoScreen()),
                );
              },
            ),
            (
              icon: Icons.text_snippet_outlined,
              label: 'Ekstrak OCR',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const OcrScreen()),
                );
              },
            ),
            (
              icon: Icons.menu_book_outlined,
              label: 'Mode Buku',
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const CameraScanScreen(initialMode: 'Buku'),
                  ),
                );
                viewModel.refresh();
              },
            ),
            (
              icon: Icons.grid_view_outlined,
              label: 'Semua Alat',
              onTap: () => viewModel.setTabIndex(2),
            ),
          ],
          onSurface: onSurface,
        ),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subColor =
        isDark ? ArchTheme.darkTextSecondary : ArchTheme.lightTextSecondary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 24),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          const Text(
            'Belum ada dokumen',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Scan atau impor dokumen pertama Anda.\nHasilnya tersimpan di sini.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: subColor, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _buildListView(BuildContext context, List<ScanDocument> filtered) {
    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final doc = filtered[index];
        final isSelected = viewModel.selectedDocIds.contains(doc.id);
        final dateStr = DateFormat('dd/MM/yyyy HH:mm').format(doc.updatedAt);

        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () async {
              if (viewModel.selectedDocIds.isNotEmpty) {
                viewModel.toggleDocSelection(doc.id);
              } else {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => DocumentDetailScreen(documentId: doc.id),
                  ),
                );
                viewModel.refresh();
              }
            },
            onLongPress: () => viewModel.toggleDocSelection(doc.id),
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: doc.thumbnailPath.isNotEmpty
                        ? Image.file(
                            File(doc.thumbnailPath),
                            width: 48,
                            height: 64,
                            fit: BoxFit.cover,
                          )
                        : Container(
                            width: 48,
                            height: 64,
                            color: ArchTheme.surfaceMuted,
                            child: const Icon(Icons.description, size: 20),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          doc.title,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (viewModel.searchQuery.isNotEmpty &&
                            !doc.title
                                .toLowerCase()
                                .contains(viewModel.searchQuery.toLowerCase())) ...[
                          const SizedBox(height: 3),
                          Text(
                            'OCR: "${doc.findOcrMatch(viewModel.searchQuery) ?? ''}"',
                            style: TextStyle(
                              fontSize: 11,
                              color: Theme.of(context).colorScheme.primary,
                              fontStyle: FontStyle.italic,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Theme.of(context).brightness ==
                                        Brightness.dark
                                    ? ArchTheme.darkSurfaceMuted
                                    : ArchTheme.lightSurfaceMuted,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '${doc.pageCount} p.',
                                style: const TextStyle(
                                  color: ArchTheme.textSecondary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              dateStr,
                              style: const TextStyle(
                                color: ArchTheme.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Checkbox(
                    value: isSelected,
                    activeColor: Theme.of(context).colorScheme.primary,
                    onChanged: (_) => viewModel.toggleDocSelection(doc.id),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildGridView(BuildContext context, List<ScanDocument> filtered) {
    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 220,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.72,
      ),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final doc = filtered[index];
        final isSelected = viewModel.selectedDocIds.contains(doc.id);

        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () async {
              if (viewModel.selectedDocIds.isNotEmpty) {
                viewModel.toggleDocSelection(doc.id);
              } else {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => DocumentDetailScreen(documentId: doc.id),
                  ),
                );
                viewModel.refresh();
              }
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Container(
                        width: double.infinity,
                        color: ArchTheme.surfaceMuted,
                        child: doc.thumbnailPath.isNotEmpty
                            ? Image.file(File(doc.thumbnailPath),
                                fit: BoxFit.cover)
                            : const Icon(Icons.description,
                                color: ArchTheme.textSecondary),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(10.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            doc.title,
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${doc.pageCount} p.',
                            style: const TextStyle(
                                color: ArchTheme.textSecondary, fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Positioned(
                  top: 4,
                  right: 4,
                  child: Checkbox(
                    value: isSelected,
                    activeColor: Theme.of(context).colorScheme.primary,
                    checkColor: Colors.white,
                    side: const BorderSide(color: Colors.white70, width: 1.5),
                    onChanged: (_) => viewModel.toggleDocSelection(doc.id),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ExpandableQuickTools extends StatefulWidget {
  final List<({IconData icon, String label, VoidCallback onTap})> tools;
  final Color onSurface;

  const _ExpandableQuickTools({
    required this.tools,
    required this.onSurface,
  });

  @override
  State<_ExpandableQuickTools> createState() => _ExpandableQuickToolsState();
}

class _ExpandableQuickToolsState extends State<_ExpandableQuickTools> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final visibleTools = _expanded ? widget.tools : widget.tools.take(4).toList();
    final accent = Theme.of(context).colorScheme.primary;

    return Column(
      children: [
        GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          shrinkWrap: true,
          itemCount: visibleTools.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisExtent: 74,
            crossAxisSpacing: 4,
            mainAxisSpacing: 6,
          ),
          itemBuilder: (context, i) {
            final t = visibleTools[i];
            return InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: t.onTap,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(t.icon, size: 22, color: widget.onSurface),
                  const SizedBox(height: 8),
                  Text(
                    t.label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: widget.onSurface,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 4),
        InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _expanded ? 'Tampilkan ringkas' : 'Tampilkan semua',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  _expanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  size: 16,
                  color: accent,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ActionPillButton extends StatelessWidget {
  final String label;
  final Color surface;
  final Color onSurface;
  final VoidCallback onTap;

  const _ActionPillButton({
    required this.label,
    required this.surface,
    required this.onSurface,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 48,
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _ScannerCornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const margin = 16.0;
    const len = 26.0;
    const radius = 8.0;

    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    final tl = Path()
      ..moveTo(margin, margin + len)
      ..lineTo(margin, margin + radius)
      ..quadraticBezierTo(margin, margin, margin + radius, margin)
      ..lineTo(margin + len, margin);
    canvas.drawPath(tl, paint);

    final tr = Path()
      ..moveTo(size.width - margin - len, margin)
      ..lineTo(size.width - margin - radius, margin)
      ..quadraticBezierTo(
          size.width - margin, margin, size.width - margin, margin + radius)
      ..lineTo(size.width - margin, margin + len);
    canvas.drawPath(tr, paint);

    final bl = Path()
      ..moveTo(margin, size.height - margin - len)
      ..lineTo(margin, size.height - margin - radius)
      ..quadraticBezierTo(
          margin, size.height - margin, margin + radius, size.height - margin)
      ..lineTo(margin + len, size.height - margin);
    canvas.drawPath(bl, paint);

    final br = Path()
      ..moveTo(size.width - margin - len, size.height - margin)
      ..lineTo(size.width - margin - radius, size.height - margin)
      ..quadraticBezierTo(size.width - margin, size.height - margin,
          size.width - margin, size.height - margin - radius)
      ..lineTo(size.width - margin, size.height - margin - len);
    canvas.drawPath(br, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
