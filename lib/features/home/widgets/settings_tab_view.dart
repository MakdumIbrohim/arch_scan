import 'package:flutter/material.dart';
import '../../../core/bridge/arch_scan_bridge.dart';
import '../../../core/theme/arch_theme.dart';
import '../viewmodel/home_viewmodel.dart';

class SettingsTabView extends StatelessWidget {
  final HomeViewModel viewModel;

  const SettingsTabView({super.key, required this.viewModel});

  @override
  Widget build(BuildContext context) {
    final themeService = ThemeService.instance;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final accentColors = [
      const Color(0xFF1D4ED8),
      const Color(0xFF0D9488),
      const Color(0xFF0284C7),
      const Color(0xFF7C3AED),
      const Color(0xFFD97706),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        const Text(
          'Pengaturan',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),

        _buildSectionHeader(context, 'TAMPILAN & TEMA'),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      isDark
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
                            isDark
                                ? 'Tampilan gelap aktif'
                                : 'Tampilan terang aktif',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? ArchTheme.darkTextSecondary
                                  : ArchTheme.lightTextSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: isDark,
                      activeThumbColor: themeService.accentColor,
                      onChanged: (dark) {
                        themeService.setThemeMode(
                          dark ? ThemeMode.dark : ThemeMode.light,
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
                  children: accentColors.map((color) {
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
                            color: isSelected
                                ? Colors.white
                                : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: isSelected
                            ? const Icon(Icons.check,
                                size: 16, color: Colors.white)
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

        _buildSectionHeader(context, 'PEMINDAIAN & DOKUMEN'),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              ListTile(
                title: const Text('Filter Pindaian Bawaan'),
                subtitle: Text(themeService.defaultFilter.label),
                trailing: const Icon(Icons.chevron_right, size: 20),
                onTap: () => _pickOption<ScanFilter>(
                  context,
                  items: ScanFilter.values,
                  selected: themeService.defaultFilter,
                  labelOf: (f) => f.label,
                  onSelect: themeService.setDefaultFilter,
                ),
              ),
              const Divider(indent: 16, endIndent: 16),
              ListTile(
                title: const Text('Ukuran Kertas PDF'),
                subtitle: Text(themeService.defaultPaperSize.label),
                trailing: const Icon(Icons.chevron_right, size: 20),
                onTap: () => _pickOption<PdfPaperSize>(
                  context,
                  items: PdfPaperSize.values,
                  selected: themeService.defaultPaperSize,
                  labelOf: (p) => p.label,
                  onSelect: themeService.setDefaultPaperSize,
                ),
              ),
              const Divider(indent: 16, endIndent: 16),
              ListTile(
                title: const Text('Kualitas Ekspor PDF'),
                subtitle: Text(themeService.defaultQuality.label),
                trailing: const Icon(Icons.chevron_right, size: 20),
                onTap: () => _pickOption<PdfQuality>(
                  context,
                  items: PdfQuality.values,
                  selected: themeService.defaultQuality,
                  labelOf: (q) => q.label,
                  onSelect: themeService.setDefaultQuality,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        _buildSectionHeader(context, 'PENYIMPANAN & CACHE'),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              ListTile(
                title: const Text('Dokumen Tersimpan'),
                subtitle: Text('${viewModel.documents.length} dokumen'),
              ),
              const Divider(indent: 16, endIndent: 16),
              ListTile(
                title: const Text('Bersihkan Cache Sementara'),
                subtitle: const Text('Hapus berkas pratinjau yang tidak terpakai'),
                onTap: () async {
                  final count = await viewModel.clearTemporaryCache();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                          content: Text('Berhasil membersihkan $count berkas cache')),
                    );
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        _buildSectionHeader(context, 'INFORMASI APLIKASI'),
        const Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            title: Text('Versi Aplikasi'),
            subtitle: Text('ArchScan 1.0.0'),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  void _pickOption<T>(
    BuildContext context, {
    required List<T> items,
    required T selected,
    required String Function(T) labelOf,
    required void Function(T) onSelect,
  }) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: items
              .map((item) => ListTile(
                    title: Text(labelOf(item)),
                    trailing: selected == item
                        ? Icon(Icons.check,
                            color: ThemeService.instance.accentColor)
                        : null,
                    onTap: () {
                      onSelect(item);
                      Navigator.pop(ctx);
                    },
                  ))
              .toList(),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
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
