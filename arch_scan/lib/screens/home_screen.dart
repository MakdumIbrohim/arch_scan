import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import '../core/theme/arch_theme.dart';
import '../features/home/viewmodel/home_viewmodel.dart';
import '../features/home/widgets/documents_tab_view.dart';
import '../features/home/widgets/home_tab_view.dart';
import '../features/home/widgets/settings_tab_view.dart';
import '../features/home/widgets/tools_tab_view.dart';
import '../widgets/signature_pad.dart';
import 'batch_process_screen.dart';
import 'camera_scan_screen.dart';
import 'crop_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final HomeViewModel _viewModel = HomeViewModel();
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _viewModel.refresh();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _importImages() async {
    final pickedList = await _picker.pickMultiImage();
    if (pickedList.isEmpty || !mounted) return;

    if (pickedList.length > 1) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => BatchProcessScreen(
            imagePaths: pickedList.map((e) => e.path).toList(),
          ),
        ),
      );
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CropScreen(imagePath: pickedList.first.path),
        ),
      );
    }
    _viewModel.refresh();
  }

  Future<void> _importDocumentFiles() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'doc', 'docx'],
      );
      if (files.isEmpty || !mounted) return;

      final validPaths = files.map((f) => f.path).whereType<String>().toList();
      if (validPaths.isEmpty) return;

      final imagePaths = validPaths.where((p) {
        final ext = p.split('.').last.toLowerCase();
        return ['jpg', 'jpeg', 'png'].contains(ext);
      }).toList();

      if (imagePaths.isNotEmpty) {
        if (imagePaths.length > 1) {
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => BatchProcessScreen(imagePaths: imagePaths),
            ),
          );
        } else {
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => CropScreen(imagePath: imagePaths.first),
            ),
          );
        }
        _viewModel.refresh();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '${validPaths.length} file dipilih: ${validPaths.first.split('/').last}'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memilih berkas: $e')),
        );
      }
    }
  }

  Future<void> _openSignaturePad() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SignaturePadModal(
        onSignatureSaved: (path) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Tanda tangan berhasil disimpan ke galeri lokal')),
          );
        },
      ),
    );
  }

  Future<void> _batchDeleteSelected() async {
    final count = _viewModel.selectedDocIds.length;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        title: const Text('Hapus Dokumen Terpilih?'),
        content: Text('Hapus $count dokumen secara permanen?'),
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
    if (confirm == true) {
      await _viewModel.batchDeleteSelected();
    }
  }

  Future<void> _batchMergePdf() async {
    final mergedDoc = await _viewModel.batchMergePdf();
    if (mergedDoc != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Merged PDF created: ${mergedDoc.title}')),
      );
    }
  }

  Future<void> _batchShareSelected() async {
    final paths = await _viewModel.collectSelectedPdfPaths();
    if (paths.isNotEmpty) {
      await SharePlus.instance.share(
        ShareParams(
          files: paths.map((p) => XFile(p)).toList(),
          text: 'Documents exported via ArchScan',
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isDesktop = screenWidth >= 800;
    final isExtendedRail = screenWidth >= 1100;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final indicatorColor =
        isDark ? const Color(0xFF1F2937) : Colors.transparent;

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final tabIndex = _viewModel.currentTabIndex;
        final bodyContent = Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: _buildCurrentTab(tabIndex),
          ),
        );

        final tabTitles = ['ArchScan', 'Dokumen', 'Alat', 'Pengaturan'];
        return Scaffold(
          appBar: AppBar(
            title: Text(tabTitles[tabIndex]),
            actions: [
              if (_viewModel.documents.isNotEmpty && tabIndex == 0)
                IconButton(
                  icon: Icon(
                    _viewModel.isGridView
                        ? Icons.view_list_outlined
                        : Icons.grid_view_outlined,
                    size: 20,
                  ),
                  tooltip: _viewModel.isGridView ? 'List View' : 'Grid View',
                  onPressed: _viewModel.toggleGridView,
                ),
              IconButton(
                icon: Icon(
                  isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                  size: 22,
                ),
                tooltip: isDark ? 'Mode Terang' : 'Mode Gelap',
                onPressed: () {
                  ThemeService.instance
                      .setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark);
                },
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: isDesktop
              ? Row(
                  children: [
                    NavigationRail(
                      selectedIndex: tabIndex,
                      extended: isExtendedRail,
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      indicatorColor: indicatorColor,
                      selectedIconTheme: IconThemeData(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      unselectedIconTheme: IconThemeData(
                        color: isDark
                            ? ArchTheme.darkTextSecondary
                            : ArchTheme.lightTextSecondary,
                      ),
                      selectedLabelTextStyle: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                      unselectedLabelTextStyle: TextStyle(
                        color: isDark
                            ? ArchTheme.darkTextSecondary
                            : ArchTheme.lightTextSecondary,
                        fontSize: 13,
                      ),
                      onDestinationSelected: _viewModel.setTabIndex,
                      destinations: const [
                        NavigationRailDestination(
                          icon: Icon(Icons.home_outlined),
                          selectedIcon: Icon(Icons.home),
                          label: Text('Beranda'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.folder_outlined),
                          selectedIcon: Icon(Icons.folder),
                          label: Text('Dokumen'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.grid_view_outlined),
                          selectedIcon: Icon(Icons.grid_view),
                          label: Text('Alat'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.tune_outlined),
                          selectedIcon: Icon(Icons.tune),
                          label: Text('Pengaturan'),
                        ),
                      ],
                    ),
                    VerticalDivider(
                      width: 1,
                      thickness: 1,
                      color: Theme.of(context).dividerColor,
                    ),
                    Expanded(child: bodyContent),
                  ],
                )
              : bodyContent,
          floatingActionButton: tabIndex == 1
              ? FloatingActionButton(
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const CameraScanScreen()),
                    );
                    _viewModel.refresh();
                  },
                  child: const Icon(Icons.camera_alt),
                )
              : null,
          bottomNavigationBar: _viewModel.selectedDocIds.isNotEmpty
              ? _buildBatchActionBar()
              : (isDesktop
                  ? null
                  : NavigationBar(
                      selectedIndex: tabIndex,
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      indicatorColor: indicatorColor,
                      onDestinationSelected: _viewModel.setTabIndex,
                      destinations: const [
                        NavigationDestination(
                          icon: Icon(Icons.home_outlined),
                          selectedIcon: Icon(Icons.home),
                          label: 'Beranda',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.folder_outlined),
                          selectedIcon: Icon(Icons.folder),
                          label: 'Dokumen',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.grid_view_outlined),
                          selectedIcon: Icon(Icons.grid_view),
                          label: 'Alat',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.tune_outlined),
                          selectedIcon: Icon(Icons.tune),
                          label: 'Pengaturan',
                        ),
                      ],
                    )),
        );
      },
    );
  }

  Widget _buildCurrentTab(int index) {
    switch (index) {
      case 0:
        return HomeTabView(
          viewModel: _viewModel,
          onImportImages: _importImages,
          onImportFiles: _importDocumentFiles,
          onOpenSignature: _openSignaturePad,
        );
      case 1:
        return DocumentsTabView(viewModel: _viewModel);
      case 2:
        return ToolsTabView(
          viewModel: _viewModel,
          onOpenSignature: _openSignaturePad,
        );
      case 3:
        return SettingsTabView(viewModel: _viewModel);
      default:
        return HomeTabView(
          viewModel: _viewModel,
          onImportImages: _importImages,
          onImportFiles: _importDocumentFiles,
          onOpenSignature: _openSignaturePad,
        );
    }
  }

  Widget _buildBatchActionBar() {
    return Container(
      color: Theme.of(context).colorScheme.surface,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: SafeArea(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${_viewModel.selectedDocIds.length} dipilih',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Row(
              children: [
                TextButton.icon(
                  onPressed: _batchShareSelected,
                  icon: const Icon(Icons.share, size: 18),
                  label: const Text('Bagikan'),
                ),
                TextButton.icon(
                  onPressed: _batchMergePdf,
                  icon: const Icon(Icons.merge, size: 18),
                  label: const Text('Gabung PDF'),
                ),
                IconButton(
                  onPressed: _batchDeleteSelected,
                  icon:
                      const Icon(Icons.delete_outline, color: ArchTheme.danger),
                  tooltip: 'Hapus',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
