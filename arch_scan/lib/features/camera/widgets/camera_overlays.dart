import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/bridge/arch_scan_bridge.dart';

class LiveQuadOverlayPainter extends CustomPainter {
  final List<Point2D> corners;
  final Color accentColor;

  const LiveQuadOverlayPainter({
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
  bool shouldRepaint(covariant LiveQuadOverlayPainter oldDelegate) => true;
}

class BookModeGuideOverlay extends StatelessWidget {
  final Color accentColor;

  const BookModeGuideOverlay({super.key, required this.accentColor});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 110),
          child: Column(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xCC000000),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: accentColor.withValues(alpha: 0.6)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.auto_stories, size: 16, color: accentColor),
                    const SizedBox(width: 8),
                    const Text(
                      'Posisikan punggung buku di garis tengah',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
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
                          border:
                              Border.all(color: Colors.white30, width: 1.5),
                          borderRadius: const BorderRadius.horizontal(
                              left: Radius.circular(8)),
                        ),
                        child: const Align(
                          alignment: Alignment.center,
                          child: Text(
                            'Halaman Kiri\n(Hal. 1)',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Container(width: 3, color: accentColor),
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          border:
                              Border.all(color: Colors.white30, width: 1.5),
                          borderRadius: const BorderRadius.horizontal(
                              right: Radius.circular(8)),
                        ),
                        child: const Align(
                          alignment: Alignment.center,
                          child: Text(
                            'Halaman Kanan\n(Hal. 2)',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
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
    );
  }
}

class QrOverlayView extends StatelessWidget {
  final String? qrResult;
  final Color accentColor;
  final VoidCallback onScanAgain;

  const QrOverlayView({
    super.key,
    required this.qrResult,
    required this.accentColor,
    required this.onScanAgain,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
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
                      color: qrResult != null ? accentColor : Colors.white,
                      width: 2.5,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (qrResult == null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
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
        if (qrResult != null)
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
                    border: Border.all(color: accentColor, width: 1.2),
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
                        qrResult!,
                        style: TextStyle(
                          color: accentColor,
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
                              Clipboard.setData(ClipboardData(text: qrResult!));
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
                                  text: qrResult!,
                                  subject: 'Hasil Scan QR',
                                ),
                              );
                            },
                            icon: const Icon(Icons.share, size: 16),
                            label: const Text('Bagikan'),
                          ),
                          TextButton(
                            onPressed: onScanAgain,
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
      ],
    );
  }
}
