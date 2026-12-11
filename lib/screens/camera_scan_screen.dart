import 'package:camera/camera.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import '../core/bridge/arch_scan_bridge.dart';
import '../widgets/signature_pad.dart';
import 'crop_screen.dart';
import 'batch_process_screen.dart';
import 'id_card_scan_screen.dart';
import 'erase_screen.dart';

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
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  bool _isCameraInitialized = false;
  bool _permissionDenied = false;
  String? _errorMessage;

  final ImagePicker _picker = ImagePicker();
  final List<String> _batchQueue = [];
  bool _isBatchMode = true; // Default: 'Beberapa Halaman' as in CamScanner reference
  FlashMode _flashMode = FlashMode.off;
  bool _isTakingPicture = false;
  bool _autoEnhance = true;
  bool _showLiveEdgePreview = true;
  bool _isDetectingFrame = false;
  int _lastDetectMs = 0;
  List<Point2D>? _liveCorners;
  MobileScannerController? _qrController;
  String? _qrResult;
  ResolutionPreset _currentResolution = ResolutionPreset.veryHigh;
  String _activeMode = 'Scan'; // 'Kode QR', 'Tanda tangani', 'Scan', 'Hapus Cerdas', 'Kartu ID'

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.initialMode == 'Kode QR') {
      _activeMode = 'Kode QR';
      _qrController = MobileScannerController(
        detectionSpeed: DetectionSpeed.normal,
        facing: CameraFacing.back,
        torchEnabled: false,
      );
    } else {
      _activeMode = widget.initialMode;
      _initCameraWithPermission();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    _qrController?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final CameraController? cameraController = _controller;
    if (cameraController == null || !cameraController.value.isInitialized) {
      return;
    }

    if (state == AppLifecycleState.inactive) {
      cameraController.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initCameraController(cameraController.description);
    }
  }

  Future<void> _initCameraWithPermission() async {
    try {
      final status = await Permission.camera.request();
      if (status.isDenied || status.isPermanentlyDenied) {
        if (mounted) {
          setState(() {
            _permissionDenied = true;
            _errorMessage = 'Izin kamera belum diberikan.';
          });
        }
        return;
      }
    } catch (e) {
      // Graceful fallback if permission_handler plugin is not registered on desktop/linux
    }

    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        if (mounted) {
          setState(() {
            _errorMessage = 'Tidak ada hardware kamera terdeteksi.';
          });
        }
        return;
      }

      final rearCamera = _cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => _cameras.first,
      );

      await _initCameraController(rearCamera);
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage =
              'Kamera langsung tidak tersedia di perangkat ini.\nGunakan "Pilih dari Galeri" untuk memindai.';
        });
      }
    }
  }

  Future<void> _initCameraController(CameraDescription description) async {
    final controller = CameraController(
      description,
      _currentResolution,
      enableAudio: false,
    );

    _controller = controller;

    try {
      await controller.initialize();
      await controller.setFlashMode(_flashMode);
      if (mounted) {
        setState(() {
          _isCameraInitialized = true;
          _permissionDenied = false;
          _errorMessage = null;
        });
        _startLiveEdgeStream();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage =
              'Kamera langsung tidak tersedia di perangkat ini.\nGunakan "Pilih dari Galeri" untuk memindai.';
        });
      }
    }
  }

  Future<void> _cycleFlashMode() async {
    if (_activeMode == 'Kode QR' && _qrController != null) {
      try {
        await _qrController!.toggleTorch();
        if (mounted) {
          setState(() {
            _flashMode =
                _flashMode == FlashMode.torch ? FlashMode.off : FlashMode.torch;
          });
        }
      } catch (_) {}
      return;
    }
    if (_controller == null || !_controller!.value.isInitialized) return;
    try {
      FlashMode next;
      switch (_flashMode) {
        case FlashMode.off:
          next = FlashMode.torch;
          break;
        case FlashMode.torch:
          next = FlashMode.auto;
          break;
        case FlashMode.auto:
          next = FlashMode.always;
          break;
        default:
          next = FlashMode.off;
          break;
      }
      await _controller!.setFlashMode(next);
      if (mounted) {
        setState(() => _flashMode = next);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Flash: ${next.name.toUpperCase()}'),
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
    if (_controller == null) return;
    ResolutionPreset next;
    String label;
    if (_currentResolution == ResolutionPreset.veryHigh ||
        _currentResolution == ResolutionPreset.max) {
      next = ResolutionPreset.high;
      label = 'HD (Standard)';
    } else {
      next = ResolutionPreset.veryHigh;
      label = 'HD+ (Ultra Clear)';
    }

    setState(() => _currentResolution = next);
    await _initCameraController(_controller!.description);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Resolusi Kamera: $label'),
          duration: const Duration(milliseconds: 700),
        ),
      );
    }
  }

  void _showCameraSettingsMenu() {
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
                  _autoEnhance ? Icons.auto_awesome : Icons.auto_awesome_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: const Text('Penyempurnaan Otomatis (Magic Color)',
                    style: TextStyle(color: Colors.white, fontSize: 14)),
                trailing: Switch(
                  value: _autoEnhance,
                  activeThumbColor: Theme.of(context).colorScheme.primary,
                  onChanged: (val) {
                    setState(() => _autoEnhance = val);
                    Navigator.pop(ctx);
                  },
                ),
              ),
              ListTile(
                leading: const Icon(Icons.crop_free, color: Colors.white70),
                title: const Text('Preview Crop Langsung',
                    style: TextStyle(color: Colors.white, fontSize: 14)),
                trailing: Switch(
                  value: _showLiveEdgePreview,
                  activeThumbColor: Theme.of(context).colorScheme.primary,
                  onChanged: (val) async {
                    setState(() {
                      _showLiveEdgePreview = val;
                      if (!val) _liveCorners = null;
                    });
                    if (val) {
                      await _startLiveEdgeStream();
                    } else {
                      await _stopLiveEdgeStream();
                    }
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                ),
              ),
              ListTile(
                leading: const Icon(Icons.hd_outlined, color: Colors.white70),
                title: const Text('Kualitas Bidik',
                    style: TextStyle(color: Colors.white, fontSize: 14)),
                subtitle: Text(
                  _currentResolution == ResolutionPreset.veryHigh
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
                  setState(() {
                    _autoEnhance = true;
                    _currentResolution = ResolutionPreset.veryHigh;
                  });
                  Navigator.pop(ctx);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _captureImage() async {
    if (_isTakingPicture) return;

    String? capturedPath;

    if (_controller != null && _controller!.value.isInitialized) {
      try {
        setState(() => _isTakingPicture = true);
        await _stopLiveEdgeStream();
        final XFile file = await _controller!.takePicture();
        capturedPath = file.path;
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal mengambil foto: $e')),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _isTakingPicture = false);
          _startLiveEdgeStream();
        }
      }
    } else {
      final picked = await _picker.pickImage(source: ImageSource.camera);
      capturedPath = picked?.path;
    }

    if (capturedPath == null || !mounted) return;

    if (_activeMode == 'Buku') {
      if (_flashMode == FlashMode.torch && _controller != null) {
        try {
          await _controller!.setFlashMode(FlashMode.off);
        } catch (_) {}
      }

      final appDir = await getTemporaryDirectory();
      final ts = DateTime.now().millisecondsSinceEpoch;
      final leftPath = '${appDir.path}/book_left_$ts.jpg';
      final rightPath = '${appDir.path}/book_right_$ts.jpg';

      final splitOk = ArchScanBridge.instance.splitBook(
        inputPath: capturedPath,
        leftOutputPath: leftPath,
        rightOutputPath: rightPath,
        splitRatio: 0.5,
      );

      if (splitOk) {
        if (_isBatchMode) {
          setState(() {
            _batchQueue.add(leftPath);
            _batchQueue.add(rightPath);
          });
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
                imagePaths: [leftPath, rightPath],
                documentId: widget.documentId,
              ),
            ),
          );
        }
        return;
      }
    }

    if (_isBatchMode) {
      setState(() {
        _batchQueue.add(capturedPath!);
      });
    } else if (_activeMode == 'Hapus Cerdas') {
      if (_flashMode == FlashMode.torch && _controller != null) {
        try {
          await _controller!.setFlashMode(FlashMode.off);
        } catch (_) {}
      }
      if (!mounted) return;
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
      if (_flashMode == FlashMode.torch && _controller != null) {
        try {
          await _controller!.setFlashMode(FlashMode.off);
        } catch (_) {}
      }
      if (!mounted) return;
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

  void _onQrDetect(BarcodeCapture capture) {
    if (_qrResult != null || _activeMode != 'Kode QR') return;
    for (final barcode in capture.barcodes) {
      final rawVal = barcode.rawValue ?? barcode.displayValue;
      if (rawVal != null && rawVal.trim().isNotEmpty) {
        HapticFeedback.mediumImpact();
        setState(() => _qrResult = rawVal.trim());
        break;
      }
    }
  }

  Future<void> _pickFromGallery() async {
    if (_activeMode == 'Kode QR') {
      final picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked == null || !mounted) return;
      try {
        final capture = await _qrController?.analyzeImage(picked.path);
        if (capture != null && capture.barcodes.isNotEmpty) {
          final rawVal = capture.barcodes.first.rawValue ??
              capture.barcodes.first.displayValue;
          if (rawVal != null && rawVal.trim().isNotEmpty) {
            setState(() => _qrResult = rawVal.trim());
            return;
          }
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Tidak ada Kode QR / Barcode terdeteksi pada gambar'),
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

    if (_isBatchMode) {
      final pickedList = await _picker.pickMultiImage();
      if (pickedList.isEmpty || !mounted) return;
      setState(() {
        _batchQueue.addAll(pickedList.map((e) => e.path));
      });
    } else {
      final picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked == null || !mounted) return;
      if (_flashMode == FlashMode.torch && _controller != null) {
        try {
          await _controller!.setFlashMode(FlashMode.off);
        } catch (_) {}
      }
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

  Future<void> _importDocumentFiles() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      );

      if (files.isEmpty || !mounted) return;
      final validPaths = files.map((f) => f.path).whereType<String>().toList();

      final imagePaths = validPaths.where((p) {
        final ext = p.split('.').last.toLowerCase();
        return ['jpg', 'jpeg', 'png'].contains(ext);
      }).toList();

      if (imagePaths.isNotEmpty) {
        if (_isBatchMode) {
          setState(() {
            _batchQueue.addAll(imagePaths);
          });
        } else {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => CropScreen(
                imagePath: imagePaths.first,
                documentId: widget.documentId,
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memilih dokumen: $e')),
        );
      }
    }
  }

  void _finishBatch() {
    if (_batchQueue.isEmpty) return;
    if (_flashMode == FlashMode.torch && _controller != null) {
      try {
        _controller!.setFlashMode(FlashMode.off);
      } catch (_) {}
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => BatchProcessScreen(
          imagePaths: List.from(_batchQueue),
          documentId: widget.documentId,
        ),
      ),
    );
  }

  void _showAllFeaturesModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF18181B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Semua Fitur Pindai',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 16),
              GridView.count(
                shrinkWrap: true,
                crossAxisCount: 4,
                mainAxisSpacing: 16,
                crossAxisSpacing: 12,
                children: [
                    _buildFeatureIcon(
                    icon: Icons.description_outlined,
                    label: 'Impor Dokumen',
                    onTap: () {
                      Navigator.pop(ctx);
                      _importDocumentFiles();
                    },
                  ),
                  _buildFeatureIcon(
                    icon: Icons.document_scanner,
                    label: 'Scan Dokumen',
                    onTap: () {
                      Navigator.pop(ctx);
                      setState(() => _activeMode = 'Scan');
                    },
                  ),
                  _buildFeatureIcon(
                    icon: Icons.qr_code_scanner,
                    label: 'Kode QR',
                    onTap: () {
                      Navigator.pop(ctx);
                      _onModeSelected('Kode QR');
                    },
                  ),
                  _buildFeatureIcon(
                    icon: Icons.credit_card,
                    label: 'Kartu ID',
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const IdCardScanScreen()),
                      );
                    },
                  ),
                  _buildFeatureIcon(
                    icon: Icons.draw_outlined,
                    label: 'Tanda Tangan',
                    onTap: () {
                      Navigator.pop(ctx);
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => const SignaturePadModal(),
                      );
                    },
                  ),
                  _buildFeatureIcon(
                    icon: Icons.auto_stories,
                    label: 'Mode Buku',
                    onTap: () {
                      Navigator.pop(ctx);
                      _onModeSelected('Buku');
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureIcon({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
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
            child: Icon(icon, color: Theme.of(context).colorScheme.primary, size: 24),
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

  Future<void> _onModeSelected(String mode) async {
    if (mode == _activeMode) return;
    final prevMode = _activeMode;
    setState(() => _activeMode = mode);

    if (mode == 'Kode QR') {
      await _stopLiveEdgeStream();
      await _controller?.dispose();
      _controller = null;
      if (mounted) {
        setState(() {
          _isCameraInitialized = false;
          _liveCorners = null;
          _qrResult = null;
          _qrController = MobileScannerController(
            detectionSpeed: DetectionSpeed.normal,
            facing: CameraFacing.back,
            torchEnabled: _flashMode == FlashMode.torch,
          );
        });
      }
      return;
    }

    if (prevMode == 'Kode QR') {
      await _qrController?.dispose();
      _qrController = null;
      _qrResult = null;
      await _initCameraWithPermission();
      if (!mounted) return;
    }

    if (mode == 'Kartu ID') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const IdCardScanScreen()),
      ).then((_) {
        if (mounted) setState(() => _activeMode = 'Scan');
      });
    } else if (mode == 'Tanda tangani') {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => const SignaturePadModal(),
      ).then((_) {
        if (mounted) setState(() => _activeMode = 'Scan');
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
          content: Text('Mode Buku: Foto 2 halaman sekaligus, otomatis dipisah menjadi 2 halaman scan.'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _startLiveEdgeStream() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized || !_showLiveEdgePreview) {
      return;
    }
    if (ctrl.value.isStreamingImages) return;
    try {
      await ctrl.startImageStream(_onCameraFrame);
    } catch (_) {
      // Image stream may not be supported on some desktop webcams
    }
  }

  Future<void> _stopLiveEdgeStream() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    if (!ctrl.value.isStreamingImages) return;
    try {
      await ctrl.stopImageStream();
    } catch (_) {}
  }

  void _onCameraFrame(CameraImage image) {
    if (!mounted ||
        !_showLiveEdgePreview ||
        _isTakingPicture ||
        _isDetectingFrame) {
      return;
    }
    if (_activeMode != 'Scan' && _activeMode != 'Buku') return;

    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastDetectMs < 320) return;
    _lastDetectMs = now;

    if (image.planes.isEmpty) return;
    _isDetectingFrame = true;

    try {
      final yPlane = image.planes[0];
      final srcW = image.width;
      final srcH = image.height;
      final rowStride = yPlane.bytesPerRow;
      final bytes = yPlane.bytes;

      // Downsample to ~120px on the shorter side for ultra-fast detection
      final step = (srcW > srcH ? srcW / 140 : srcH / 140).ceil().clamp(1, 12);
      final dstW = (srcW ~/ step).clamp(16, 200);
      final dstH = (srcH ~/ step).clamp(16, 200);

      final sensorOrientation =
          _controller?.description.sensorOrientation ?? 0;
      final luma = Uint8List(dstW * dstH);

      // Copy and rotate into upright display orientation if sensor is 90/270
      if (sensorOrientation == 90) {
        final rotLuma = Uint8List(dstW * dstH);
        for (int dy = 0; dy < dstH; dy++) {
          final sy = dy * step;
          final rowOffset = sy * rowStride;
          for (int dx = 0; dx < dstW; dx++) {
            final sx = dx * step;
            final val = bytes[rowOffset + sx];
            // Rotate 90 CW: (dx, dy) -> (dstH - 1 - dy, dx) in (dstH x dstW)
            final rx = dstH - 1 - dy;
            final ry = dx;
            rotLuma[ry * dstH + rx] = val;
          }
        }
        final detected = ArchScanBridge.instance
            .detectCornersFromLuma(rotLuma, dstH, dstW);
        _updateLiveCorners(detected);
      } else if (sensorOrientation == 270) {
        final rotLuma = Uint8List(dstW * dstH);
        for (int dy = 0; dy < dstH; dy++) {
          final sy = dy * step;
          final rowOffset = sy * rowStride;
          for (int dx = 0; dx < dstW; dx++) {
            final sx = dx * step;
            final val = bytes[rowOffset + sx];
            final rx = dy;
            final ry = dstW - 1 - dx;
            rotLuma[ry * dstH + rx] = val;
          }
        }
        final detected = ArchScanBridge.instance
            .detectCornersFromLuma(rotLuma, dstH, dstW);
        _updateLiveCorners(detected);
      } else {
        for (int dy = 0; dy < dstH; dy++) {
          final sy = dy * step;
          final rowOffset = sy * rowStride;
          for (int dx = 0; dx < dstW; dx++) {
            luma[dy * dstW + dx] = bytes[rowOffset + dx * step];
          }
        }
        final detected =
            ArchScanBridge.instance.detectCornersFromLuma(luma, dstW, dstH);
        _updateLiveCorners(detected);
      }
    } catch (_) {
      // Ignore transient frame errors
    } finally {
      _isDetectingFrame = false;
    }
  }

  void _updateLiveCorners(List<Point2D>? detected) {
    if (detected == null || detected.length != 4 || !mounted) return;
    setState(() {
      if (_liveCorners == null || _liveCorners!.length != 4) {
        _liveCorners = detected;
      } else {
        // Smooth exponential moving average so the crop preview glides smoothly
        const alpha = 0.45;
        _liveCorners = List.generate(4, (i) {
          final old = _liveCorners![i];
          final cur = detected[i];
          return Point2D(
            old.x + (cur.x - old.x) * alpha,
            old.y + (cur.y - old.y) * alpha,
          );
        });
      }
    });
  }

  IconData _getFlashIcon() {
    switch (_flashMode) {
      case FlashMode.torch:
        return Icons.flash_on;
      case FlashMode.auto:
        return Icons.flash_auto;
      case FlashMode.always:
        return Icons.flashlight_on;
      default:
        return Icons.flash_off;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tealAccent = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Live hardware camera preview OR embedded QR Scanner
          if (_activeMode == 'Kode QR' && _qrController != null) ...[
            Positioned.fill(
              child: MobileScanner(
                controller: _qrController!,
                onDetect: _onQrDetect,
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
                          style: TextStyle(color: Colors.white70, fontSize: 13),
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
            // Centered QR Reticle inside CameraScanScreen
            Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 110),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 220,
                      height: 220,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _qrResult != null ? tealAccent : Colors.white,
                          width: 2.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_qrResult == null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: const Text(
                          'Arahkan kamera ke Kode QR / Barcode',
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_qrResult != null)
              Positioned(
                bottom: 170,
                left: 20,
                right: 20,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xF0111827),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: tealAccent, width: 1.2),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Hasil Scan QR',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 6),
                          SelectableText(
                            _qrResult!,
                            style: TextStyle(
                              color: tealAccent,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton.icon(
                                onPressed: () {
                                  Clipboard.setData(
                                      ClipboardData(text: _qrResult!));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                        content:
                                            Text('Teks disalin ke clipboard')),
                                  );
                                },
                                icon: const Icon(Icons.copy, size: 16),
                                label: const Text('Salin'),
                              ),
                              TextButton.icon(
                                onPressed: () {
                                  SharePlus.instance.share(
                                    ShareParams(
                                      text: _qrResult!,
                                      subject: 'Hasil Scan QR',
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.share, size: 16),
                                label: const Text('Bagikan'),
                              ),
                              TextButton(
                                onPressed: () =>
                                    setState(() => _qrResult = null),
                                child: const Text('Scan Lagi'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ] else if (_isCameraInitialized && _controller != null) ...[
            Positioned.fill(
              child: CameraPreview(_controller!),
            ),
            if (_showLiveEdgePreview &&
                _liveCorners != null &&
                (_activeMode == 'Scan' || _activeMode == 'Buku'))
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _LiveQuadOverlayPainter(
                      corners: _liveCorners!,
                      accentColor: tealAccent,
                    ),
                  ),
                ),
              ),
          ] else if (_permissionDenied)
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
                    Icon(
                      Icons.camera_alt_outlined,
                      size: 54,
                      color: tealAccent,
                    ),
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
                      'ArchScan memerlukan izin kamera agar dapat memindai dokumen dan mengaktifkan lampu senter secara langsung.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: () async {
                        final res = await Permission.camera.request();
                        if (res.isGranted) {
                          _initCameraWithPermission();
                        } else if (res.isPermanentlyDenied) {
                          await openAppSettings();
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: tealAccent,
                        foregroundColor: Colors.white,
                      ),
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
                  if (_errorMessage != null) ...[
                    const Icon(Icons.videocam_off_outlined,
                        size: 48, color: Colors.white54),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0),
                      child: Text(
                        _errorMessage!,
                        textAlign: TextAlign.center,
                        style:
                            const TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _pickFromGallery,
                      icon: const Icon(Icons.photo_library),
                      label: const Text('Pilih dari Galeri'),
                    ),
                  ] else ...[
                    CircularProgressIndicator(color: tealAccent),
                    const SizedBox(height: 16),
                    const Text(
                      'Membuka kamera hardware...',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ],
              ),
            ),

          // 2. Header Atas: [X]  [Flash]  [Auto-Enhance]  [HD]  [Menu 3-titik]
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.black.withValues(alpha: 0.75), Colors.transparent],
                  ),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 960),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                    // Close button (X)
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white, size: 26),
                      onPressed: () => Navigator.of(context).pop(),
                      tooltip: 'Tutup',
                    ),

                    // Right control group: Flash, Enhance, HD, Menu
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Flash mode cycle
                        IconButton(
                          constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                          padding: EdgeInsets.zero,
                          icon: Icon(
                            _getFlashIcon(),
                            color: _flashMode == FlashMode.off
                                ? Colors.white
                                : Colors.amber,
                            size: 22,
                          ),
                          tooltip: 'Lampu Kilat',
                          onPressed: _cycleFlashMode,
                        ),
                        const SizedBox(width: 4),

                        // Auto-enhance filter toggle
                        IconButton(
                          constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                          padding: EdgeInsets.zero,
                          icon: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: _autoEnhance ? tealAccent : Colors.white60,
                                width: 1.5,
                              ),
                            ),
                            child: Icon(
                              Icons.auto_fix_high,
                              color: _autoEnhance ? tealAccent : Colors.white,
                              size: 15,
                            ),
                          ),
                          tooltip: 'Penyempurnaan Otomatis',
                          onPressed: () {
                            setState(() => _autoEnhance = !_autoEnhance);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(_autoEnhance
                                    ? 'Penyempurnaan Otomatis: AKTIF'
                                    : 'Penyempurnaan Otomatis: NONAKTIF'),
                                duration: const Duration(milliseconds: 700),
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 8),

                        // HD resolution badge button
                        GestureDetector(
                          onTap: _cycleResolution,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: Colors.white70, width: 1.2),
                            ),
                            child: const Text(
                              'HD',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),

                        // 3-dot overflow menu
                        IconButton(
                          constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.more_vert,
                              color: Colors.white, size: 22),
                          tooltip: 'Pengaturan Lanjutan',
                          onPressed: _showCameraSettingsMenu,
                        ),
                      ],
                    ),
                  ],
                ),
                  ),
                ),
              ),
            ),
          ),

          // 2b. Book Mode Live Alignment Guide Overlay
          if (_activeMode == 'Buku')
            Positioned.fill(
              child: IgnorePointer(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 110),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xCC000000),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: tealAccent.withValues(alpha: 0.6)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.auto_stories, size: 16, color: tealAccent),
                            const SizedBox(width: 8),
                            const Text(
                              'Posisikan punggung buku di garis tengah',
                              style: TextStyle(
                                  color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(
                              child: Container(
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.white30, width: 1.5),
                                  borderRadius: const BorderRadius.horizontal(left: Radius.circular(8)),
                                ),
                                child: const Align(
                                  alignment: Alignment.center,
                                  child: Text(
                                    'Halaman Kiri\n(Hal. 1)',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                            ),
                            Container(
                              width: 3,
                              color: tealAccent,
                            ),
                            Expanded(
                              child: Container(
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.white30, width: 1.5),
                                  borderRadius: const BorderRadius.horizontal(right: Radius.circular(8)),
                                ),
                                child: const Align(
                                  alignment: Alignment.center,
                                  child: Text(
                                    'Halaman Kanan\n(Hal. 2)',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 100),
                    ],
                  ),
                ),
              ),
            ),

          // 3. Floating Pill Selector: [ Satu | Batch ] (hidden in QR mode)
          if (_activeMode != 'Kode QR')
            Positioned(
            bottom: 160,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xCC18181B), // Translucent dark
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white12, width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildPillOption(
                      label: 'Satu',
                      isSelected: !_isBatchMode,
                      onTap: () {
                        setState(() {
                          _isBatchMode = false;
                          _batchQueue.clear();
                        });
                      },
                    ),
                    const SizedBox(width: 2),
                    _buildPillOption(
                      label: 'Batch',
                      isSelected: _isBatchMode,
                      onTap: () {
                        setState(() => _isBatchMode = true);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 4. Horizontal Feature Carousel Bar: [ Kode QR | Tanda tangan | Scan | Hapus Cerdas | Kartu ID ]
          Positioned(
            bottom: 110,
            left: 0,
            right: 0,
            child: Center(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildCarouselItem(
                      label: 'Kode QR',
                      hasBadge: true,
                      isSelected: _activeMode == 'Kode QR',
                      onTap: () => _onModeSelected('Kode QR'),
                    ),
                    const SizedBox(width: 20),
                    _buildCarouselItem(
                      label: 'Tanda tangan',
                      hasBadge: true,
                      isSelected: _activeMode == 'Tanda tangani',
                      onTap: () => _onModeSelected('Tanda tangani'),
                    ),
                    const SizedBox(width: 20),
                    _buildCarouselItem(
                      label: 'Scan',
                      hasBadge: false,
                      isSelected: _activeMode == 'Scan',
                      onTap: () => _onModeSelected('Scan'),
                    ),
                    const SizedBox(width: 20),
                    _buildCarouselItem(
                      label: 'Buku',
                      hasBadge: false,
                      isSelected: _activeMode == 'Buku',
                      onTap: () => _onModeSelected('Buku'),
                    ),
                    const SizedBox(width: 20),
                    _buildCarouselItem(
                      label: 'Hapus Cerdas',
                      hasBadge: false,
                      isSelected: _activeMode == 'Hapus Cerdas',
                      onTap: () => _onModeSelected('Hapus Cerdas'),
                    ),
                    const SizedBox(width: 20),
                    _buildCarouselItem(
                      label: 'Kartu ID',
                      hasBadge: false,
                      isSelected: _activeMode == 'Kartu ID',
                      onTap: () => _onModeSelected('Kartu ID'),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 5. Bottom Shutter Bar: [Semua Fitur]  ( SHUTTER )  [Impor Gambar]
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              top: false,
              child: Container(
                height: 96,
                padding: const EdgeInsets.symmetric(horizontal: 32),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Colors.black87, Colors.transparent],
                  ),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 960),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                    // Kiri: Semua Fitur (Lebar pasti 68)
                    SizedBox(
                      width: 68,
                      child: GestureDetector(
                        onTap: _showAllFeaturesModal,
                        behavior: HitTestBehavior.opaque,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(Icons.apps, color: Colors.white, size: 26),
                            SizedBox(height: 4),
                            Text(
                              'Fitur',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Tengah: Shutter Button dengan Ring Hijau Toska
                    GestureDetector(
                      onTap: _isTakingPicture ? null : _captureImage,
                      child: Container(
                        width: 74,
                        height: 74,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: tealAccent,
                            width: 3.5,
                          ),
                        ),
                        padding: const EdgeInsets.all(4),
                        child: Container(
                          decoration: BoxDecoration(
                            color: _isTakingPicture
                                ? Colors.grey
                                : Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: _isTakingPicture
                              ? const Center(
                                  child: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.black,
                                    ),
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ),

                    // Kanan: Impor Gambar (Lebar pasti 68, simetris sempurna dengan Kiri)
                    SizedBox(
                      width: 68,
                      child: _isBatchMode && _batchQueue.isNotEmpty
                          ? GestureDetector(
                              onTap: _finishBatch,
                              child: Container(
                                height: 56,
                                decoration: BoxDecoration(
                                  color: tealAccent,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                      color: Colors.white, width: 1.5),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '${_batchQueue.length}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const Text(
                                      'Selesai',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : GestureDetector(
                              onTap: _pickFromGallery,
                              behavior: HitTestBehavior.opaque,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: const [
                                  Icon(Icons.photo_library_outlined,
                                      color: Colors.white, size: 26),
                                  SizedBox(height: 4),
                                  Text(
                                    'Impor',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                    ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPillOption({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 64,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF3F3F46) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.white54,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildCarouselItem({
    required String label,
    required bool hasBadge,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final teal = Theme.of(context).colorScheme.primary;

    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? teal : Colors.white70,
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  letterSpacing: 0.3,
                ),
              ),
              if (hasBadge) ...[
                const SizedBox(width: 2),
                Container(
                  width: 5,
                  height: 5,
                  decoration: const BoxDecoration(
                    color: Color(0xFFEF4444), // Red notification dot
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          // Teal active indicator bar
          Container(
            width: isSelected ? 16 : 0,
            height: 2.5,
            decoration: BoxDecoration(
              color: isSelected ? teal : Colors.transparent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveQuadOverlayPainter extends CustomPainter {
  final List<Point2D> corners;
  final Color accentColor;
  const _LiveQuadOverlayPainter({
    required this.corners,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (corners.length != 4) return;

    final pts = corners
        .map((c) => Offset(c.x * size.width, c.y * size.height))
        .toList();

    final path = Path()
      ..moveTo(pts[0].dx, pts[0].dy)
      ..lineTo(pts[1].dx, pts[1].dy)
      ..lineTo(pts[2].dx, pts[2].dy)
      ..lineTo(pts[3].dx, pts[3].dy)
      ..close();

    final fillPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.14)
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    final strokePaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawPath(path, strokePaint);

    final dotPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    for (final p in pts) {
      canvas.drawCircle(p, 5.5, strokePaint);
      canvas.drawCircle(p, 4.0, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _LiveQuadOverlayPainter oldDelegate) => true;
}
