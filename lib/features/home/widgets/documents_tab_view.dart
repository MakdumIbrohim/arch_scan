import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/arch_theme.dart';
import '../../../models/document_model.dart';
import '../../../screens/document_detail_screen.dart';
import '../viewmodel/home_viewmodel.dart';

class DocumentsTabView extends StatelessWidget {
  final HomeViewModel viewModel;

  const DocumentsTabView({super.key, required this.viewModel});

  Future<void> _showCreateFolderDialog(BuildContext context) async {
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
                await viewModel.createFolder(
                  name: name,
                  pin: enablePin ? pin : null,
                );
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (created == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Folder berhasil dibuat')),
      );
    }
  }

  Future<bool> _promptUnlockFolder(
      BuildContext context, DocFolder folder) async {
    if (!folder.isLocked ||
        viewModel.unlockedFolderIds.contains(folder.id)) {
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
              if (viewModel.verifyAndUnlockFolder(folder, pinCtrl.text)) {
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
    return unlocked == true;
  }

  Future<void> _showMoveToFolderDialog(
      BuildContext context, ScanDocument doc) async {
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
          ...viewModel.folders.map(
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
    await viewModel.moveDocumentToFolder(
      doc.id,
      chosen == '__none__' ? null : chosen,
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeFolder = viewModel.activeFolder;
    final categoryDocs = viewModel.categoryDocuments;

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final subColor =
        isDark ? ArchTheme.darkTextSecondary : ArchTheme.lightTextSecondary;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              activeFolder != null
                  ? activeFolder.name
                  : '${categoryDocs.length} dokumen',
              style: TextStyle(
                fontSize: activeFolder != null ? 16 : 13,
                fontWeight:
                    activeFolder != null ? FontWeight.w700 : FontWeight.w500,
                color: activeFolder != null
                    ? theme.colorScheme.onSurface
                    : subColor,
              ),
            ),
            Row(
              children: [
                if (activeFolder != null && activeFolder.isLocked)
                  IconButton(
                    icon: const Icon(Icons.lock_outline, size: 18),
                    tooltip: 'Kunci Folder Kembali',
                    onPressed: () => viewModel.lockFolder(activeFolder.id),
                  ),
                Material(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _showCreateFolderDialog(context),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.create_new_folder_outlined,
                              size: 16, color: theme.colorScheme.primary),
                          const SizedBox(width: 6),
                          Text(
                            'Folder',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ...['Semua', 'Kartu ID'].map((cat) {
                final isSel = viewModel.selectedCategory == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: _FolderFilterPill(
                    label: cat,
                    selected: isSel,
                    onTap: () => viewModel.setSelectedCategory(cat),
                  ),
                );
              }),
              ...viewModel.folders.map((folder) {
                final key = 'folder:${folder.id}';
                final isSel = viewModel.selectedCategory == key;
                final isLockedNow = folder.isLocked &&
                    !viewModel.unlockedFolderIds.contains(folder.id);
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
                              child: const Text('Hapus',
                                  style: TextStyle(color: ArchTheme.danger)),
                            ),
                          ],
                        ),
                      );
                      if (confirm == true) {
                        await viewModel.deleteFolder(folder.id);
                      }
                    },
                    child: _FolderFilterPill(
                      label: folder.name,
                      icon: isLockedNow
                          ? Icons.lock_outline
                          : (folder.isLocked
                              ? Icons.lock_open
                              : Icons.folder_outlined),
                      selected: isSel,
                      onTap: () async {
                        final ok = await _promptUnlockFolder(context, folder);
                        if (ok) viewModel.setSelectedCategory(key);
                      },
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (categoryDocs.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 24),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Text(
                  activeFolder != null
                      ? 'Folder "${activeFolder.name}" kosong'
                      : 'Belum ada dokumen',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  activeFolder != null
                      ? 'Pindahkan dokumen ke folder ini dari daftar dokumen.'
                      : 'Tidak ada dokumen di kategori ${viewModel.selectedCategory}.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: subColor, height: 1.4),
                ),
              ],
            ),
          )
        else
          ...categoryDocs.map(
            (d) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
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
                    style: const TextStyle(
                        fontSize: 12, color: ArchTheme.textSecondary)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.drive_file_move_outline, size: 18),
                      tooltip: 'Pindah ke Folder',
                      onPressed: () => _showMoveToFolderDialog(context, d),
                    ),
                    const Icon(Icons.chevron_right, size: 18),
                  ],
                ),
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DocumentDetailScreen(documentId: d.id),
                    ),
                  );
                  viewModel.refresh();
                },
              ),
            ),
          ),
      ],
    );
  }
}

class _FolderFilterPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  const _FolderFilterPill({
    required this.label,
    this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = selected ? Colors.white : theme.colorScheme.onSurface;
    return Material(
      color: selected ? theme.colorScheme.primary : theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon,
                    size: 15,
                    color: selected ? Colors.white : theme.colorScheme.primary),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
