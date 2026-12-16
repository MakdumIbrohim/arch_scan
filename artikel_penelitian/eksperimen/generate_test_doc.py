#!/usr/bin/env python3
"""
Generate a realistic high-resolution A4 300 DPI (2480 x 3508 px) synthetic
scanned document image with uneven illumination, header, paragraph lines,
and table borders for reproducible Rust FFI vs Dart AOT and PDF benchmarks.
"""
import os
import random
from PIL import Image, ImageDraw

OUT_DIR = "artikel_penelitian/eksperimen/output"
os.makedirs(OUT_DIR, exist_ok=True)

W, H = 2480, 3508
img = Image.new("RGB", (W, H), (235, 232, 224))
draw = ImageDraw.Draw(img)

# Simulate dark table background border around slightly skewed paper
draw.rectangle([0, 0, W, H], fill=(42, 46, 52))
paper_poly = [(140, 180), (2340, 140), (2380, 3360), (110, 3390)]
draw.polygon(paper_poly, fill=(242, 239, 232))

# Simulate subtle shadow/uneven lighting bands on paper
for y in range(200, 3340, 8):
    shade = int(242 - 28 * ((y - 200) / 3140.0) * 0.6)
    draw.line([(160, y), (2320, y)], fill=(shade, shade - 2, shade - 6), width=8)

# Draw title & simulated text paragraphs + table
draw.rectangle([280, 320, 2180, 410], fill=(30, 35, 45))
rng = random.Random(42)
y = 500
for para in range(8):
    for line in range(6):
        x = 280
        line_end = 2160 if line < 5 else rng.randint(1100, 1800)
        while x < line_end:
            word_w = rng.randint(45, 190)
            if x + word_w > line_end:
                break
            draw.rectangle([x, y, x + word_w, y + 26], fill=(38, 40, 44))
            x += word_w + rng.randint(18, 34)
        y += 48
    y += 45

# Draw a structured table near the bottom
tx0, ty0, tx1, ty1 = 280, 2750, 2180, 3200
draw.rectangle([tx0, ty0, tx1, ty1], outline=(25, 25, 25), width=5)
for row in range(1, 5):
    ry = ty0 + row * 90
    draw.line([(tx0, ry), (tx1, ry)], fill=(25, 25, 25), width=4)
for col in range(1, 4):
    cx = tx0 + col * 475
    draw.line([(cx, ty0), (cx, ty1)], fill=(25, 25, 25), width=4)

jpg_path = os.path.join(OUT_DIR, "test_doc_a4_300dpi.jpg")
rgb_path = os.path.join(OUT_DIR, "test_doc_a4_300dpi.rgb")
img.save(jpg_path, "JPEG", quality=92)
with open(rgb_path, "wb") as f:
    f.write(img.tobytes())

print(f"Generated {jpg_path} ({os.path.getsize(jpg_path)} bytes, {W}x{H})")
print(f"Generated {rgb_path} ({os.path.getsize(rgb_path)} bytes)")
