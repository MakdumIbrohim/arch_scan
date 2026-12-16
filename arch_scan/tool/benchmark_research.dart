import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:arch_scan/core/bridge/arch_scan_bridge.dart';

const int width = 2480;
const int height = 3508;

/// Pure Dart AOT Grayscale + Otsu-style global threshold (B&W) on RGB buffer
Uint8List dartGrayscaleBw(Uint8List rgb) {
  final out = Uint8List(rgb.length);
  final hist = Int32List(256);
  final total = width * height;
  for (int i = 0; i < rgb.length; i += 3) {
    final g = ((77 * rgb[i] + 150 * rgb[i + 1] + 29 * rgb[i + 2]) >> 8);
    hist[g]++;
    out[i] = g;
  }
  double sum = 0;
  for (int t = 0; t < 256; t++) {
    sum += t * hist[t];
  }
  double sumB = 0;
  int wB = 0;
  double maxVar = 0;
  int threshold = 128;
  for (int t = 0; t < 256; t++) {
    wB += hist[t];
    if (wB == 0) continue;
    final wF = total - wB;
    if (wF == 0) break;
    sumB += t * hist[t];
    final mB = sumB / wB;
    final mF = (sum - sumB) / wF;
    final diff = mB - mF;
    final between = wB.toDouble() * wF.toDouble() * diff * diff;
    if (between > maxVar) {
      maxVar = between;
      threshold = t;
    }
  }
  for (int i = 0; i < rgb.length; i += 3) {
    final v = out[i] >= threshold ? 255 : 0;
    out[i] = v;
    out[i + 1] = v;
    out[i + 2] = v;
  }
  return out;
}

/// Pure Dart AOT Magic Color contrast & brightness enhancement on RGB buffer
Uint8List dartMagicColor(Uint8List rgb) {
  final out = Uint8List(rgb.length);
  const double contrast = 1.35;
  const double brightness = 18.0;
  for (int i = 0; i < rgb.length; i += 3) {
    final r = (((rgb[i] - 128.0) * contrast + 128.0 + brightness)).clamp(0, 255).toInt();
    final g = (((rgb[i + 1] - 128.0) * contrast + 128.0 + brightness)).clamp(0, 255).toInt();
    final b = (((rgb[i + 2] - 128.0) * contrast + 128.0 + brightness)).clamp(0, 255).toInt();
    out[i] = r;
    out[i + 1] = g;
    out[i + 2] = b;
  }
  return out;
}

/// Pure Dart AOT Perspective Homography Bilinear Warp (2480x3508)
Uint8List dartPerspectiveWarp(Uint8List rgb) {
  final out = Uint8List(rgb.length);
  // Precomputed mild perspective homography matrix mapping dst -> src
  const double h00 = 0.892, h01 = -0.011, h02 = 140.0;
  const double h10 = -0.014, h11 = 0.908, h12 = 180.0;
  const double h20 = -0.000004, h21 = -0.000003, h22 = 1.0;

  for (int y = 0; y < height; y++) {
    final rowOffset = y * width * 3;
    for (int x = 0; x < width; x++) {
      final denom = h20 * x + h21 * y + h22;
      final sx = (h00 * x + h01 * y + h02) / denom;
      final sy = (h10 * x + h11 * y + h12) / denom;
      final x0 = sx.floor();
      final y0 = sy.floor();
      if (x0 >= 0 && x0 < width - 1 && y0 >= 0 && y0 < height - 1) {
        final dx = sx - x0;
        final dy = sy - y0;
        final w00 = (1.0 - dx) * (1.0 - dy);
        final w10 = dx * (1.0 - dy);
        final w01 = (1.0 - dx) * dy;
        final w11 = dx * dy;
        final i00 = (y0 * width + x0) * 3;
        final i10 = i00 + 3;
        final i01 = i00 + width * 3;
        final i11 = i01 + 3;
        final dstIdx = rowOffset + x * 3;
        out[dstIdx] = (rgb[i00] * w00 + rgb[i10] * w10 + rgb[i01] * w01 + rgb[i11] * w11).toInt();
        out[dstIdx + 1] = (rgb[i00 + 1] * w00 + rgb[i10 + 1] * w10 + rgb[i01 + 1] * w01 + rgb[i11 + 1] * w11).toInt();
        out[dstIdx + 2] = (rgb[i00 + 2] * w00 + rgb[i10 + 2] * w10 + rgb[i01 + 2] * w01 + rgb[i11 + 2] * w11).toInt();
      }
    }
  }
  return out;
}

double benchmarkMs(void Function() fn, {int warmup = 1, int runs = 10}) {
  for (int i = 0; i < warmup; i++) {
    fn();
  }
  final times = <double>[];
  for (int i = 0; i < runs; i++) {
    final sw = Stopwatch()..start();
    fn();
    sw.stop();
    times.add(sw.elapsedMicroseconds / 1000.0);
  }
  final mean = times.reduce((a, b) => a + b) / times.length;
  return mean;
}

