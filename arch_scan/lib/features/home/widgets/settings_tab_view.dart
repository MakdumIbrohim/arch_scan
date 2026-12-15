import 'package:flutter/material.dart';
import '../../../core/bridge/arch_scan_bridge.dart';
import '../../../core/theme/arch_theme.dart';
import '../viewmodel/home_viewmodel.dart';

class SettingsTabView extends StatelessWidget {
  final HomeViewModel viewModel;

  const SettingsTabView({super.key, required this.viewModel});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final themeService = ThemeService.instance;
    final isDark = theme.brightness == Brightness.dark;
    final subColor =
        isDark ? ArchTheme.darkTextSecondary : ArchTheme.lightTextSecondary;
    final accent = theme.colorScheme.primary;
    final onSurface = theme.colorScheme.onSurface;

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
        _buildSectionTitle('Tampilan'),
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _LeadingIconBox(
                    icon: isDark
                        ? Icons.dark_mode_outlined
                        : Icons.light_mode_outlined,
                    color: accent,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Mode Gelap',
                          style: TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 14),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isDark
                              ? 'Tampilan gelap aktif'
                              : 'Tampilan terang aktif',
                          style: TextStyle(fontSize: 12, color: subColor),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: isDark,
                    activeThumbColor: Colors.white,
                    activeTrackColor: accent,
                    inactiveThumbColor: Colors.white,
                    inactiveTrackColor:
                        isDark ? ArchTheme.darkBorder : const Color(0xFFCBD5E1),
                    trackOutlineColor:
                        WidgetStateProperty.all(Colors.transparent),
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
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              const SizedBox(height: 10),
              Row(
                children: accentColors.map((color) {
                  final isSelected = themeService.accentColor == color;
                  return GestureDetector(
                    onTap: () => themeService.setAccentColor(color),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      margin: const EdgeInsets.only(right: 12),
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected
                              ? (isDark ? Colors.white : const Color(0xFF0F172A))
                              : Colors.transparent,
                          width: 2,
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
        const SizedBox(height: 22),

        _buildSectionTitle('Pemindaian & PDF'),
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _SettingsRow(
                icon: Icons.auto_awesome_outlined,
                iconColor: onSurface,
                title: 'Filter Pindaian Bawaan',
                subtitle: themeService.defaultFilter.label,
                subColor: subColor,
                onTap: () => _pickOption<ScanFilter>(
                  context,
                  items: ScanFilter.values,
                  selected: themeService.defaultFilter,
                  labelOf: (f) => f.label,
                  onSelect: themeService.setDefaultFilter,
                ),
              ),
              const Divider(indent: 58, endIndent: 16),
              _SettingsRow(
                icon: Icons.description_outlined,
                iconColor: onSurface,
                title: 'Ukuran Kertas PDF',
                subtitle: themeService.defaultPaperSize.label,
                subColor: subColor,
                onTap: () => _pickOption<PdfPaperSize>(
                  context,
                  items: PdfPaperSize.values,
                  selected: themeService.defaultPaperSize,
                  labelOf: (p) => p.label,
                  onSelect: themeService.setDefaultPaperSize,
                ),
              ),
              const Divider(indent: 58, endIndent: 16),
              _SettingsRow(
                icon: Icons.high_quality_outlined,
                iconColor: onSurface,
                title: 'Kualitas Ekspor PDF',
                subtitle: themeService.defaultQuality.label,
                subColor: subColor,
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
        const SizedBox(height: 22),

        _buildSectionTitle('Penyimpanan & Aplikasi'),
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _SettingsRow(
                icon: Icons.folder_outlined,
                iconColor: onSurface,
                title: 'Dokumen Tersimpan',
                subtitle: '${viewModel.documents.length} dokumen',
                subColor: subColor,
                showChevron: false,
              ),
              const Divider(indent: 58, endIndent: 16),
              _SettingsRow(
                icon: Icons.cleaning_services_outlined,
                iconColor: onSurface,
                title: 'Bersihkan Cache Sementara',
                subtitle: 'Hapus berkas pratinjau yang tidak terpakai',
                subColor: subColor,
                onTap: () async {
                  final count = await viewModel.clearTemporaryCache();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content:
                            Text('Berhasil membersihkan $count berkas cache'),
                      ),
                    );
                  }
                },
              ),
              const Divider(indent: 58, endIndent: 16),
              _SettingsRow(
                icon: Icons.info_outline,
                iconColor: onSurface,
                title: 'Versi Aplikasi',
                subtitle: 'ArchScan 1.0.0',
                subColor: subColor,
                showChevron: false,
              ),
            ],
          ),
        ),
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

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.1,
        ),
      ),
    );
  }
}

class _LeadingIconBox extends StatelessWidget {
  final IconData icon;
  final Color color;

  const _LeadingIconBox({required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: isDark ? ArchTheme.darkSurfaceMuted : ArchTheme.lightSurfaceMuted,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 19, color: color),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Color subColor;
  final bool showChevron;
  final VoidCallback? onTap;

  const _SettingsRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.subColor,
    this.showChevron = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            _LeadingIconBox(icon: icon, color: iconColor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: subColor),
                  ),
                ],
              ),
            ),
            if (showChevron)
              Icon(Icons.chevron_right, size: 18, color: subColor),
          ],
        ),
      ),
    );
  }
}
