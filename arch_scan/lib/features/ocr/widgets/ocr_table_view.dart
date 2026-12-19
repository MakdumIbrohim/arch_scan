import 'package:flutter/material.dart';
import '../../../core/theme/arch_theme.dart';
import '../viewmodel/ocr_viewmodel.dart';

class OcrTableView extends StatelessWidget {
  final OcrViewModel viewModel;
  final VoidCallback onCopyTsv;
  final VoidCallback onExportCsv;

  const OcrTableView({
    super.key,
    required this.viewModel,
    required this.onCopyTsv,
    required this.onExportCsv,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tableData = viewModel.tableData;

    if (tableData.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.table_chart_outlined,
              size: 48,
              color: ArchTheme.textSecondary.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 12),
            const Text(
              'Tidak ada struktur tabel atau kolom yang terdeteksi.',
              style: TextStyle(color: ArchTheme.textSecondary, fontSize: 13),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Terdeteksi ${tableData.length} baris, ${tableData.first.length} kolom',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: ArchTheme.textSecondary,
              ),
            ),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: onCopyTsv,
                  icon: const Icon(Icons.copy, size: 14),
                  label: const Text('Salin Excel',
                      style: TextStyle(fontSize: 11)),
                  style: OutlinedButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: onExportCsv,
                  icon: const Icon(Icons.file_download, size: 14),
                  label: const Text('Ekspor .CSV',
                      style: TextStyle(fontSize: 11)),
                  style: ElevatedButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  ),
                ),
              ],
            ),
          ],
        ),
        const Divider(height: 16),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.vertical,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Table(
                defaultColumnWidth: const IntrinsicColumnWidth(),
                border: TableBorder.all(
                  color: theme.dividerColor.withValues(alpha: 0.7),
                  width: 1,
                ),
                children: tableData.asMap().entries.map((entry) {
                  final rowIdx = entry.key;
                  final row = entry.value;
                  final isHeader = rowIdx == 0;

                  return TableRow(
                    decoration: BoxDecoration(
                      color: isHeader
                          ? theme.colorScheme.primary.withValues(alpha: 0.12)
                          : (rowIdx % 2 == 0
                              ? Colors.transparent
                              : theme.colorScheme.surfaceContainerHighest
                                  .withValues(alpha: 0.2)),
                    ),
                    children: row.asMap().entries.map((cellEntry) {
                      final colIdx = cellEntry.key;
                      final val = cellEntry.value;
                      return InkWell(
                        onTap: () =>
                            _editCellDialog(context, rowIdx, colIdx, val),
                        child: Container(
                          constraints: const BoxConstraints(
                              minWidth: 70, maxWidth: 220),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                          child: Text(
                            val.isEmpty ? ' ' : val,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isHeader
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                }).toList(),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Ketuk sel tabel untuk mengedit isinya sebelum ekspor.',
          style: TextStyle(
            fontSize: 11,
            color: ArchTheme.textSecondary,
            fontStyle: FontStyle.italic,
          ),
        ),
      ],
    );
  }

  Future<void> _editCellDialog(
      BuildContext context, int row, int col, String currentVal) async {
    final ctrl = TextEditingController(text: currentVal);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit Sel [Baris ${row + 1}, Kolom ${col + 1}]'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(border: OutlineInputBorder()),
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
    if (updated != null && context.mounted) {
      viewModel.updateTableCell(row, col, updated);
      (context as Element).markNeedsBuild();
    }
  }
}
