import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../core/bridge/arch_scan_bridge.dart';

/// Pure ViewModel for [CameraScanScreen] managing hardware camera,
/// live edge detection stream, QR scanner controller, and batch queue.
class CameraScanViewModel extends ChangeNotifier {
  CameraController? _controller;
  MobileScannerController? _qrController;
  List<CameraDescription> _cameras = [];

  bool _isCameraInitialized = false;
  bool _permissionDenied = false;
  String? _errorMessage;
  bool _isTakingPicture = false;
  bool _isBatchMode = true;
  bool _autoEnhance = true;
  bool _showLiveEdgePreview = true;
  bool _isDetectingFrame = false;
  int _lastDetectMs = 0;

  FlashMode _flashMode = FlashMode.off;
  ResolutionPreset _currentResolution = ResolutionPreset.veryHigh;
  String _activeMode = 'Scan';
  List<Point2D>? _liveCorners;
  String? _qrResult;
  final List<String> _batchQueue = [];

  CameraScanViewModel({String initialMode = 'Scan'}) {
    _activeMode = initialMode;
  }

  CameraController? get controller => _controller;
  MobileScannerController? get qrController => _qrController;
  bool get isCameraInitialized => _isCameraInitialized;
  bool get permissionDenied => _permissionDenied;
  String? get errorMessage => _errorMessage;
  bool get isTakingPicture => _isTakingPicture;
  bool get isBatchMode => _isBatchMode;
  bool get autoEnhance => _autoEnhance;
  bool get showLiveEdgePreview => _showLiveEdgePreview;
  FlashMode get flashMode => _flashMode;
  ResolutionPreset get currentResolution => _currentResolution;
  String get activeMode => _activeMode;
  List<Point2D>? get liveCorners => _liveCorners;
  String? get qrResult => _qrResult;
  List<String> get batchQueue => _batchQueue;

  Future<void> initialize() async {
    if (_activeMode == 'Kode QR') {
      _qrController = MobileScannerController(
        detectionSpeed: DetectionSpeed.normal,
        facing: CameraFacing.back,
        torchEnabled: false,
      );
      notifyListeners();
    } else {
      await initCameraWithPermission();
    }
  }

  Future<void> initCameraWithPermission() async {
    try {
      final status = await Permission.camera.request();
      if (status.isDenied || status.isPermanentlyDenied) {
        _permissionDenied = true;
        _errorMessage = 'Izin kamera belum diberikan.';
        notifyListeners();
        return;
      }
    } catch (_) {
      // Desktop fallback where permission_handler is absent
    }

    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        _errorMessage = 'Tidak ada hardware kamera terdeteksi.';
        notifyListeners();
        return;
      }

