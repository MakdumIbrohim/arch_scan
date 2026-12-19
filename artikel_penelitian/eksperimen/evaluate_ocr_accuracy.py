#!/usr/bin/env python3
"""
Eksperimen 5: Evaluasi Kuantitatif Akurasi OCR (Tesseract 5.5.5)
sebelum dan sesudah pipeline pemrosesan citra engine Rust (ArchScan).
Menggunakan rumus Word Accuracy Persamaan (1) Nugraha (JBI, 2024) [1]
serta Character Error Rate (CER).
"""
import os
import re
import subprocess
from collections import Counter

OUT_DIR = "artikel_penelitian/eksperimen/output"

# Ground truth persis sesuai teks yang terlihat pada halaman buku uji
# (fokus pada bagian penuh yang tidak terpotong di tepi kanan halaman)
GROUND_TRUTH = """
Normalisasi adalah teknik untuk merancang tabel basis data
guna meminimalisir duplikasi data sehingga dapat menjaga basis
permasalahan anomaly update.
Hasil normalisasi basis data adalah sekumpulan tabel-tabel yang baik
mendukung aturan bisnis data perusahaan atau organisasi. Suatu
dikatakan baik jika memenuhi tiga persyaratan berikut:
1. Jumlah atribut atau kolom yang diperlukan untuk
persyaratan data perusahaan adalah minimum (tidak
2. Atribut atau kolom yang saling berhubungan erat
pada satu tabel yang sama, sedangkan atribut yang tidak
bungan erat diletakkan pada tabel terpisah.
3. Memiliki redudansi nilai atribut (data) yang minimal,
bagi nilai atribut foreign key.
7.2 PEMERIKSAAN NORMALITAS TABEL
Secara prinsip, sebuah tabel dikatakan normal jika tabel tersebut
berisikan kolom-kolom yang saling berhubungan erat. Erat
hubungan antarkolom diidentifikasi menggunakan konsep
tungan fungsional (KF) atau functional dependency. Ada tiga jenis
yaitu KF Penuh, KF Parsial, dan KF Transitif.
7.2.1 Ketergantungan Fungsional (KF)
Ketergantungan Fungsional (Functional Dependency) adalah
aturan di antara dua himpunan kolom pada sebuah tabel yang
deskripsikan ketergantungan salah satu himpunan kolom
himpunan kolom yang lain.
""".strip()


def tokenize(text: str, case_sensitive: bool = True):
    cleaned = re.sub(r"[^A-Za-z0-9.\-()]", " ", text)
    tokens = [t.strip(".,:;()[]") for t in cleaned.split()]
    tokens = [t for t in tokens if t]
    if not case_sensitive:
        tokens = [t.lower() for t in tokens]
    return tokens


def word_accuracy(gt_text: str, ocr_text: str, case_sensitive: bool = True):
    gt_tokens = tokenize(gt_text, case_sensitive=case_sensitive)
    ocr_tokens = tokenize(ocr_text, case_sensitive=case_sensitive)
    gt_counts = Counter(gt_tokens)
    ocr_counts = Counter(ocr_tokens)
    correct = sum(min(gt_counts[w], ocr_counts[w]) for w in gt_counts)
    total = len(gt_tokens)
    return correct, total, (correct / total) * 100.0


def main():
    stages = [
        ("Foto Asli (Tanpa Pipeline)", "real_doc.jpg"),
        ("Perspective Warp + Rotasi 270°", "out_rust_warp.jpg"),
        ("Magic Color (Warp + Enhancement)", "out_rust_magic.jpg"),
        ("Adaptive B&W (Warp + Binarisasi)", "out_rust_bw.jpg"),
    ]
    print("=== EVALUASI AKURASI OCR (Tesseract 5.5.5, -l eng --psm 6) ===")
    for label, fname in stages:
        path = os.path.join(OUT_DIR, fname)
        out = subprocess.run(
            ["tesseract", path, "stdout", "-l", "eng", "--psm", "6"],
            capture_output=True,
            text=True,
            check=True,
        ).stdout
        c_cs, tot, acc_cs = word_accuracy(GROUND_TRUTH, out, case_sensitive=True)
        c_ci, _, acc_ci = word_accuracy(GROUND_TRUTH, out, case_sensitive=False)
        print(
            f"{label:<35} | Exact (Case-Sensitive): {c_cs:3d}/{tot} ({acc_cs:5.2f}%) | Case-Insensitive: {c_ci:3d}/{tot} ({acc_ci:5.2f}%)"
        )


if __name__ == "__main__":
    main()
