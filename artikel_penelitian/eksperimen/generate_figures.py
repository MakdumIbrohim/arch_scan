#!/usr/bin/env python3
"""
Generate 4 publication-grade 300 DPI figures for the JBI 2026 manuscript:
  1. fig1_arsitektur_metodologi.png (.svg)
  2. fig2_benchmark_rust_vs_dart.png (.svg)
  3. fig3_kompresi_pdf.png (.svg)
  4. fig4_visual_pipeline_rust.png
"""
import os
import subprocess
from PIL import Image, ImageDraw, ImageFont

OUT_DIR = "artikel_penelitian/gambar"
EXP_DIR = "artikel_penelitian/eksperimen/output"
os.makedirs(OUT_DIR, exist_ok=True)


def svg_to_png(svg_path: str, png_path: str, width_px: int = 2400):
    subprocess.run(
        ["rsvg-convert", "-w", str(width_px), "-f", "png", "-o", png_path, svg_path],
        check=True,
    )
    # Tag 300 DPI metadata via Pillow
    with Image.open(png_path) as im:
        im.save(png_path, dpi=(300, 300))


def build_fig1():
    svg = """<svg xmlns="http://www.w3.org/2000/svg" width="960" height="620" viewBox="0 0 960 620">
  <defs>
    <marker id="arrow" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">
      <path d="M 0 1 L 10 5 L 0 9 z" fill="#334155"/>
    </marker>
    <style>
      .title { font-family: 'DejaVu Sans', sans-serif; font-size: 16px; font-weight: bold; fill: #0F172A; }
      .phase { font-family: 'DejaVu Sans', sans-serif; font-size: 11px; font-weight: bold; fill: #475569; letter-spacing: 0.6px; }
      .box-title { font-family: 'DejaVu Sans', sans-serif; font-size: 13.5px; font-weight: bold; fill: #0F172A; }
      .box-sub { font-family: 'DejaVu Sans', sans-serif; font-size: 11.5px; fill: #334155; }
      .mono { font-family: 'DejaVu Sans Mono', monospace; font-size: 10.5px; fill: #1E293B; }
      .pill { font-family: 'DejaVu Sans', sans-serif; font-size: 11px; font-weight: bold; fill: #FFFFFF; }
    </style>
  </defs>

  <rect width="960" height="620" fill="#FFFFFF"/>
  <text x="480" y="34" text-anchor="middle" class="title">Alur Metodologi Penelitian dan Arsitektur Rekonstruksi ArchScan</text>

  <!-- TAHAP 1 -->
  <rect x="40" y="54" width="880" height="122" rx="10" fill="#F8FAFC" stroke="#CBD5E1" stroke-width="1.5"/>
  <text x="58" y="76" class="phase">TAHAP 1 — INSPEKSI STATIS CLEAN-ROOM (REA MCP)</text>

  <rect x="60" y="90" width="235" height="68" rx="8" fill="#EFF6FF" stroke="#2563EB" stroke-width="1.5"/>
  <text x="177" y="114" text-anchor="middle" class="box-title">APK Referensi Target</text>
  <text x="177" y="132" text-anchor="middle" class="mono">camscanner_real.apk</text>
  <text x="177" y="148" text-anchor="middle" class="box-sub">41,4 MB · 5.523–5.524 entri</text>

  <line x1="295" y1="124" x2="345" y2="124" stroke="#334155" stroke-width="2" marker-end="url(#arrow)"/>

  <rect x="352" y="90" width="256" height="68" rx="8" fill="#ECFEFF" stroke="#0891B2" stroke-width="1.5"/>
  <text x="480" y="114" text-anchor="middle" class="box-title">Server REA MCP (JSON-RPC)</text>
  <text x="480" y="132" text-anchor="middle" class="mono">inspect_apk_signature</text>
  <text x="480" y="148" text-anchor="middle" class="mono">inspect_artifact · analysis_view</text>

  <line x1="608" y1="124" x2="658" y2="124" stroke="#334155" stroke-width="2" marker-end="url(#arrow)"/>

  <rect x="665" y="90" width="235" height="68" rx="8" fill="#F0FDF4" stroke="#16A34A" stroke-width="1.5"/>
  <text x="782" y="114" text-anchor="middle" class="box-title">Inventaris &amp; Gap Analysis</text>
  <text x="782" y="132" text-anchor="middle" class="box-sub">res/layout/ · res/raw/ · assets/</text>
  <text x="782" y="148" text-anchor="middle" class="box-sub">Pemetaan 18 Fitur Inti Luring</text>

  <!-- Arrow Tahap 1 -> Tahap 2 -->
  <line x1="480" y1="176" x2="480" y2="208" stroke="#334155" stroke-width="2" marker-end="url(#arrow)"/>

  <!-- TAHAP 2 -->
  <rect x="40" y="216" width="880" height="248" rx="10" fill="#F8FAFC" stroke="#CBD5E1" stroke-width="1.5"/>
  <text x="58" y="238" class="phase">TAHAP 2 — ARSITEKTUR REKONSTRUKSI ARCHSCAN (OFFLINE-FIRST)</text>

  <!-- Flutter Layer -->
  <rect x="60" y="252" width="840" height="72" rx="8" fill="#EFF6FF" stroke="#1D4ED8" stroke-width="1.6"/>
  <rect x="74" y="264" width="170" height="22" rx="4" fill="#1D4ED8"/>
  <text x="159" y="279" text-anchor="middle" class="pill">FRONTEND — FLUTTER</text>
  <text x="260" y="279" class="box-title">Arsitektur Layered MVVM</text>
  <text x="74" y="308" class="mono">Views (lib/features/*/widgets/)  →  ViewModels (ChangeNotifier)  →  DocumentRepository (Local Storage)</text>

  <!-- FFI Bridge -->
  <line x1="480" y1="324" x2="480" y2="376" stroke="#334155" stroke-width="2.2" marker-end="url(#arrow)" marker-start="url(#arrow)"/>
  <rect x="260" y="336" width="440" height="26" rx="13" fill="#0F172A"/>
  <text x="480" y="353" text-anchor="middle" class="pill">dart:ffi · C-ABI Zero-Serialization (arch_scan_bridge.dart)</text>

  <!-- Rust Layer -->
  <rect x="60" y="382" width="840" height="68" rx="8" fill="#FFF7ED" stroke="#C2410C" stroke-width="1.6"/>
  <rect x="74" y="394" width="210" height="22" rx="4" fill="#C2410C"/>
  <text x="179" y="409" text-anchor="middle" class="pill">CORE ENGINE — RUST (.so)</text>
  <text x="300" y="409" class="box-title">libarch_scan_core.so (Memory-Safe Native Core)</text>

  <rect x="74" y="422" width="148" height="20" rx="4" fill="#FFEDD5" stroke="#FB923C"/>
  <text x="148" y="436" text-anchor="middle" class="mono">detection.rs</text>
  <rect x="234" y="422" width="154" height="20" rx="4" fill="#FFEDD5" stroke="#FB923C"/>
  <text x="311" y="436" text-anchor="middle" class="mono">perspective.rs</text>
  <rect x="400" y="422" width="166" height="20" rx="4" fill="#FFEDD5" stroke="#FB923C"/>
  <text x="483" y="436" text-anchor="middle" class="mono">enhancement.rs</text>
  <rect x="578" y="422" width="148" height="20" rx="4" fill="#FFEDD5" stroke="#FB923C"/>
  <text x="652" y="436" text-anchor="middle" class="mono">pdf.rs (4 Preset)</text>
  <rect x="738" y="422" width="148" height="20" rx="4" fill="#FFEDD5" stroke="#FB923C"/>
  <text x="812" y="436" text-anchor="middle" class="mono">crypto.rs (RC4)</text>

  <!-- Arrow Tahap 2 -> Tahap 3 -->
  <line x1="480" y1="464" x2="480" y2="496" stroke="#334155" stroke-width="2" marker-end="url(#arrow)"/>

  <!-- TAHAP 3 -->
  <rect x="40" y="504" width="880" height="96" rx="10" fill="#F8FAFC" stroke="#CBD5E1" stroke-width="1.5"/>
  <text x="58" y="526" class="phase">TAHAP 3 — PENGUJIAN &amp; EVALUASI EMPIRIS</text>

  <rect x="60" y="538" width="262" height="48" rx="7" fill="#FFFFFF" stroke="#64748B" stroke-width="1.2"/>
  <text x="191" y="558" text-anchor="middle" class="box-title">1. Akurasi REA MCP</text>
  <text x="191" y="575" text-anchor="middle" class="box-sub">TP/FP/FN · Precision &amp; Recall</text>

  <rect x="349" y="538" width="262" height="48" rx="7" fill="#FFFFFF" stroke="#64748B" stroke-width="1.2"/>
  <text x="480" y="558" text-anchor="middle" class="box-title">2. Feature Parity &amp; Uji Unit</text>
  <text x="480" y="575" text-anchor="middle" class="box-sub">cargo test · flutter analyze/test</text>

  <rect x="638" y="538" width="262" height="48" rx="7" fill="#FFFFFF" stroke="#64748B" stroke-width="1.2"/>
  <text x="769" y="558" text-anchor="middle" class="box-title">3. Benchmark Performa</text>
  <text x="769" y="575" text-anchor="middle" class="box-sub">Rust vs Dart AOT · Kompresi PDF</text>
</svg>
"""
    svg_path = os.path.join(OUT_DIR, "fig1_arsitektur_metodologi.svg")
    png_path = os.path.join(OUT_DIR, "fig1_arsitektur_metodologi.png")
    with open(svg_path, "w") as f:
        f.write(svg)
    svg_to_png(svg_path, png_path, width_px=2400)
    print("Built:", png_path)