void main() {
  final root = Directory.current.path;
  final outDir = '$root/../artikel_penelitian/eksperimen/output';
  final jpgPath = '$outDir/test_doc_a4_300dpi.jpg';
  final rgbPath = '$outDir/test_doc_a4_300dpi.rgb';

  final bridge = ArchScanBridge.instance;
  if (!bridge.isReady) {
    stderr.writeln('ERROR: ArchScanBridge failed to load libarch_scan_core.so');
    exit(1);
  }
  print('ArchScanBridge ready! version=${bridge.getVersion()}');

  final rgb = File(rgbPath).readAsBytesSync();
  print('Loaded RGB buffer: ${rgb.length} bytes (${width}x$height)');

  print('\n=== 1. DART AOT IN-MEMORY PIXEL BENCHMARK (10 runs) ===');
  int sink = 0;
  final dartBwMs = benchmarkMs(() {
    sink ^= dartGrayscaleBw(rgb)[0];
  });
  final dartMagicMs = benchmarkMs(() {
    sink ^= dartMagicColor(rgb)[0];
  });
  final dartWarpMs = benchmarkMs(() {
    sink ^= dartPerspectiveWarp(rgb)[0];
  });
  print('Dart AOT Grayscale/B&W       : ${dartBwMs.toStringAsFixed(2)} ms');
  print('Dart AOT Magic Color         : ${dartMagicMs.toStringAsFixed(2)} ms');
  print('Dart AOT Perspective Warp    : ${dartWarpMs.toStringAsFixed(2)} ms (sink=$sink)');

  print('\n=== 2. RUST FFI END-TO-END (DECODE + PROCESS + ENCODE, 10 runs) ===');
  const fullCorners = [
    Point2D(0.0, 0.0),
    Point2D(1.0, 0.0),
    Point2D(1.0, 1.0),
    Point2D(0.0, 1.0),
  ];
  const warpCorners = [
    Point2D(140 / width, 180 / height),
    Point2D(2340 / width, 140 / height),
    Point2D(2380 / width, 3360 / height),
    Point2D(110 / width, 3390 / height),
  ];

  final rustBwMs = benchmarkMs(() {
    bridge.processPage(
      inputPath: jpgPath,
      outputPath: '$outDir/out_rust_bw.jpg',
      corners: fullCorners,
      filter: ScanFilter.blackAndWhite,
      rotationDegrees: 0,
    );
  });
  final rustMagicMs = benchmarkMs(() {
    bridge.processPage(
      inputPath: jpgPath,
      outputPath: '$outDir/out_rust_magic.jpg',
      corners: fullCorners,
      filter: ScanFilter.magicColor,
      rotationDegrees: 0,
    );
  });
  final rustWarpMs = benchmarkMs(() {
    bridge.processPage(
      inputPath: jpgPath,
      outputPath: '$outDir/out_rust_warp.jpg',
      corners: warpCorners,
      filter: ScanFilter.original,
      rotationDegrees: 0,
    );
  });
  print('Rust FFI End-to-End B&W      : ${rustBwMs.toStringAsFixed(2)} ms');
  print('Rust FFI End-to-End Magic    : ${rustMagicMs.toStringAsFixed(2)} ms');
  print('Rust FFI End-to-End Warp     : ${rustWarpMs.toStringAsFixed(2)} ms');

  print('\n=== 3. PDF COMPRESSION & EXPORT BENCHMARK (5 runs) ===');
  final presets = [
    PdfQuality.original,
    PdfQuality.high,
    PdfQuality.medium,
    PdfQuality.low,
  ];

  for (final pageCount in [1, 5]) {
    print('\n--- Document: $pageCount page(s) A4 300 DPI ---');
    final pages = List.generate(
      pageCount,
      (_) => PageSpecData(imagePath: jpgPath),
    );
    int? baselineBytes;
    for (final q in presets) {
      final pdfPath = '$outDir/test_${pageCount}p_${q.code}.pdf';
      final ms = benchmarkMs(
        () {
          final ok = bridge.generateConfiguredPdf(
            pages: pages,
            settings: PdfSettings(paperSize: PdfPaperSize.a4, quality: q),
            outputPdfPath: pdfPath,
          );
          if (!ok) throw StateError('PDF export failed for ${q.code}');
        },
        warmup: 1,
        runs: 5,
      );
      final bytes = File(pdfPath).lengthSync();
      baselineBytes ??= bytes;
      final ratio = ((baselineBytes - bytes) / baselineBytes) * 100.0;
      print(
        'Preset ${q.code.padRight(8)} | ${(bytes / 1024.0).toStringAsFixed(1).padLeft(8)} KB | compression: ${ratio.toStringAsFixed(1).padLeft(5)}% | time: ${ms.toStringAsFixed(2)} ms',
      );
    }
  }
}
