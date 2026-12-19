import 'package:camera/camera.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import '../features/camera/viewmodel/camera_scan_viewmodel.dart';
import '../features/camera/widgets/camera_controls.dart';
import '../features/camera/widgets/camera_overlays.dart';
import '../widgets/signature_pad.dart';
import 'batch_process_screen.dart';
import 'crop_screen.dart';
import 'erase_screen.dart';
import 'id_card_scan_screen.dart';

class CameraScanScreen extends StatefulWidget {
  final String? documentId;
  final String initialMode;

  const CameraScanScreen({
    super.key,
    this.documentId,
    this.initialMode = 'Scan',
  });

  @override
  State<CameraScanScreen> createState() => _CameraScanScreenState();
}

class _CameraScanScreenState extends State<CameraScanScreen>
    with WidgetsBindingObserver {
  late final CameraScanViewModel _viewModel;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _viewModel = CameraScanViewModel(initialMode: widget.initialMode);
    _viewModel.initialize();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _viewModel.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      _viewModel.onLifecycleChange(true);
    } else if (state == AppLifecycleState.resumed) {
      _viewModel.onLifecycleChange(false);
    }
  }

  Future<void> _cycleFlash() async {
    try {
      final label = await _viewModel.cycleFlashMode();
      if (label != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Flash: $label'),
            duration: const Duration(milliseconds: 700),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Flash tidak didukung: $e')),
        );
      }
    }
  }

  Future<void> _cycleResolution() async {
    final label = await _viewModel.cycleResolution();
    if (label != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Resolusi Kamera: $label'),
          duration: const Duration(milliseconds: 700),
        ),
      );
    }
  }

  Future<void> _onModeSelected(String mode) async {
    await _viewModel.switchMode(mode);
    if (!mounted) return;

    if (mode == 'Kartu ID') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const IdCardScanScreen()),
      ).then((_) {
        if (mounted) _viewModel.setActiveModeLabel('Scan');
      });
    } else if (mode == 'Tanda tangani') {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => const SignaturePadModal(),
      ).then((_) {
        if (mounted) _viewModel.setActiveModeLabel('Scan');
      });
    } else if (mode == 'Hapus Cerdas') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Mode Hapus Cerdas: Siap membersihkan dokumen otomatis.'),
          duration: Duration(seconds: 2),
        ),
      );
    } else if (mode == 'Buku') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Mode Buku: Foto 2 halaman sekaligus, otomatis dipisah menjadi 2 halaman scan.'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _captureImage() async {
    if (_viewModel.isTakingPicture) return;
    String? capturedPath = await _viewModel.takePictureRaw();
    if (capturedPath == null && _viewModel.controller == null) {
      final picked = await _picker.pickImage(source: ImageSource.camera);
      capturedPath = picked?.path;
    }
    if (capturedPath == null || !mounted) return;

    if (_viewModel.activeMode == 'Buku') {
      await _viewModel.turnOffTorchIfOn();
      final split = await _viewModel.splitBookCapture(capturedPath);
      if (split != null && mounted) {
        if (_viewModel.isBatchMode) {
          _viewModel.addToBatch(split);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Buku dipindai: 2 halaman (Kiri & Kanan) ditambahkan.'),
              duration: Duration(seconds: 2),
            ),
          );
        } else {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => BatchProcessScreen(
                imagePaths: split,
                documentId: widget.documentId,
              ),
            ),
          );
        }
        return;
      }
    }

    if (_viewModel.isBatchMode) {
      _viewModel.addToBatch([capturedPath]);
      return;
    }

    await _viewModel.turnOffTorchIfOn();
    if (!mounted) return;

    if (_viewModel.activeMode == 'Hapus Cerdas') {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => EraseScreen(
            imagePath: capturedPath!,
            onImageSaved: (savedPath) {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => CropScreen(
                    imagePath: savedPath,
                    documentId: widget.documentId,
                  ),
                ),
              );
            },
          ),
        ),
      );
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => CropScreen(
            imagePath: capturedPath!,
            documentId: widget.documentId,
          ),
        ),
      );
    }
  }

  Future<void> _pickFromGallery() async {
    if (_viewModel.activeMode == 'Kode QR') {
      final picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked == null || !mounted) return;
      try {
        final found = await _viewModel.analyzeQrFromImagePath(picked.path);
        if (!found && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content:
                  Text('Tidak ada Kode QR / Barcode terdeteksi pada gambar'),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal memindai QR dari gambar: $e')),
          );
        }
      }
      return;
    }

    if (_viewModel.isBatchMode) {
      final pickedList = await _picker.pickMultiImage();
      if (pickedList.isEmpty || !mounted) return;
      _viewModel.addToBatch(pickedList.map((e) => e.path).toList());
    } else {
      final picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked == null || !mounted) return;
      await _viewModel.turnOffTorchIfOn();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => CropScreen(
            imagePath: picked.path,
            documentId: widget.documentId,
          ),
        ),
      );
    }
  }

  Future<void> _finishBatch() async {
    if (_viewModel.batchQueue.isEmpty) return;
    await _viewModel.turnOffTorchIfOn();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => BatchProcessScreen(
          imagePaths: List.from(_viewModel.batchQueue),
          documentId: widget.documentId,
        ),
      ),
    );
  }

  void _showCameraSettingsMenu() {
    final accent = Theme.of(context).colorScheme.primary;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF18181B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Pengaturan Kamera',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(
                  _viewModel.autoEnhance
                      ? Icons.auto_awesome
                      : Icons.auto_awesome_outlined,
                  color: accent,
                ),
                title: const Text('Penyempurnaan Otomatis (Magic Color)',
                    style: TextStyle(color: Colors.white, fontSize: 14)),
                trailing: Switch(
                  value: _viewModel.autoEnhance,
                  activeThumbColor: accent,
                  onChanged: (val) {
                    _viewModel.toggleAutoEnhance(val);
                    Navigator.pop(ctx);
                  },
                ),
              ),
              ListTile(
                leading: const Icon(Icons.crop_free, color: Colors.white70),
                title: const Text('Preview Crop Langsung',
                    style: TextStyle(color: Colors.white, fontSize: 14)),
                trailing: Switch(
                  value: _viewModel.showLiveEdgePreview,
                  activeThumbColor: accent,
                  onChanged: (val) async {
                    await _viewModel.setShowLiveEdgePreview(val);
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                ),
              ),
              ListTile(
                leading: const Icon(Icons.hd_outlined, color: Colors.white70),
                title: const Text('Kualitas Bidik',
                    style: TextStyle(color: Colors.white, fontSize: 14)),
                subtitle: Text(
                  _viewModel.currentResolution == ResolutionPreset.veryHigh
                      ? 'Ultra High'
                      : 'High',
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _cycleResolution();
                },
              ),
              ListTile(
                leading: const Icon(Icons.refresh, color: Colors.white70),
                title: const Text('Reset Pengaturan Kamera',
                    style: TextStyle(color: Colors.white, fontSize: 14)),
                onTap: () {
                  _viewModel.resetSettings();
                  Navigator.pop(ctx);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAllFeaturesModal() {
    final accent = Theme.of(context).colorScheme.primary;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF18181B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Alat Pemindaian',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              GridView.count(
                shrinkWrap: true,
                crossAxisCount: 4,
                mainAxisSpacing: 16,
                crossAxisSpacing: 8,
                children: [
                  _featureIcon(Icons.document_scanner, 'Dokumen', accent, () {
                    Navigator.pop(ctx);
                    _onModeSelected('Scan');
                  }),
                  _featureIcon(Icons.qr_code_scanner, 'Kode QR', accent, () {
                    Navigator.pop(ctx);
                    _onModeSelected('Kode QR');
                  }),
                  _featureIcon(Icons.credit_card, 'Kartu ID', accent, () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const IdCardScanScreen()),
                    );
                  }),
                  _featureIcon(Icons.menu_book_outlined, 'Buku', accent, () {
                    Navigator.pop(ctx);
                    _onModeSelected('Buku');
                  }),
                  _featureIcon(Icons.upload_file, 'Impor File', accent,
                      () async {
                    Navigator.pop(ctx);
                    final files = await FilePicker.pickFiles(
                      type: FileType.custom,
                      allowedExtensions: ['jpg', 'jpeg', 'png'],
                    );
                    if (files.isNotEmpty &&
                        files.first.path != null &&
                        mounted) {
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(
                          builder: (_) => CropScreen(
                            imagePath: files.first.path!,
                            documentId: widget.documentId,
                          ),
                        ),
                      );
                    }
                  }),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _featureIcon(
      IconData icon, String label, Color accent, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFF27272A),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: accent, size: 24),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 11),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              if (_viewModel.activeMode == 'Kode QR' &&
                  _viewModel.qrController != null) ...[
                Positioned.fill(
                  child: MobileScanner(
                    controller: _viewModel.qrController!,
                    onDetect: (capture) {
                      HapticFeedback.mediumImpact();
                      _viewModel.onQrDetect(capture);
                    },
                    errorBuilder: (ctx, err) => Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.qr_code_scanner,
                              size: 48, color: Colors.white54),
                          const SizedBox(height: 12),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 24.0),
                            child: Text(
                              'Kamera QR langsung tidak tersedia di perangkat ini.\nGunakan "Pilih dari Galeri" untuk memindai gambar QR.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: Colors.white70, fontSize: 13),
                            ),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: _pickFromGallery,
                            icon: const Icon(Icons.photo_library),
                            label: const Text('Pilih dari Galeri'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                QrOverlayView(
                  qrResult: _viewModel.qrResult,
                  accentColor: accent,
                  onScanAgain: _viewModel.clearQrResult,
                ),
              ] else if (_viewModel.isCameraInitialized &&
                  _viewModel.controller != null) ...[
                Positioned.fill(
                  child: CameraPreview(_viewModel.controller!),
                ),
                if (_viewModel.showLiveEdgePreview &&
                    _viewModel.liveCorners != null &&
                    (_viewModel.activeMode == 'Scan' ||
                        _viewModel.activeMode == 'Buku'))
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: LiveQuadOverlayPainter(
                          corners: _viewModel.liveCorners!,
                          accentColor: accent,
                        ),
                      ),
                    ),
                  ),
              ] else if (_viewModel.permissionDenied)
                Center(
                  child: Container(
                    margin: const EdgeInsets.all(24),
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.camera_alt_outlined,
                            size: 54, color: accent),
                        const SizedBox(height: 16),
                        const Text(
                          'Izin Kamera Diperlukan',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'ArchScan memerlukan izin kamera agar dapat memindai dokumen secara langsung.',
                          textAlign: TextAlign.center,
                          style:
                              TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                        const SizedBox(height: 20),
                        ElevatedButton.icon(
                          onPressed: () async {
                            final res = await Permission.camera.request();
                            if (res.isGranted) {
                              _viewModel.initCameraWithPermission();
                            } else if (res.isPermanentlyDenied) {
                              await openAppSettings();
                            }
                          },
                          icon: const Icon(Icons.settings),
                          label: const Text('Beri Izin Kamera'),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_viewModel.errorMessage != null) ...[
                        const Icon(Icons.videocam_off_outlined,
                            size: 48, color: Colors.white54),
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24.0),
                          child: Text(
                            _viewModel.errorMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 13),
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _pickFromGallery,
                          icon: const Icon(Icons.photo_library),
                          label: const Text('Pilih dari Galeri'),
                        ),
                      ] else ...[
                        CircularProgressIndicator(color: accent),
                        const SizedBox(height: 16),
                        const Text(
                          'Membuka kamera hardware...',
                          style:
                              TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                      ],
                    ],
                  ),
                ),

              CameraTopBar(
                viewModel: _viewModel,
                accentColor: accent,
                onClose: () => Navigator.of(context).pop(),
                onCycleFlash: _cycleFlash,
                onToggleEnhance: () {
                  _viewModel.toggleAutoEnhance();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(_viewModel.autoEnhance
                          ? 'Penyempurnaan Otomatis: AKTIF'
                          : 'Penyempurnaan Otomatis: NONAKTIF'),
                      duration: const Duration(milliseconds: 700),
                    ),
                  );
                },
                onCycleResolution: _cycleResolution,
                onOpenSettings: _showCameraSettingsMenu,
              ),

              if (_viewModel.activeMode == 'Buku')
                BookModeGuideOverlay(accentColor: accent),

              CameraBottomDock(
                viewModel: _viewModel,
                accentColor: accent,
                onSelectMode: _onModeSelected,
                onShowFeatures: _showAllFeaturesModal,
                onCapture: _captureImage,
                onPickGallery: _pickFromGallery,
                onFinishBatch: _finishBatch,
              ),
            ],
          ),
        );
      },
    );
  }
}