def build_fig2():
    # Grouped bar chart: Dart AOT vs Rust --release (ms) on 899x1600 Real Photo RGB
    data = [
        ("Grayscale &amp; B&amp;W\n(Otsu)", 9.99, 5.56, "1,80×"),
        ("Magic Color\n(Contrast/Bright.)", 48.16, 9.64, "5,00×"),
        ("Perspective Warp\n(Bilinear Homog.)", 51.81, 50.46, "1,03×"),
    ]
    W, H = 820, 470
    x0, y0, x1, y1 = 92, 78, 780, 365
    max_val = 65.0
    chart_h = y1 - y0
    chart_w = x1 - x0

    lines = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">',
        """  <style>
    .title { font-family: 'DejaVu Sans', sans-serif; font-size: 15px; font-weight: bold; fill: #0F172A; }
    .sub { font-family: 'DejaVu Sans', sans-serif; font-size: 11.5px; fill: #475569; }
    .axis { font-family: 'DejaVu Sans', sans-serif; font-size: 11.5px; fill: #334155; }
    .val { font-family: 'DejaVu Sans', sans-serif; font-size: 11px; font-weight: bold; fill: #0F172A; }
    .badge { font-family: 'DejaVu Sans', sans-serif; font-size: 11px; font-weight: bold; fill: #065F46; }
  </style>""",
        f'  <rect width="{W}" height="{H}" fill="#FFFFFF"/>',
        f'  <text x="{W/2}" y="30" text-anchor="middle" class="title">Perbandingan Waktu Eksekusi Pemrosesan Citra: Dart AOT vs Rust (--release)</text>',
        f'  <text x="{W/2}" y="50" text-anchor="middle" class="sub">Foto Dokumen Nyata (899 × 1600 px, 10 Iterasi, Algoritma Identik — Lebih Rendah Lebih Baik)</text>',
    ]

    # Horizontal gridlines & Y ticks
    for tick in range(0, 66, 10):
        ty = y1 - (tick / max_val) * chart_h
        stroke = "#94A3B8" if tick == 0 else "#E2E8F0"
        lines.append(f'  <line x1="{x0}" y1="{ty:.1f}" x2="{x1}" y2="{ty:.1f}" stroke="{stroke}" stroke-width="1"/>')
        lines.append(f'  <text x="{x0-10}" y="{ty+4:.1f}" text-anchor="end" class="axis">{tick}</text>')

    lines.append(f'  <line x1="{x0}" y1="{y0}" x2="{x0}" y2="{y1}" stroke="#64748B" stroke-width="1.2"/>')
    lines.append(f'  <text x="26" y="{(y0+y1)/2}" text-anchor="middle" transform="rotate(-90 26 {(y0+y1)/2})" class="axis" font-weight="bold">Waktu Eksekusi Rata-Rata (ms)</text>')

    # Legend
    lines.append('  <rect x="275" y="432" width="16" height="12" rx="2" fill="#3B82F6"/>')
    lines.append('  <text x="298" y="442" class="axis">Dart AOT (dart compile exe)</text>')
    lines.append('  <rect x="475" y="432" width="16" height="12" rx="2" fill="#EA580C"/>')
    lines.append('  <text x="498" y="442" class="axis">Rust (--release)</text>')

    group_w = chart_w / len(data)
    bar_w = 56
    gap = 12
    for idx, (label, dart_ms, rust_ms, speedup) in enumerate(data):
        cx = x0 + group_w * (idx + 0.5)
        bx1 = cx - bar_w - gap / 2
        bx2 = cx + gap / 2
        h1 = (dart_ms / max_val) * chart_h
        h2 = (rust_ms / max_val) * chart_h
        by1 = y1 - h1
        by2 = y1 - h2

        lines.append(f'  <rect x="{bx1:.1f}" y="{by1:.1f}" width="{bar_w}" height="{h1:.1f}" rx="4" fill="#3B82F6"/>')
        lines.append(f'  <rect x="{bx2:.1f}" y="{by2:.1f}" width="{bar_w}" height="{h2:.1f}" rx="4" fill="#EA580C"/>')
        lines.append(f'  <text x="{bx1+bar_w/2:.1f}" y="{by1-7:.1f}" text-anchor="middle" class="val">{dart_ms:.2f} ms</text>')
        lines.append(f'  <text x="{bx2+bar_w/2:.1f}" y="{by2-7:.1f}" text-anchor="middle" class="val">{rust_ms:.2f} ms</text>')

        # Speedup pill above tallest bar
        top_y = min(by1, by2) - 36
        lines.append(f'  <rect x="{cx-48:.1f}" y="{top_y:.1f}" width="96" height="22" rx="11" fill="#D1FAE5" stroke="#10B981"/>')
        lines.append(f'  <text x="{cx:.1f}" y="{top_y+15:.1f}" text-anchor="middle" class="badge">{speedup} cepat</text>')

        parts = label.split("\n")
        lines.append(f'  <text x="{cx:.1f}" y="{y1+22}" text-anchor="middle" class="axis" font-weight="bold">{parts[0]}</text>')
        if len(parts) > 1:
            lines.append(f'  <text x="{cx:.1f}" y="{y1+38}" text-anchor="middle" class="sub">{parts[1]}</text>')

    lines.append("</svg>")
    svg_path = os.path.join(OUT_DIR, "fig2_benchmark_rust_vs_dart.svg")
    png_path = os.path.join(OUT_DIR, "fig2_benchmark_rust_vs_dart.png")
    with open(svg_path, "w") as f:
        f.write("\n".join(lines))
    svg_to_png(svg_path, png_path, width_px=2400)
    print("Built:", png_path)


