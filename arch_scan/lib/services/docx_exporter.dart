import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

class DocxPageContent {
  final String? imagePath;
  final String text;
  const DocxPageContent({this.imagePath, required this.text});
}

/// Pure-Dart OpenXML (.docx) generator without external package dependencies.
class DocxExporter {
  static final List<int> _crcTable = _buildCrcTable();

  static List<int> _buildCrcTable() {
    final table = List<int>.filled(256, 0);
    for (var i = 0; i < 256; i++) {
      var c = i;
      for (var j = 0; j < 8; j++) {
        c = (c & 1) != 0 ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1);
      }
      table[i] = c;
    }
    return table;
  }

  static int _crc32(List<int> data) {
    var crc = 0xFFFFFFFF;
    for (final b in data) {
      crc = _crcTable[(crc ^ b) & 0xFF] ^ (crc >>> 8);
    }
    return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }

  static String _escapeXml(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  /// Generates a valid `.docx` file containing [title] and [pages] (text + optional images).
  static Future<String> exportToDocx({
    required String outputPath,
    required String title,
    required List<DocxPageContent> pages,
  }) async {
    final entries = <String, List<int>>{};

    // 1. [Content_Types].xml
    entries['[Content_Types].xml'] = utf8.encode('''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Default Extension="jpg" ContentType="image/jpeg"/>
  <Default Extension="png" ContentType="image/png"/>
  <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
</Types>''');

    // 2. _rels/.rels
    entries['_rels/.rels'] = utf8.encode('''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
</Relationships>''');

    // 3. Build word/document.xml and word/_rels/document.xml.rels
    final docRels = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..writeln(
          '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">');

    final body = StringBuffer();
    // Title heading paragraph
    body.writeln(
        '<w:p><w:r><w:rPr><w:b/><w:sz w:val="32"/></w:rPr><w:t>${_escapeXml(title)}</w:t></w:r></w:p>');

    var imgCounter = 0;
    for (var i = 0; i < pages.length; i++) {
      final page = pages[i];

      if (pages.length > 1) {
        body.writeln(
            '<w:p><w:r><w:rPr><w:b/><w:color w:val="2563EB"/></w:rPr><w:t>Halaman ${i + 1}</w:t></w:r></w:p>');
      }

      // Optional embedded page image
      if (page.imagePath != null && File(page.imagePath!).existsSync()) {
        imgCounter++;
        final ext = page.imagePath!.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
        final mediaName = 'media/image$imgCounter.$ext';
        final rId = 'rImg$imgCounter';
        entries['word/$mediaName'] = await File(page.imagePath!).readAsBytes();
        docRels.writeln(
            '  <Relationship Id="$rId" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="$mediaName"/>');

        // 5.5 inches wide (~5029200 EMU) x 7.5 inches tall (~6858000 EMU)
        body.writeln('''<w:p>
  <w:r>
    <w:drawing>
      <wp:inline distT="0" distB="0" distL="0" distR="0" xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing">
        <wp:extent cx="5029200" cy="6858000"/>
        <wp:docPr id="$imgCounter" name="Scan $imgCounter"/>
        <a:graphic xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">
          <a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">
            <pic:pic xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">
              <pic:nvPicPr><pic:cNvPr id="$imgCounter" name="image$imgCounter.$ext"/><pic:cNvPicPr/></pic:nvPicPr>
              <pic:blipFill><a:blip r:embed="$rId" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>
              <pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="5029200" cy="6858000"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr>
            </pic:pic>
          </a:graphicData>
        </a:graphic>
      </wp:inline>
    </w:drawing>
  </w:r>
</w:p>''');
      }

      // Text lines as Word paragraphs
      final lines = page.text.split('\n');
      for (final line in lines) {
        final trimmed = line.trimRight();
        if (trimmed.isEmpty) {
          body.writeln('<w:p/>');
        } else {
          body.writeln(
              '<w:p><w:r><w:t xml:space="preserve">${_escapeXml(trimmed)}</w:t></w:r></w:p>');
        }
      }

      if (i < pages.length - 1) {
        body.writeln('<w:p><w:r><w:br w:type="page"/></w:r></w:p>');
      }
    }

    docRels.writeln('</Relationships>');
    entries['word/_rels/document.xml.rels'] = utf8.encode(docRels.toString());

    entries['word/document.xml'] = utf8.encode('''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"
            xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  <w:body>
    $body
    <w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134"/></w:sectPr>
  </w:body>
</w:document>''');

    final zipBytes = _buildZip(entries);
    await File(outputPath).writeAsBytes(zipBytes);
    return outputPath;
  }

  /// Minimal standard ZIP builder using DEFLATE (`ZLibCodec(raw: true)`).
  static Uint8List _buildZip(Map<String, List<int>> files) {
    final out = BytesBuilder();
    final centralDir = BytesBuilder();
    final codec = ZLibCodec(raw: true, level: 6);
    var entryCount = 0;

    for (final entry in files.entries) {
      final nameBytes = utf8.encode(entry.key);
      final rawData = entry.value;
      final compressed = codec.encode(rawData);
      final crc = _crc32(rawData);
      final offset = out.length;

      // Local File Header (30 bytes + name)
      final lfh = ByteData(30);
      lfh.setUint32(0, 0x04034b50, Endian.little);
      lfh.setUint16(4, 20, Endian.little); // version needed
      lfh.setUint16(6, 0x0800, Endian.little); // UTF-8 flag
      lfh.setUint16(8, 8, Endian.little); // deflate
      lfh.setUint16(10, 0, Endian.little); // time
      lfh.setUint16(12, 0x5421, Endian.little); // date
      lfh.setUint32(14, crc, Endian.little);
      lfh.setUint32(18, compressed.length, Endian.little);
      lfh.setUint32(22, rawData.length, Endian.little);
      lfh.setUint16(26, nameBytes.length, Endian.little);
      lfh.setUint16(28, 0, Endian.little);

      out.add(lfh.buffer.asUint8List());
      out.add(nameBytes);
      out.add(compressed);

      // Central Directory Header (46 bytes + name)
      final cdh = ByteData(46);
      cdh.setUint32(0, 0x02014b50, Endian.little);
      cdh.setUint16(4, 20, Endian.little);
      cdh.setUint16(6, 20, Endian.little);
      cdh.setUint16(8, 0x0800, Endian.little);
      cdh.setUint16(10, 8, Endian.little);
      cdh.setUint16(12, 0, Endian.little);
      cdh.setUint16(14, 0x5421, Endian.little);
      cdh.setUint32(16, crc, Endian.little);
      cdh.setUint32(20, compressed.length, Endian.little);
      cdh.setUint32(24, rawData.length, Endian.little);
      cdh.setUint16(28, nameBytes.length, Endian.little);
      cdh.setUint16(30, 0, Endian.little);
      cdh.setUint16(32, 0, Endian.little);
      cdh.setUint16(34, 0, Endian.little);
      cdh.setUint16(36, 0, Endian.little);
      cdh.setUint32(38, 0, Endian.little);
      cdh.setUint32(42, offset, Endian.little);

      centralDir.add(cdh.buffer.asUint8List());
      centralDir.add(nameBytes);
      entryCount++;
    }

    final cdOffset = out.length;
    final cdBytes = centralDir.toBytes();
    out.add(cdBytes);

    // End of Central Directory (22 bytes)
    final eocd = ByteData(22);
    eocd.setUint32(0, 0x06054b50, Endian.little);
    eocd.setUint16(4, 0, Endian.little);
    eocd.setUint16(6, 0, Endian.little);
    eocd.setUint16(8, entryCount, Endian.little);
    eocd.setUint16(10, entryCount, Endian.little);
    eocd.setUint32(12, cdBytes.length, Endian.little);
    eocd.setUint32(16, cdOffset, Endian.little);
    eocd.setUint16(20, 0, Endian.little);

    out.add(eocd.buffer.asUint8List());
    return out.toBytes();
  }
}
