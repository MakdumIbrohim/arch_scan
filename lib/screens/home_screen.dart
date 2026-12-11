import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';
import '../core/bridge/arch_scan_bridge.dart';
import '../core/theme/arch_theme.dart';
import '../models/document_model.dart';
import '../services/document_storage.dart';
import '../widgets/signature_pad.dart';
import 'camera_scan_screen.dart';
import 'crop_screen.dart';
import 'document_detail_screen.dart';
import 'id_card_scan_screen.dart';
import 'id_photo_screen.dart';
import 'batch_process_screen.dart';
import 'ocr_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static int _currentTabIndex = 0;
  List<ScanDocument> _documents = [];
  List<DocFolder> _folders = [];
  final Set<String> _unlockedFolderIds = {};
  bool _isLoading = true;
  bool _isGridView = false;
  String _searchQuery = '';
  String _selectedCategory = 'Semua'; // 'Semua', 'Kartu ID', or folder:<id>
  final Set<String> _selectedDocIds = {};
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _isLoading = true);
    final docs = await DocumentStorageService.instance.loadDocuments();
    final folders = await DocumentStorageService.instance.loadFolders();
    if (mounted) {
      setState(() {
        _documents = docs;
        _folders = folders;
        _isLoading = false;
      });
    }
  }

  bool _isDocumentLocked(ScanDocument doc) {
    if (doc.folderId == null) return false;
    final folder = _folders.where((f) => f.id == doc.folderId).firstOrNull;
    if (folder == null || !folder.isLocked) return false;
    return !_unlockedFolderIds.contains(folder.id);
  }

  Future<void> _showCreateFolderDialog() async {
    final nameCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    bool enablePin = false;

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Buat Folder Baru'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Nama Folder',
                  hintText: 'Contoh: Dokumen Pribadi / KTP',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Kunci dengan PIN (Folder Privat)'),
                subtitle: const Text('Sembunyikan isi folder sampai PIN dimasukkan'),
                value: enablePin,
                onChanged: (v) => setDlgState(() => enablePin = v),
              ),
              if (enablePin) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: pinCtrl,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 6,
                  decoration: const InputDecoration(
                    labelText: 'PIN (4–6 digit)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                final pin = pinCtrl.text.trim();
                if (name.isEmpty) return;
                if (enablePin && pin.length < 4) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('PIN minimal 4 digit')),
                  );
                  return;
                }
                final folder = DocFolder(
                  id: const Uuid().v4(),
                  name: name,
                  pinHash: enablePin ? DocumentStorageService.hashPin(pin) : null,
                  createdAt: DateTime.now(),
                );
                await DocumentStorageService.instance.saveFolder(folder);
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (created == true) {
      await _refresh();
    }
  }

  Future<bool> _promptUnlockFolder(DocFolder folder) async {
    if (!folder.isLocked || _unlockedFolderIds.contains(folder.id)) {
      return true;
    }
    final pinCtrl = TextEditingController();
    final unlocked = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.lock_outline, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text('Buka "${folder.name}"')),
          ],
        ),
        content: TextField(
          controller: pinCtrl,
          keyboardType: TextInputType.number,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Masukkan PIN Folder',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              final hash = DocumentStorageService.hashPin(pinCtrl.text.trim());
              if (hash == folder.pinHash) {
                Navigator.pop(ctx, true);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('PIN salah!')),
                );
              }
            },
            child: const Text('Buka'),
          ),
        ],
      ),
    );
    if (unlocked == true) {
      setState(() => _unlockedFolderIds.add(folder.id));
      return true;
    }
    return false;
  }

  Future<void> _showMoveToFolderDialog(ScanDocument doc) async {
    final chosen = await showDialog<String?>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Pindahkan "${doc.title}"'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, '__none__'),
            child: Row(
              children: [
                const Icon(Icons.folder_off_outlined, size: 18),
                const SizedBox(width: 10),
                const Expanded(child: Text('Tanpa Folder (Umum)')),
                if (doc.folderId == null) const Icon(Icons.check, size: 18),
              ],
            ),
          ),
          ..._folders.map(
            (f) => SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, f.id),
              child: Row(
                children: [
                  Icon(
                    f.isLocked ? Icons.lock_outline : Icons.folder_outlined,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(f.name)),
                  if (doc.folderId == f.id) const Icon(Icons.check, size: 18),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    if (chosen == null) return;
    final targetFolderId = chosen == '__none__' ? null : chosen;
    await DocumentStorageService.instance.moveDocumentToFolder(doc.id, targetFolderId);
    await _refresh();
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
    _refresh();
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

      // Filter only image-compatible paths for the scanner pipeline, or process direct documents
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
        _refresh();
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
    final sigPath = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const SignaturePadModal(),
    );
    if (sigPath != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tanda tangan digital berhasil disimpan')),
      );
    }
  }

  Future<void> _batchDeleteSelected() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        title: const Text('Delete Selected'),
        content: Text('Delete ${_selectedDocIds.length} document(s)?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: ArchTheme.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      for (final id in _selectedDocIds) {
        await DocumentStorageService.instance.deleteDocument(id);
      }
      setState(() => _selectedDocIds.clear());
      _refresh();
    }
  }

  Future<void> _batchMergePdf() async {
    if (_selectedDocIds.isEmpty) return;

    final selectedDocs =
        _documents.where((d) => _selectedDocIds.contains(d.id)).toList();
    final allPages = <ScanPage>[];
    for (final doc in selectedDocs) {
      allPages.addAll(doc.pages);
    }

    if (allPages.isEmpty) return;

    final appDir = await DocumentStorageService.instance.appDirectory;
    final pdfDir = Directory('${appDir.path}/pdfs');
    if (!await pdfDir.exists()) await pdfDir.create(recursive: true);

    final mergedId = const Uuid().v4();
    final outPath = '${pdfDir.path}/merged_$mergedId.pdf';
    final pageSpecs = allPages
        .map((p) => PageSpecData(
              imagePath: p.processedImagePath,
              ocrItems: p.ocrItems,
            ))
        .toList();

    final success = ArchScanBridge.instance.generateSearchablePdf(
      pages: pageSpecs,
      outputPdfPath: outPath,
    );

    if (success && mounted) {
      final now = DateTime.now();
      final mergedDoc = ScanDocument(
        id: mergedId,
        title: 'Merged (${selectedDocs.length} Docs) ${DateFormat('MMM dd').format(now)}',
        createdAt: now,
        updatedAt: now,
        pages: allPages,
        pdfPath: outPath,
      );
      await DocumentStorageService.instance.saveDocument(mergedDoc);
      if (!mounted) return;
      setState(() => _selectedDocIds.clear());
      _refresh();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Merged PDF created: ${mergedDoc.title}')),
      );
    }
  }

  Future<void> _batchShareSelected() async {
    final pdfFiles = <XFile>[];
    for (final id in _selectedDocIds) {
      final doc = _documents.firstWhere((d) => d.id == id);
      String? p = doc.pdfPath;
      if (p == null || !File(p).existsSync()) {
        p = await DocumentStorageService.instance.generatePdfForDocument(doc);
      }
      if (p != null) pdfFiles.add(XFile(p));
    }

    if (pdfFiles.isNotEmpty) {
      await SharePlus.instance.share(
        ShareParams(
          files: pdfFiles,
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

    final bodyContent = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080),
        child: _buildCurrentTab(),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('ArchScan'),
        actions: [
          if (_documents.isNotEmpty)
            IconButton(
              icon: Icon(
                _isGridView ? Icons.view_list_outlined : Icons.grid_view_outlined,
                size: 20,
              ),
              tooltip: _isGridView ? 'List View' : 'Grid View',
              onPressed: () => setState(() => _isGridView = !_isGridView),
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
                  selectedIndex: _currentTabIndex,
                  extended: isExtendedRail,
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  indicatorColor: indicatorColor,
                  selectedIconTheme: IconThemeData(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  unselectedIconTheme: IconThemeData(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? ArchTheme.darkTextSecondary
                        : ArchTheme.lightTextSecondary,
                  ),
                  selectedLabelTextStyle: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                  unselectedLabelTextStyle: TextStyle(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? ArchTheme.darkTextSecondary
                        : ArchTheme.lightTextSecondary,
                    fontSize: 13,
                  ),
                  onDestinationSelected: (idx) {
                    setState(() => _currentTabIndex = idx);
                  },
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
      floatingActionButton: _currentTabIndex == 1
          ? FloatingActionButton(
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CameraScanScreen()),
                );
                _refresh();
              },
              child: const Icon(Icons.camera_alt),
            )
          : null,
      bottomNavigationBar: _selectedDocIds.isNotEmpty
          ? _buildBatchActionBar()
          : (isDesktop
              ? null
              : NavigationBar(
                  selectedIndex: _currentTabIndex,
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  indicatorColor: indicatorColor,
                  onDestinationSelected: (idx) {
                    setState(() => _currentTabIndex = idx);
                  },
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
  }

  Widget _buildCurrentTab() {
    switch (_currentTabIndex) {
      case 0:
        return _buildHomeTab();
      case 1:
        return _buildDocumentsTab();
      case 2:
        return _buildToolsTab();
      case 3:
        return _buildSettingsTab();
      default:
        return _buildHomeTab();
    }
  }

  Widget _buildHomeTab() {
    final visibleDocs = _documents.where((d) => !_isDocumentLocked(d));
    final filtered = visibleDocs.where((d) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return d.title.toLowerCase().contains(q) ||
          d.findOcrMatch(_searchQuery) != null;
    }).toList();

    return RefreshIndicator(
      color: ArchTheme.textPrimary,
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 90),
        children: [
          // 1. Search Bar (matching sample/Beranda.png)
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
            onChanged: (val) => setState(() => _searchQuery = val),
          ),
          const SizedBox(height: 16),

          // 2. Hero "Scan dokumen" Card + Impor Buttons + 4 Quick Tools
          _buildQuickActionsGrid(),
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
                style: const TextStyle(color: ArchTheme.textSecondary, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 4. Documents List or Empty State
          if (_isLoading)
            Padding(
              padding: const EdgeInsets.all(40.0),
              child: Center(
                child: CircularProgressIndicator(
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            )
          else if (filtered.isEmpty)
            _buildEmptyState()
          else if (_isGridView)
            _buildGridView(filtered)
          else
            _buildListView(filtered),
        ],
      ),
    );
  }

  Widget _buildQuickActionsGrid() {
    final primary = Theme.of(context).colorScheme.primary;
    final surface = Theme.of(context).colorScheme.surface;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final darkerPrimary = Color.lerp(primary, Colors.black, 0.2) ?? primary;

    final tools = [
      _QuickAction(
        icon: Icons.description_outlined,
        label: 'Alat PDF',
        color: onSurface,
        onTap: () => setState(() => _currentTabIndex = 2),
      ),
      _QuickAction(
        icon: Icons.badge_outlined,
        label: 'Kartu ID',
        color: onSurface,
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const IdCardScanScreen()),
          );
          _refresh();
        },
      ),
      _QuickAction(
        icon: Icons.edit_outlined,
        label: 'Tanda tangan',
        color: onSurface,
        onTap: _openSignaturePad,
      ),
      _QuickAction(
        icon: Icons.qr_code_scanner,
        label: 'Scan QR',
        color: onSurface,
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
        // Hero "Scan dokumen" card matching sample/Beranda.png
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CameraScanScreen()),
              );
              _refresh();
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
                          fontWeight: FontWeight.w400,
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

        // 2 Action Buttons: Impor foto & Impor file
        Row(
          children: [
            Expanded(
              child: Material(
                color: surface,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _importImages,
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    child: Text(
                      'Impor foto',
                      style: TextStyle(
                        color: onSurface,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Material(
                color: surface,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _importDocumentFiles,
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    child: Text(
                      'Impor file',
                      style: TextStyle(
                        color: onSurface,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // 4 Minimalist Quick Tools Row
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: tools.map((a) {
            return Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: a.onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(a.icon, size: 22, color: a.color),
                      const SizedBox(height: 8),
                      Text(
                        a.label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: onSurface,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildListView(List<ScanDocument> filtered) {
    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final doc = filtered[index];
        final isSelected = _selectedDocIds.contains(doc.id);
        final dateStr = DateFormat('dd/MM/yyyy HH:mm').format(doc.updatedAt);

        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () async {
              if (_selectedDocIds.isNotEmpty) {
                setState(() {
                  if (isSelected) {
                    _selectedDocIds.remove(doc.id);
                  } else {
                    _selectedDocIds.add(doc.id);
                  }
                });
              } else {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => DocumentDetailScreen(documentId: doc.id),
                  ),
                );
                _refresh();
              }
            },
            onLongPress: () {
              setState(() {
                if (isSelected) {
                  _selectedDocIds.remove(doc.id);
                } else {
                  _selectedDocIds.add(doc.id);
                }
              });
            },
            child: Padding(
              padding: const EdgeInsets.all(10.0),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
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
                        if (_searchQuery.isNotEmpty &&
                            !doc.title
                                .toLowerCase()
                                .contains(_searchQuery.toLowerCase())) ...[
                          const SizedBox(height: 3),
                          Text(
                            'OCR: "${doc.findOcrMatch(_searchQuery) ?? ''}"',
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
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: ArchTheme.surfaceMuted,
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
                    checkColor: Colors.white,
                    side: BorderSide(color: Theme.of(context).dividerColor, width: 1.5),
                    onChanged: (val) {
                      setState(() {
                        if (val == true) {
                          _selectedDocIds.add(doc.id);
                        } else {
                          _selectedDocIds.remove(doc.id);
                        }
                      });
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildGridView(List<ScanDocument> filtered) {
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
        final isSelected = _selectedDocIds.contains(doc.id);

        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () async {
              if (_selectedDocIds.isNotEmpty) {
                setState(() {
                  if (isSelected) {
                    _selectedDocIds.remove(doc.id);
                  } else {
                    _selectedDocIds.add(doc.id);
                  }
                });
              } else {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => DocumentDetailScreen(documentId: doc.id),
                  ),
                );
                _refresh();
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
                            ? Image.file(File(doc.thumbnailPath), fit: BoxFit.cover)
                            : const Icon(Icons.description, color: ArchTheme.textSecondary),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            doc.title,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${doc.pageCount} p.',
                            style: const TextStyle(color: ArchTheme.textSecondary, fontSize: 10),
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
                    onChanged: (val) {
                      setState(() {
                        if (val == true) {
                          _selectedDocIds.add(doc.id);
                        } else {
                          _selectedDocIds.remove(doc.id);
                        }
                      });
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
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
              '${_selectedDocIds.length} dipilih',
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
                  icon: const Icon(Icons.delete_outline, color: ArchTheme.danger),
                  tooltip: 'Hapus',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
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
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Scan atau impor dokumen pertama Anda.\nHasilnya tersimpan di sini.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: subColor,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDocumentsTab() {
    final isFolderSel = _selectedCategory.startsWith('folder:');
    final selectedFolderId =
        isFolderSel ? _selectedCategory.substring('folder:'.length) : null;
    final activeFolder = selectedFolderId != null
        ? _folders.where((f) => f.id == selectedFolderId).firstOrNull
        : null;

    final categoryDocs = _documents.where((d) {
      if (_selectedCategory == 'Semua') {
        return !_isDocumentLocked(d);
      } else if (_selectedCategory == 'Kartu ID') {
        return !_isDocumentLocked(d) &&
            (d.title.toLowerCase().contains('id card') ||
                d.title.toLowerCase().contains('kartu'));
      } else if (selectedFolderId != null) {
        return d.folderId == selectedFolderId && !_isDocumentLocked(d);
      }
      return !_isDocumentLocked(d);
    }).toList();

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                activeFolder != null ? activeFolder.name : 'Semua Dokumen',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              Row(
                children: [
                  if (activeFolder != null && activeFolder.isLocked)
                    IconButton(
                      icon: const Icon(Icons.lock_outline, size: 18),
                      tooltip: 'Kunci Folder Kembali',
                      onPressed: () {
                        setState(() {
                          _unlockedFolderIds.remove(activeFolder.id);
                          _selectedCategory = 'Semua';
                        });
                      },
                    ),
                  TextButton.icon(
                    onPressed: _showCreateFolderDialog,
                    icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                    label: const Text('Folder'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Category & Folder filter chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ...['Semua', 'Kartu ID'].map((cat) {
                  final isSel = _selectedCategory == cat;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: ChoiceChip(
                      label: Text(cat),
                      selected: isSel,
                      selectedColor: Theme.of(context).colorScheme.primary,
                      labelStyle: TextStyle(
                        color: isSel
                            ? Colors.white
                            : (Theme.of(context).brightness == Brightness.dark
                                ? ArchTheme.darkTextPrimary
                                : ArchTheme.lightTextPrimary),
                        fontSize: 12,
                        fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                      ),
                      onSelected: (_) => setState(() => _selectedCategory = cat),
                    ),
                  );
                }),
                ..._folders.map((folder) {
                  final key = 'folder:${folder.id}';
                  final isSel = _selectedCategory == key;
                  final isLockedNow = folder.isLocked &&
                      !_unlockedFolderIds.contains(folder.id);
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: GestureDetector(
                      onLongPress: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text('Hapus Folder "${folder.name}"?'),
                            content: const Text(
                              'Dokumen di dalam folder tidak akan dihapus, hanya dipindah ke Umum.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Batal'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text(
                                  'Hapus',
                                  style: TextStyle(color: ArchTheme.danger),
                                ),
                              ),
                            ],
                          ),
                        );
                        if (confirm == true) {
                          await DocumentStorageService.instance
                              .deleteFolder(folder.id);
                          if (_selectedCategory == key) {
                            _selectedCategory = 'Semua';
                          }
                          await _refresh();
                        }
                      },
                      child: ChoiceChip(
                        avatar: Icon(
                          isLockedNow
                              ? Icons.lock_outline
                              : (folder.isLocked
                                  ? Icons.lock_open
                                  : Icons.folder_outlined),
                          size: 16,
                          color: isSel
                              ? Colors.white
                              : Theme.of(context).colorScheme.primary,
                        ),
                        label: Text(folder.name),
                        selected: isSel,
                        selectedColor: Theme.of(context).colorScheme.primary,
                        labelStyle: TextStyle(
                          color: isSel
                              ? Colors.white
                              : (Theme.of(context).brightness == Brightness.dark
                                  ? ArchTheme.darkTextPrimary
                                  : ArchTheme.lightTextPrimary),
                          fontSize: 12,
                          fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                        ),
                        onSelected: (_) async {
                          final ok = await _promptUnlockFolder(folder);
                          if (ok && mounted) {
                            setState(() => _selectedCategory = key);
                          }
                        },
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (categoryDocs.isEmpty)
            Padding(
              padding: const EdgeInsets.all(40.0),
              child: Center(
                child: Text(
                  activeFolder != null
                      ? 'Folder "${activeFolder.name}" masih kosong'
                      : 'Tidak ada dokumen di kategori $_selectedCategory',
                  style: const TextStyle(color: ArchTheme.textSecondary),
                ),
              ),
            )
          else
            ...categoryDocs.map(
              (d) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: d.thumbnailPath.isNotEmpty
                        ? Image.file(
                            File(d.thumbnailPath),
                            width: 44,
                            height: 56,
                            fit: BoxFit.cover,
                          )
                        : Container(
                            width: 44,
                            height: 56,
                            color: Theme.of(context).brightness == Brightness.dark
                                ? ArchTheme.darkSurfaceMuted
                                : ArchTheme.lightSurfaceMuted,
                            child: const Icon(Icons.description, size: 20),
                          ),
                  ),
                  title: Text(d.title,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600)),
                  subtitle: Text(
                      '${d.pageCount} halaman • ${DateFormat('dd/MM/yyyy').format(d.updatedAt)}',
                      style: const TextStyle(fontSize: 12, color: ArchTheme.textSecondary)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.drive_file_move_outline, size: 18),
                        tooltip: 'Pindah ke Folder',
                        onPressed: () => _showMoveToFolderDialog(d),
                      ),
                      const Icon(Icons.chevron_right, size: 18),
                    ],
                  ),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) =>
                              DocumentDetailScreen(documentId: d.id)),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildToolsTab() {
    final tools = [
      {
        'icon': Icons.picture_as_pdf_outlined,
        'color': const Color(0xFFEF4444),
        'title': 'Gabung Dokumen PDF',
        'desc': 'Kombinasikan beberapa dokumen pindaian jadi satu berkas PDF'
      },
      {
        'icon': Icons.view_agenda_outlined,
        'color': const Color(0xFFF59E0B),
        'title': 'Ekspor Gambar Panjang (Long Stitch)',
        'desc': 'Satukan seluruh halaman secara vertikal jadi 1 berkas gambar panjang'
      },
      {
        'icon': Icons.credit_card_outlined,
        'color': const Color(0xFF8B5CF6),
        'title': 'Scan Kartu ID 2 Sisi',
        'desc': 'Gabung tampak depan dan belakang kartu identitas ke 1 lembar A4'
      },
      {
        'icon': Icons.portrait_outlined,
        'color': const Color(0xFFEC4899),
        'title': 'Pembuat Pas Foto & Paspor',
        'desc': 'Cetak pas foto 2x3, 3x4, 4x6, & Paspor dalam lembar A4 siap cetak'
      },
      {
        'icon': Icons.edit_outlined,
        'color': const Color(0xFF10B981),
        'title': 'Tanda Tangan Digital',
        'desc': 'Buat tanda tangan kanvas dan simpan untuk dokumen'
      },
      {
        'icon': Icons.branding_watermark_outlined,
        'color': const Color(0xFF0D9488),
        'title': 'Watermark Dokumen',
        'desc': 'Bubuhkan watermark teks kustom pada berkas PDF pindaian'
      },
      {
        'icon': Icons.compress_outlined,
        'color': const Color(0xFF2563EB),
        'title': 'Kompresi Ukuran Dokumen',
        'desc': 'Perkecil ukuran berkas PDF untuk keperluan kirim email/WA'
      },
      {
        'icon': Icons.qr_code_scanner_outlined,
        'color': const Color(0xFF06B6D4),
        'title': 'Scan QR & Barcode',
        'desc': 'Pindai kode QR atau barcode produk dari kamera'
      },
      {
        'icon': Icons.text_snippet_outlined,
        'color': const Color(0xFF3B82F6),
        'title': 'Ekstraksi Teks (OCR)',
        'desc': 'Ekstrak dan salin teks langsung dari foto dokumen pindaian'
      },
    ];

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subColor =
        isDark ? ArchTheme.darkTextSecondary : ArchTheme.lightTextSecondary;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
      children: [
        const Text('Pusat Alat Dokumen',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        ...tools.map((t) {
          final iconColor = t['color'] as Color;
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              leading: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(t['icon'] as IconData, color: iconColor, size: 22),
              ),
              title: Text(t['title'] as String,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 14)),
              subtitle: Text(t['desc'] as String,
                  style: TextStyle(fontSize: 12, color: subColor)),
              trailing: Icon(Icons.chevron_right, size: 18, color: subColor),
              onTap: () async {
                final title = t['title'] as String;
                if (title == 'Scan Kartu ID 2 Sisi') {
                  Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const IdCardScanScreen()));
                } else if (title == 'Pembuat Pas Foto & Paspor') {
                  Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const IdPhotoScreen()));
                } else if (title == 'Tanda Tangan Digital') {
                  _openSignaturePad();
                } else if (title.contains('Gambar Panjang')) {
                  if (_documents.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Belum ada dokumen untuk digabung')),
                    );
                    return;
                  }
                  // Let user pick a document to stitch
                  final selected = await showDialog<ScanDocument>(
                    context: context,
                    builder: (ctx) => SimpleDialog(
                      title: const Text('Pilih Dokumen'),
                      children: _documents
                          .map((d) => SimpleDialogOption(
                                onPressed: () => Navigator.pop(ctx, d),
                                child: Text('${d.title} (${d.pageCount} hal.)'),
                              ))
                          .toList(),
                    ),
                  );
                  if (selected != null) {
                    final out = await DocumentStorageService.instance
                        .stitchDocumentToLongImage(selected);
                    if (out != null) {
                      await SharePlus.instance.share(ShareParams(
                        files: [XFile(out)],
                        text: '${selected.title} (Gambar Panjang)',
                      ));
                    }
                  }
                } else if (title == 'Gabung Dokumen PDF') {
                  setState(() => _currentTabIndex = 0);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Pilih dokumen yang ingin digabung menggunakan kotak ceklis di Beranda'),
                    ),
                  );
                } else if (title == 'Scan QR & Barcode') {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          const CameraScanScreen(initialMode: 'Kode QR'),
                    ),
                  );
                } else if (title.contains('Ekstraksi Teks')) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const OcrScreen()),
                  );
                } else {
                  if (_documents.isNotEmpty) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => DocumentDetailScreen(
                              documentId: _documents.first.id)),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Pindai dokumen terlebih dahulu untuk $title')),
                    );
                  }
                }
              },
            ),
          );
        }),
      ],
    );
  }

  Widget _buildSettingsTab() {
    final themeService = ThemeService.instance;

    final accentColors = [
      {'name': 'Blue', 'color': const Color(0xFF1D4ED8)},
      {'name': 'Teal', 'color': const Color(0xFF0D9488)},
      {'name': 'Cyan', 'color': const Color(0xFF0284C7)},
      {'name': 'Purple', 'color': const Color(0xFF7C3AED)},
      {'name': 'Amber', 'color': const Color(0xFFD97706)},
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        const Text(
          'Pengaturan',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),

        // Section: Tampilan & Tema
        _buildSettingsSectionHeader('TAMPILAN & TEMA'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Theme.of(context).brightness == Brightness.dark
                          ? Icons.dark_mode_outlined
                          : Icons.light_mode_outlined,
                      size: 20,
                      color: themeService.accentColor,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Mode Gelap',
                            style: TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 14),
                          ),
                          Text(
                            Theme.of(context).brightness == Brightness.dark
                                ? 'Tampilan gelap aktif'
                                : 'Tampilan terang aktif',
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? ArchTheme.darkTextSecondary
                                  : ArchTheme.lightTextSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: Theme.of(context).brightness == Brightness.dark,
                      activeThumbColor: themeService.accentColor,
                      onChanged: (isDark) {
                        themeService.setThemeMode(
                          isDark ? ThemeMode.dark : ThemeMode.light,
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Warna Aksen',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                const SizedBox(height: 10),
                Row(
                  children: accentColors.map((item) {
                    final color = item['color'] as Color;
                    final isSelected = themeService.accentColor == color;
                    return GestureDetector(
                      onTap: () => themeService.setAccentColor(color),
                      child: Container(
                        margin: const EdgeInsets.only(right: 12),
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected ? Colors.white : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: isSelected
                            ? const Icon(Icons.check, size: 16, color: Colors.white)
                            : null,
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),

        // Section: Pengaturan Pindai & PDF
        _buildSettingsSectionHeader('PEMINDAIAN & DOKUMEN'),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              ListTile(
                title: const Text('Filter Pindaian Bawaan'),
                subtitle: Text(themeService.defaultFilter.label),
                trailing: const Icon(Icons.chevron_right, size: 20),
                onTap: () {
                  showModalBottomSheet(
                    context: context,
                    builder: (ctx) => SafeArea(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: ScanFilter.values
                            .map((f) => ListTile(
                                  title: Text(f.label),
                                  trailing: themeService.defaultFilter == f
                                      ? Icon(Icons.check, color: themeService.accentColor)
                                      : null,
                                  onTap: () {
                                    themeService.setDefaultFilter(f);
                                    Navigator.pop(ctx);
                                  },
                                ))
                            .toList(),
                      ),
                    ),
                  );
                },
              ),
              const Divider(indent: 16, endIndent: 16),
              ListTile(
                title: const Text('Ukuran Kertas PDF'),
                subtitle: Text(themeService.defaultPaperSize.label),
                trailing: const Icon(Icons.chevron_right, size: 20),
                onTap: () {
                  showModalBottomSheet(
                    context: context,
                    builder: (ctx) => SafeArea(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: PdfPaperSize.values
                            .map((p) => ListTile(
                                  title: Text(p.label),
                                  trailing: themeService.defaultPaperSize == p
                                      ? Icon(Icons.check, color: themeService.accentColor)
                                      : null,
                                  onTap: () {
                                    themeService.setDefaultPaperSize(p);
                                    Navigator.pop(ctx);
                                  },
                                ))
                            .toList(),
                      ),
                    ),
                  );
                },
              ),
              const Divider(indent: 16, endIndent: 16),
              ListTile(
                title: const Text('Kualitas Ekspor PDF'),
                subtitle: Text(themeService.defaultQuality.label),
                trailing: const Icon(Icons.chevron_right, size: 20),
                onTap: () {
                  showModalBottomSheet(
                    context: context,
                    builder: (ctx) => SafeArea(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: PdfQuality.values
                            .map((q) => ListTile(
                                  title: Text(q.label),
                                  trailing: themeService.defaultQuality == q
                                      ? Icon(Icons.check, color: themeService.accentColor)
                                      : null,
                                  onTap: () {
                                    themeService.setDefaultQuality(q);
                                    Navigator.pop(ctx);
                                  },
                                ))
                            .toList(),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Section: Penyimpanan & Cache
        _buildSettingsSectionHeader('PENYIMPANAN & CACHE'),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              ListTile(
                title: const Text('Dokumen Tersimpan'),
                subtitle: Text('${_documents.length} dokumen'),
              ),
              const Divider(),
              ListTile(
                title: const Text('Bersihkan Cache Sementara'),
                subtitle: const Text('Hapus berkas pratinjau yang tidak terpakai'),
                trailing: const Icon(Icons.cleaning_services_outlined, size: 20),
                onTap: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final dir = await DocumentStorageService.instance.appDirectory;
                  final temp = Directory('${dir.path}/temp');
                  if (temp.existsSync()) {
                    temp.deleteSync(recursive: true);
                  }
                  if (!mounted) return;
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Cache sementara berhasil dibersihkan')),
                  );
                },
              ),
              if (_documents.isNotEmpty) ...[
                const Divider(),
                ListTile(
                  title: const Text(
                    'Hapus Semua Dokumen',
                    style: TextStyle(color: ArchTheme.danger),
                  ),
                  subtitle: const Text('Hapus permanen seluruh dokumen dari perangkat'),
                  trailing: const Icon(Icons.delete_forever_outlined, color: ArchTheme.danger, size: 20),
                  onTap: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Hapus Semua Dokumen?'),
                        content: const Text('Tindakan ini tidak dapat dibatalkan.'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Batal'),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: ArchTheme.danger),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Hapus Semua'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true) {
                      for (final d in List.from(_documents)) {
                        await DocumentStorageService.instance.deleteDocument(d.id);
                      }
                      _refresh();
                    }
                  },
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Section: Tentang Aplikasi
        _buildSettingsSectionHeader('INFORMASI APLIKASI'),
        const Card(
          child: ListTile(
            title: Text('Versi Aplikasi'),
            subtitle: Text('ArchScan 1.0.0'),
          ),
        ),
        const SizedBox(height: 40),
      ],
    );
  }

  Widget _buildSettingsSectionHeader(String title) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          color: isDark ? const Color(0xFF9CA3AF) : const Color(0xFF475569),
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _QuickAction {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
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

    // Top-left
    final tl = Path()
      ..moveTo(margin, margin + len)
      ..lineTo(margin, margin + radius)
      ..quadraticBezierTo(margin, margin, margin + radius, margin)
      ..lineTo(margin + len, margin);
    canvas.drawPath(tl, paint);

    // Top-right
    final tr = Path()
      ..moveTo(size.width - margin - len, margin)
      ..lineTo(size.width - margin - radius, margin)
      ..quadraticBezierTo(
          size.width - margin, margin, size.width - margin, margin + radius)
      ..lineTo(size.width - margin, margin + len);
    canvas.drawPath(tr, paint);

    // Bottom-left
    final bl = Path()
      ..moveTo(margin, size.height - margin - len)
      ..lineTo(margin, size.height - margin - radius)
      ..quadraticBezierTo(
          margin, size.height - margin, margin + radius, size.height - margin)
      ..lineTo(margin + len, size.height - margin);
    canvas.drawPath(bl, paint);

    // Bottom-right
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