      final rearCamera = _cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => _cameras.first,
      );
      await _initCameraController(rearCamera);
    } catch (_) {
      _errorMessage =
          'Kamera langsung tidak tersedia di perangkat ini.\nGunakan "Pilih dari Galeri" untuk memindai.';
      notifyListeners();
    }
  }

  Future<void> _initCameraController(CameraDescription description) async {
    final ctrl = CameraController(
      description,
      _currentResolution,
      enableAudio: false,
    );
    _controller = ctrl;

    try {
      await ctrl.initialize();
      await ctrl.setFlashMode(_flashMode);
      _isCameraInitialized = true;
      _permissionDenied = false;
      _errorMessage = null;
      notifyListeners();
      await startLiveEdgeStream();
    } catch (_) {
      _errorMessage =
          'Kamera langsung tidak tersedia di perangkat ini.\nGunakan "Pilih dari Galeri" untuk memindai.';
      notifyListeners();
    }
  }

  Future<void> onLifecycleChange(bool inactive) async {
    if (_controller == null || !_controller!.value.isInitialized) return;
    if (inactive) {
      await _controller?.dispose();
    } else {
      await _initCameraController(_controller!.description);
    }
  }

  Future<void> startLiveEdgeStream() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized || !_showLiveEdgePreview) {
      return;
    }
    if (ctrl.value.isStreamingImages) return;
    try {
      await ctrl.startImageStream(_onCameraFrame);
    } catch (_) {}
  }

  Future<void> stopLiveEdgeStream() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    if (!ctrl.value.isStreamingImages) return;
    try {
      await ctrl.stopImageStream();
    } catch (_) {}
  }

  void _onCameraFrame(CameraImage image) {
    if (!_showLiveEdgePreview || _isTakingPicture || _isDetectingFrame) {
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

      final step = (srcW > srcH ? srcW / 140 : srcH / 140).ceil().clamp(1, 12);
      final dstW = (srcW ~/ step).clamp(16, 200);
      final dstH = (srcH ~/ step).clamp(16, 200);
      final sensorOrientation = _controller?.description.sensorOrientation ?? 0;

      if (sensorOrientation == 90 || sensorOrientation == 270) {
        final rotLuma = Uint8List(dstW * dstH);
        for (int dy = 0; dy < dstH; dy++) {
          final rowOffset = dy * step * rowStride;
          for (int dx = 0; dx < dstW; dx++) {
            final val = bytes[rowOffset + dx * step];
            final rx = sensorOrientation == 90 ? (dstH - 1 - dy) : dy;
            final ry = sensorOrientation == 90 ? dx : (dstW - 1 - dx);
            rotLuma[ry * dstH + rx] = val;
          }
        }
        _updateLiveCorners(
            ArchScanBridge.instance.detectCornersFromLuma(rotLuma, dstH, dstW));
      } else {
        final luma = Uint8List(dstW * dstH);
        for (int dy = 0; dy < dstH; dy++) {
          final rowOffset = dy * step * rowStride;
          for (int dx = 0; dx < dstW; dx++) {
            luma[dy * dstW + dx] = bytes[rowOffset + dx * step];
          }
        }
        _updateLiveCorners(
            ArchScanBridge.instance.detectCornersFromLuma(luma, dstW, dstH));
      }
    } catch (_) {
    } finally {
      _isDetectingFrame = false;
    }
  }

  void _updateLiveCorners(List<Point2D>? detected) {
    if (detected == null || detected.length != 4) return;
    if (_liveCorners == null || _liveCorners!.length != 4) {
      _liveCorners = detected;
    } else {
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
    notifyListeners();
  }

  Future<String?> cycleFlashMode() async {
    if (_activeMode == 'Kode QR' && _qrController != null) {
      try {
        await _qrController!.toggleTorch();
        _flashMode =
            _flashMode == FlashMode.torch ? FlashMode.off : FlashMode.torch;
        notifyListeners();
      } catch (_) {}
      return null;
    }
    if (_controller == null || !_controller!.value.isInitialized) return null;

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
    _flashMode = next;
    notifyListeners();
    return next.name.toUpperCase();
  }

  Future<String?> cycleResolution() async {
    if (_controller == null) return null;
    final isHigh = _currentResolution == ResolutionPreset.veryHigh ||
        _currentResolution == ResolutionPreset.max;
    _currentResolution =
        isHigh ? ResolutionPreset.high : ResolutionPreset.veryHigh;
    notifyListeners();
    await _initCameraController(_controller!.description);
    return isHigh ? 'HD (Standard)' : 'HD+ (Ultra Clear)';
  }

  void toggleAutoEnhance([bool? value]) {
    _autoEnhance = value ?? !_autoEnhance;
    notifyListeners();
  }

  Future<void> setShowLiveEdgePreview(bool value) async {
    _showLiveEdgePreview = value;
    if (!value) _liveCorners = null;
    notifyListeners();
    if (value) {
      await startLiveEdgeStream();
    } else {
      await stopLiveEdgeStream();
    }
  }

  void resetSettings() {
    _autoEnhance = true;
    _currentResolution = ResolutionPreset.veryHigh;
    notifyListeners();
  }

  void setBatchMode(bool batch) {
    _isBatchMode = batch;
    if (!batch) _batchQueue.clear();
    notifyListeners();
  }

  void addToBatch(List<String> paths) {
    _batchQueue.addAll(paths);
    notifyListeners();
  }

  void clearQrResult() {
    _qrResult = null;
    notifyListeners();
  }

  void onQrDetect(BarcodeCapture capture) {
    if (_qrResult != null || _activeMode != 'Kode QR') return;
    for (final barcode in capture.barcodes) {
      final rawVal = barcode.rawValue ?? barcode.displayValue;
      if (rawVal != null && rawVal.trim().isNotEmpty) {
        _qrResult = rawVal.trim();
        notifyListeners();
        break;
      }
    }
  }

  Future<bool> analyzeQrFromImagePath(String path) async {
    final capture = await _qrController?.analyzeImage(path);
    if (capture != null && capture.barcodes.isNotEmpty) {
      final rawVal =
          capture.barcodes.first.rawValue ?? capture.barcodes.first.displayValue;
      if (rawVal != null && rawVal.trim().isNotEmpty) {
        _qrResult = rawVal.trim();
        notifyListeners();
        return true;
      }
    }
    return false;
  }

  Future<void> switchMode(String mode) async {
    if (mode == _activeMode) return;
    final prevMode = _activeMode;
    _activeMode = mode;
    notifyListeners();

    if (mode == 'Kode QR') {
      await stopLiveEdgeStream();
      await _controller?.dispose();
      _controller = null;
      _isCameraInitialized = false;
      _liveCorners = null;
      _qrResult = null;
      _qrController = MobileScannerController(
        detectionSpeed: DetectionSpeed.normal,
        facing: CameraFacing.back,
        torchEnabled: _flashMode == FlashMode.torch,
      );
      notifyListeners();
      return;
    }

    if (prevMode == 'Kode QR') {
      await _qrController?.dispose();
      _qrController = null;
      _qrResult = null;
      await initCameraWithPermission();
    }
  }

  void setActiveModeLabel(String mode) {
    _activeMode = mode;
    notifyListeners();
  }

  Future<String?> takePictureRaw() async {
    if (_isTakingPicture ||
        _controller == null ||
        !_controller!.value.isInitialized) {
      return null;
    }
    _isTakingPicture = true;
    notifyListeners();
    try {
      await stopLiveEdgeStream();
      final file = await _controller!.takePicture();
      return file.path;
    } finally {
      _isTakingPicture = false;
      notifyListeners();
      await startLiveEdgeStream();
    }
  }

  Future<void> turnOffTorchIfOn() async {
    if (_flashMode == FlashMode.torch && _controller != null) {
      try {
        await _controller!.setFlashMode(FlashMode.off);
      } catch (_) {}
    }
  }

  Future<List<String>?> splitBookCapture(String capturedPath) async {
    final appDir = await getTemporaryDirectory();
    final ts = DateTime.now().millisecondsSinceEpoch;
    final leftPath = '${appDir.path}/book_left_$ts.jpg';
    final rightPath = '${appDir.path}/book_right_$ts.jpg';
    final ok = ArchScanBridge.instance.splitBook(
      inputPath: capturedPath,
      leftOutputPath: leftPath,
      rightOutputPath: rightPath,
      splitRatio: 0.5,
    );
    return ok ? [leftPath, rightPath] : null;
  }

  @override
  void dispose() {
    _controller?.dispose();
    _qrController?.dispose();
    super.dispose();
  }
}
