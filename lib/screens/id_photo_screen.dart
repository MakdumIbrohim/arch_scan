import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';
import '../core/bridge/arch_scan_bridge.dart';
import '../core/theme/arch_theme.dart';

class IdPhotoPreset {
  final String label;
  final double widthMm;
  final double heightMm;
  const IdPhotoPreset(this.label, this.widthMm, this.heightMm);
}

class IdPhotoScreen extends StatefulWidget {
  const IdPhotoScreen({super.key});

  @override
  State<IdPhotoScreen> createState() => _IdPhotoScreenState();
}

class _IdPhotoScreenState extends State<IdPhotoScreen> {
  static const _presets = [
    IdPhotoPreset('2x3 cm', 20, 30),
    IdPhotoPreset('3x4 cm', 30, 40),
    IdPhotoPreset('4x6 cm', 40, 60),
    IdPhotoPreset('Paspor (35x45 mm)', 35, 45),
  ];

  static const _bgOptions = <String, Color?>{
    'Asli': null,
    'Merah': Color(0xFFDC2626),
    'Biru': Color(0xFF2563EB),
    'Putih': Color(0xFFFFFFFF),
  };

  final ImagePicker _picker = ImagePicker();
  String? _photoPath;
  IdPhotoPreset _selectedPreset = _presets[1]; // 3x4 default
  String _selectedBg = 'Asli';
  int _copyCount = 6;
  bool _isGenerating = false;

  Future<void> _pickPhoto(ImageSource source) async {
    final picked = await _picker.pickImage(source: source);
    if (picked != null && mounted) {
      setState(() => _photoPath = picked.path);
    }
  }

  Future<void> _generateAndShareSheet() async {
    if (_photoPath == null) return;
    setState(() => _isGenerating = true);

    try {
      final bytes = await File(_photoPath!).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final srcImage = frame.image;

      // Render A4 sheet at 150 DPI (1240 x 1754 px -> 210 x 297 mm)
      const double sheetW = 1240;
      const double sheetH = 1754;
      const double pxPerMm = sheetW / 210.0;

      final tileW = _selectedPreset.widthMm * pxPerMm;
      final tileH = _selectedPreset.heightMm * pxPerMm;
      const double gap = 24.0;
      const double margin = 60.0;

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(
        recorder,
        const Rect.fromLTWH(0, 0, sheetW, sheetH),
      );

      // White A4 paper background
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, sheetW, sheetH),
        Paint()..color = Colors.white,
      );

      // Compute center-cropped source rect matching target aspect ratio
      final targetAspect = tileW / tileH;
      final srcAspect = srcImage.width / srcImage.height;
      Rect srcRect;
      if (srcAspect > targetAspect) {
        final cropW = srcImage.height * targetAspect;
        final dx = (srcImage.width - cropW) / 2.0;
        srcRect = Rect.fromLTWH(dx, 0, cropW, srcImage.height.toDouble());
      } else {
        final cropH = srcImage.width / targetAspect;
        final dy = (srcImage.height - cropH) / 2.0;
        srcRect = Rect.fromLTWH(0, dy, srcImage.width.toDouble(), cropH);
      }

      final borderPaint = Paint()
        ..color = const Color(0xFFCBD5E1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;

      final bgColor = _bgOptions[_selectedBg];

      double x = margin;
      double y = margin;
      for (int i = 0; i < _copyCount; i++) {
        if (x + tileW > sheetW - margin) {
          x = margin;
          y += tileH + gap;
        }
        if (y + tileH > sheetH - margin) {
          break;
        }

        final dstRect = Rect.fromLTWH(x, y, tileW, tileH);
        if (bgColor != null) {
          canvas.drawRect(dstRect, Paint()..color = bgColor);
        }
        canvas.drawImageRect(srcImage, srcRect, dstRect, Paint());
        canvas.drawRect(dstRect, borderPaint);

        x += tileW + gap;
      }

      final picture = recorder.endRecording();
      final outImg = await picture.toImage(sheetW.toInt(), sheetH.toInt());
      final pngData = await outImg.toByteData(format: ui.ImageByteFormat.png);
      if (pngData == null) throw Exception('Gagal merender lembar pas foto');

      final tempDir = await getTemporaryDirectory();
      final id = const Uuid().v4();
      final sheetImgPath = '${tempDir.path}/id_photo_sheet_$id.png';
      final pdfOutPath = '${tempDir.path}/pas_foto_$id.pdf';

      await File(sheetImgPath).writeAsBytes(pngData.buffer.asUint8List());

      final ok = ArchScanBridge.instance.generateConfiguredPdf(
        pages: [PageSpecData(imagePath: sheetImgPath)],
        settings: const PdfSettings(
          paperSize: PdfPaperSize.a4,
          quality: PdfQuality.high,
        ),
        outputPdfPath: pdfOutPath,
      );

      if (mounted) {
        setState(() => _isGenerating = false);
        if (ok) {
          await SharePlus.instance.share(
            ShareParams(
              files: [XFile(pdfOutPath)],
              text:
                  'Pas Foto ${_selectedPreset.label} ($_copyCount lembar) - ArchScan',
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Gagal membuat PDF pas foto')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isGenerating = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bgColor = _bgOptions[_selectedBg];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pembuat Pas Foto & Paspor'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Photo Preview
          Container(
            height: 240,
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.dividerColor),
            ),
            child: _photoPath == null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.portrait_outlined,
                          size: 56,
                          color: ArchTheme.textSecondary.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Pilih foto wajah untuk membuat lembar pas foto siap cetak',
                          style: TextStyle(color: ArchTheme.textSecondary, fontSize: 12),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                : Center(
                    child: AspectRatio(
                      aspectRatio:
                          _selectedPreset.widthMm / _selectedPreset.heightMm,
                      child: Container(
                        margin: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: bgColor ?? Colors.transparent,
                          border: Border.all(
                            color: bgColor ?? theme.colorScheme.primary,
                            width: bgColor != null ? 4 : 2,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.file(
                          File(_photoPath!),
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickPhoto(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: const Text('Kamera'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickPhoto(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Galeri'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          const Text(
            'Ukuran Pas Foto',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _presets.map((p) {
              final sel = _selectedPreset == p;
              return ChoiceChip(
                label: Text(p.label),
                selected: sel,
                onSelected: (_) => setState(() => _selectedPreset = p),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          const Text(
            'Bingkai / Latar',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _bgOptions.keys.map((name) {
              final sel = _selectedBg == name;
              return ChoiceChip(
                label: Text(name),
                selected: sel,
                onSelected: (_) => setState(() => _selectedBg = name),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          const Text(
            'Jumlah Cetak di Kertas A4',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [4, 6, 8, 12].map((count) {
              final sel = _copyCount == count;
              return ChoiceChip(
                label: Text('$count Foto'),
                selected: sel,
                onSelected: (_) => setState(() => _copyCount = count),
              );
            }).toList(),
          ),
          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: (_photoPath == null || _isGenerating)
                  ? null
                  : _generateAndShareSheet,
              icon: _isGenerating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.picture_as_pdf),
              label: Text(
                _isGenerating
                    ? 'Membuat Lembar A4...'
                    : 'Buat & Bagikan PDF Pas Foto',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