def build_fig3():
    # Dual panel PDF compression chart: 1-page & 5-page Real Scanned Textbook Page
    W, H = 940, 450
    panels = [
        {
            "title": "(a) Dokumen 1 Halaman (Hasil Pindai Nyata)",
            "x0": 82, "x1": 438, "max_kb": 250.0, "ticks": [0, 50, 100, 150, 200, 250],
            "rows": [
                ("Original", 201.2, "0%", "34,4 ms"),
                ("High", 201.2, "0%", "25,3 ms"),
                ("Medium", 139.2, "-30,8%", "26,2 ms"),
                ("Low", 104.3, "-48,1%", "28,3 ms"),
            ],
        },
        {
            "title": "(b) Dokumen 5 Halaman (Hasil Pindai Nyata)",
            "x0": 545, "x1": 905, "max_kb": 1200.0, "ticks": [0, 250, 500, 750, 1000],
            "rows": [
                ("Original", 1004.8, "0%", "141,8 ms"),
                ("High", 1004.8, "0%", "131,4 ms"),
                ("Medium", 694.8, "-30,8%", "134,0 ms"),
                ("Low", 520.3, "-48,2%", "149,5 ms"),
            ],
        },
    ]
    y0, y1 = 92, 355
    chart_h = y1 - y0
    colors = ["#64748B", "#3B82F6", "#0D9488", "#16A34A"]

    lines = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">',
        """  <style>
    .title { font-family: 'DejaVu Sans', sans-serif; font-size: 15.5px; font-weight: bold; fill: #0F172A; }
    .ptitle { font-family: 'DejaVu Sans', sans-serif; font-size: 13px; font-weight: bold; fill: #1E293B; }
    .sub { font-family: 'DejaVu Sans', sans-serif; font-size: 10.5px; fill: #475569; }
    .axis { font-family: 'DejaVu Sans', sans-serif; font-size: 11px; fill: #334155; }
    .val { font-family: 'DejaVu Sans', sans-serif; font-size: 10.5px; font-weight: bold; fill: #0F172A; }
    .save { font-family: 'DejaVu Sans', sans-serif; font-size: 10px; font-weight: bold; fill: #065F46; }
  </style>""",
        f'  <rect width="{W}" height="{H}" fill="#FFFFFF"/>',
        f'  <text x="{W/2}" y="30" text-anchor="middle" class="title">Evaluasi Ukuran Berkas dan Waktu Ekspor PDF Multi-Preset (Rust pdf.rs)</text>',
        f'  <text x="{W/2}" y="49" text-anchor="middle" class="sub">Rata-rata 5 Iterasi pada Foto Dokumen Nyata — Persentase Menunjukkan Penghematan terhadap Baseline Original</text>',
    ]

    for p in panels:
        x0, x1 = p["x0"], p["x1"]
        cw = x1 - x0
        lines.append(f'  <text x="{(x0+x1)/2}" y="76" text-anchor="middle" class="ptitle">{p["title"]}</text>')
        for tk in p["ticks"]:
            ty = y1 - (tk / p["max_kb"]) * chart_h
            stroke = "#94A3B8" if tk == 0 else "#E2E8F0"
            lines.append(f'  <line x1="{x0}" y1="{ty:.1f}" x2="{x1}" y2="{ty:.1f}" stroke="{stroke}" stroke-width="1"/>')
            lines.append(f'  <text x="{x0-8}" y="{ty+4:.1f}" text-anchor="end" class="axis">{tk:,}</text>'.replace(",", "."))
        lines.append(f'  <line x1="{x0}" y1="{y0}" x2="{x0}" y2="{y1}" stroke="#64748B" stroke-width="1.2"/>')
        lines.append(f'  <text x="{x0-56}" y="{(y0+y1)/2}" text-anchor="middle" transform="rotate(-90 {x0-56} {(y0+y1)/2})" class="axis" font-weight="bold">Ukuran PDF (KB)</text>')

        step = cw / 4
        bw = 52
        for idx, (preset, kb, comp, t_str) in enumerate(p["rows"]):
            cx = x0 + step * (idx + 0.5)
            bx = cx - bw / 2
            bh = (kb / p["max_kb"]) * chart_h
            by = y1 - bh
            lines.append(f'  <rect x="{bx:.1f}" y="{by:.1f}" width="{bw}" height="{bh:.1f}" rx="4" fill="{colors[idx]}"/>')
            kb_txt = f"{kb:,.1f}".replace(",", "X").replace(".", ",").replace("X", ".")
            lines.append(f'  <text x="{cx:.1f}" y="{by-6:.1f}" text-anchor="middle" class="val">{kb_txt} KB</text>')
            if comp != "0%":
                lines.append(f'  <rect x="{cx-25:.1f}" y="{by-34:.1f}" width="50" height="17" rx="8" fill="#D1FAE5" stroke="#10B981"/>')
                lines.append(f'  <text x="{cx:.1f}" y="{by-22:.1f}" text-anchor="middle" class="save">{comp}</text>')
            lines.append(f'  <text x="{cx:.1f}" y="{y1+20}" text-anchor="middle" class="axis" font-weight="bold">{preset}</text>')
            lines.append(f'  <text x="{cx:.1f}" y="{y1+36}" text-anchor="middle" class="sub">{t_str}</text>')

    lines.append(f'  <text x="{W/2}" y="428" text-anchor="middle" class="sub">Catatan: Nilai di bawah nama preset menunjukkan rata-rata waktu ekspor PDF (ms) melalui ArchScanBridge.generateConfiguredPdf.</text>')
    lines.append("</svg>")
    svg_path = os.path.join(OUT_DIR, "fig3_kompresi_pdf.svg")
    png_path = os.path.join(OUT_DIR, "fig3_kompresi_pdf.png")
    with open(svg_path, "w") as f:
        f.write("\n".join(lines))
    svg_to_png(svg_path, png_path, width_px=2400)
    print("Built:", png_path)


