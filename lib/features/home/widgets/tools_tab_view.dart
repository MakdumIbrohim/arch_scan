import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/theme/arch_theme.dart';
import '../../../data/document_repository.dart';
import '../../../models/document_model.dart';
import '../../../screens/camera_scan_screen.dart';
import '../../../screens/document_detail_screen.dart';
import '../../../screens/id_card_scan_screen.dart';
import '../../../screens/id_photo_screen.dart';
import '../../../screens/ocr_screen.dart';
import '../viewmodel/home_viewmodel.dart';

class ToolsTabView extends StatelessWidget {
  final HomeViewModel viewModel;
  final VoidCallback onOpenSignature;

  const ToolsTabView({
    super.key,
    required this.viewModel,
    required this.onOpenSignature,
  });

  @override
  Widget build(BuildContext context) {
    final tools = [
      (
        icon: Icons.picture_as_pdf_outlined,
        color: const Color(0xFFEF4444),
        title: 'Gabung Dokumen PDF',
        desc: 'Kombinasikan beberapa dokumen pindaian jadi satu berkas PDF',
      ),
      (
        icon: Icons.view_agenda_outlined,
        color: const Color(0xFFF59E0B),
        title: 'Ekspor Gambar Panjang (Long Stitch)',
        desc: 'Satukan seluruh halaman secara vertikal jadi 1 berkas gambar panjang',
      ),
      (
        icon: Icons.credit_card_outlined,
        color: const Color(0xFF8B5CF6),
        title: 'Scan Kartu ID 2 Sisi',
        desc: 'Gabung tampak depan dan belakang kartu identitas ke 1 lembar A4',
      ),
      (
        icon: Icons.portrait_outlined,
        color: const Color(0xFFEC4899),
        title: 'Pembuat Pas Foto & Paspor',
        desc: 'Cetak pas foto 2x3, 3x4, 4x6, & Paspor dalam lembar A4 siap cetak',
      ),
      (
        icon: Icons.edit_outlined,
        color: const Color(0xFF10B981),
        title: 'Tanda Tangan Digital',
        desc: 'Buat tanda tangan kanvas dan simpan untuk dokumen',
      ),
      (
        icon: Icons.branding_watermark_outlined,
        color: const Color(0xFF0D9488),
        title: 'Watermark Dokumen',
        desc: 'Bubuhkan watermark teks kustom pada berkas PDF pindaian',
      ),
      (
        icon: Icons.compress_outlined,
        color: const Color(0xFF2563EB),
        title: 'Kompresi Ukuran Dokumen',
        desc: 'Perkecil ukuran berkas PDF untuk keperluan kirim email/WA',
      ),
      (
        icon: Icons.qr_code_scanner_outlined,
        color: const Color(0xFF06B6D4),
        title: 'Scan QR & Barcode',
        desc: 'Pindai kode QR atau barcode produk dari kamera',
      ),
      (
        icon: Icons.text_snippet_outlined,
        color: const Color(0xFF3B82F6),
        title: 'Ekstraksi Teks (OCR)',
        desc: 'Ekstrak dan salin teks langsung dari foto dokumen pindaian',
      ),
    ];

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subColor =
        isDark ? ArchTheme.darkTextSecondary : ArchTheme.lightTextSecondary;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        const Text(
          'Pusat Alat Dokumen',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        ...tools.map((t) {
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              leading: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: t.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(t.icon, color: t.color, size: 22),
              ),
              title: Text(
                t.title,
                style:
                    const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              ),
              subtitle: Text(
                t.desc,
                style: TextStyle(fontSize: 12, color: subColor),
              ),
              trailing: Icon(Icons.chevron_right, size: 18, color: subColor),
              onTap: () => _handleToolTap(context, t.title),
            ),
          );
        }),
      ],
    );
  }

  Future<void> _handleToolTap(BuildContext context, String title) async {
    final docs = viewModel.visibleDocuments;
    if (title == 'Scan Kartu ID 2 Sisi') {
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => const IdCardScanScreen()));
    } else if (title == 'Pembuat Pas Foto & Paspor') {
      Navigator.push(
          context, MaterialPageRoute(builder: (_) => const IdPhotoScreen()));
    } else if (title == 'Tanda Tangan Digital') {
      onOpenSignature();
    } else if (title.contains('Gambar Panjang')) {
      if (docs.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Belum ada dokumen untuk digabung')),
        );
        return;
      }
      final selected = await showDialog<ScanDocument>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Pilih Dokumen'),
          children: docs
              .map((d) => SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, d),
                    child: Text('${d.title} (${d.pageCount} hal.)'),
                  ))
              .toList(),
        ),
      );
      if (selected != null) {
        final out = await DocumentRepository.instance.stitchLongImage(selected);
        if (out != null) {
          await SharePlus.instance.share(ShareParams(
            files: [XFile(out)],
            text: '${selected.title} (Gambar Panjang)',
          ));
        }
      }
    } else if (title == 'Gabung Dokumen PDF') {
      viewModel.setTabIndex(0);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Pilih dokumen yang ingin digabung menggunakan kotak ceklis di Beranda'),
        ),
      );
    } else if (title == 'Scan QR & Barcode') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const CameraScanScreen(initialMode: 'Kode QR'),
        ),
      );
    } else if (title.contains('Ekstraksi Teks')) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const OcrScreen()),
      );
    } else {
      if (docs.isNotEmpty) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => DocumentDetailScreen(documentId: docs.first.id),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Pindai dokumen terlebih dahulu untuk $title')),
        );
      }
    }
  }
}
