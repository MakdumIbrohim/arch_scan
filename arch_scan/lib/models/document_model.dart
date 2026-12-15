import '../core/bridge/arch_scan_bridge.dart';

class ScanPage {
  final String id;
  final String rawImagePath;
  String processedImagePath;
  List<Point2D> corners;
  ScanFilter filter;
  int rotationDegrees;
  List<OcrItem> ocrItems;

  ScanPage({
    required this.id,
    required this.rawImagePath,
    required this.processedImagePath,
    required this.corners,
    this.filter = ScanFilter.magicColor,
    this.rotationDegrees = 0,
    this.ocrItems = const [],
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'rawImagePath': rawImagePath,
        'processedImagePath': processedImagePath,
        'corners': corners.map((p) => {'x': p.x, 'y': p.y}).toList(),
        'filter': filter.id,
        'rotationDegrees': rotationDegrees,
        'ocrItems': ocrItems.map((e) => e.toJson()).toList(),
      };

  factory ScanPage.fromJson(Map<String, dynamic> json) => ScanPage(
        id: json['id'] as String,
        rawImagePath: json['rawImagePath'] as String,
        processedImagePath: json['processedImagePath'] as String,
        corners: (json['corners'] as List)
            .map((c) => Point2D((c['x'] as num).toDouble(), (c['y'] as num).toDouble()))
            .toList(),
        filter: ScanFilter.values.firstWhere(
          (f) => f.id == (json['filter'] as int? ?? 1),
          orElse: () => ScanFilter.magicColor,
        ),
        rotationDegrees: json['rotationDegrees'] as int? ?? 0,
        ocrItems: (json['ocrItems'] as List?)
                ?.map((e) => OcrItem.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      );
}

class ScanDocument {
  final String id;
  String title;
  final DateTime createdAt;
  DateTime updatedAt;
  List<ScanPage> pages;
  String? pdfPath;
  String? folderId;

  ScanDocument({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    required this.pages,
    this.pdfPath,
    this.folderId,
  });

  int get pageCount => pages.length;

  String get thumbnailPath =>
      pages.isNotEmpty ? pages.first.processedImagePath : '';

  /// Searches across all OCR items on all pages and returns a short matching
  /// snippet if [query] appears in the recognized text.
  String? findOcrMatch(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return null;
    for (final page in pages) {
      if (page.ocrItems.isEmpty) continue;
      final fullText = page.ocrItems.map((e) => e.text).join(' ');
      final idx = fullText.toLowerCase().indexOf(q);
      if (idx >= 0) {
        final start = (idx - 20).clamp(0, fullText.length);
        final end = (idx + q.length + 35).clamp(0, fullText.length);
        final prefix = start > 0 ? '...' : '';
        final suffix = end < fullText.length ? '...' : '';
        return '$prefix${fullText.substring(start, end).trim()}$suffix';
      }
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'pages': pages.map((p) => p.toJson()).toList(),
        'pdfPath': pdfPath,
        if (folderId != null) 'folderId': folderId,
      };

  factory ScanDocument.fromJson(Map<String, dynamic> json) => ScanDocument(
        id: json['id'] as String,
        title: json['title'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
        pages: (json['pages'] as List)
            .map((p) => ScanPage.fromJson(p as Map<String, dynamic>))
            .toList(),
        pdfPath: json['pdfPath'] as String?,
        folderId: json['folderId'] as String?,
      );
}

class DocFolder {
  final String id;
  String name;
  String? pinHash;
  final DateTime createdAt;

  DocFolder({
    required this.id,
    required this.name,
    this.pinHash,
    required this.createdAt,
  });

  bool get isLocked => pinHash != null && pinHash!.isNotEmpty;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (pinHash != null && pinHash!.isNotEmpty) 'pinHash': pinHash,
        'createdAt': createdAt.toIso8601String(),
      };

  factory DocFolder.fromJson(Map<String, dynamic> json) => DocFolder(
        id: json['id'] as String,
        name: json['name'] as String,
        pinHash: json['pinHash'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}