def build_fig4():
    # 4-panel visual pipeline comparison from actual Rust FFI output on real smartphone photo
    items = [
        ("(a) Foto Dokumen Asli\n(Miring, Rotasi & Bayangan)", os.path.join(EXP_DIR, "real_doc.jpg")),
        ("(b) Perspective Warp + Rotasi\n(Homografi Rust)", os.path.join(EXP_DIR, "out_rust_warp.jpg")),
        ("(c) Filter Magic Color\n(Latar Putih & Kontras Tajam)", os.path.join(EXP_DIR, "out_rust_magic.jpg")),
        ("(d) Filter Adaptive B&W\n(Binarisasi Siap OCR)", os.path.join(EXP_DIR, "out_rust_bw.jpg")),
    ]
    pw, ph = 520, 735
    pad = 40
    top_h = 110
    bottom_h = 105
    total_w = pad * 5 + pw * 4
    total_h = top_h + ph + bottom_h

    canvas = Image.new("RGB", (total_w, total_h), (255, 255, 255))
    draw = ImageDraw.Draw(canvas)
    font_title = ImageFont.truetype("/usr/share/fonts/TTF/DejaVuSans-Bold.ttf", 38)
    font_cap = ImageFont.truetype("/usr/share/fonts/TTF/DejaVuSans-Bold.ttf", 26)
    font_sub = ImageFont.truetype("/usr/share/fonts/TTF/DejaVuSans.ttf", 22)

    title = "Perbandingan Visual Tahapan Pipeline Pemrosesan Citra Engine Rust (ArchScan)"
    tb = draw.textbbox((0, 0), title, font=font_title)
    draw.text(((total_w - (tb[2] - tb[0])) // 2, 34), title, fill=(15, 23, 42), font=font_title)

    for i, (caption, path) in enumerate(items):
        x = pad + i * (pw + pad)
        y = top_h
        with Image.open(path) as im:
            thumb = im.convert("RGB").resize((pw, ph), Image.Resampling.LANCZOS)
        canvas.paste(thumb, (x, y))
        draw.rectangle([x - 2, y - 2, x + pw + 2, y + ph + 2], outline=(100, 116, 139), width=3)

        line1, line2 = caption.split("\n")
        b1 = draw.textbbox((0, 0), line1, font=font_cap)
        b2 = draw.textbbox((0, 0), line2, font=font_sub)
        draw.text((x + (pw - (b1[2] - b1[0])) // 2, y + ph + 18), line1, fill=(15, 23, 42), font=font_cap)
        draw.text((x + (pw - (b2[2] - b2[0])) // 2, y + ph + 54), line2, fill=(71, 85, 105), font=font_sub)

    out_path = os.path.join(OUT_DIR, "fig4_visual_pipeline_rust.png")
    canvas.save(out_path, dpi=(300, 300))
    print("Built:", out_path)


if __name__ == "__main__":
    build_fig1()
    build_fig2()
    build_fig3()
    build_fig4()
