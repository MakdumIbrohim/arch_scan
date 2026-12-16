#!/usr/bin/env python3
"""
Eksperimen 1: Verifikasi Manual Kontainer APK terhadap Hasil Pemetaan REA MCP.
Menghitung TP, FP, FN, Precision, dan Recall untuk Tabel 2 naskah JBI 2026.
"""
import hashlib
import os
import sys
import zipfile

CANDIDATE_PATHS = [
    "/home/makdumibrohim/Projects/reverse-apk/camscanner_real.apk",
    "/home/makdumibrohim/Projects/reverse-apk/camscanner-5-41-0-20210414.apk",
    "/home/makdumibrohim/.local/share/waydroid/data/media/0/Android/data/com.uptodown/files/Apps/com.intsig.camscanner54102/camscanner-5-41-0-20210414.apk",
    "/tmp/camscanner_real.apk",
]

# Nilai yang dilaporkan REA MCP di refrensi/analisis_rea_camscanner.md
REA_REPORTED_SIZE = 41388149
REA_REPORTED_SHA256 = "78f0de11b3ceb7ea3114d5070db7e9c960b7937bf32f5ee6c929d1d102962be4"
REA_REPORTED_ENTRIES = 5524

# Daftar resource yang dilaporkan REA MCP per kategori
REA_LAYOUTS = [
    "fragment_multi_capture_preview.xml",
    "dialog_capture_preview_trim.xml",
    "ac_book_edit.xml",
    "fragment_booksplitter_edit.xml",
    "include_certificate_viewfindder.xml",
    "activity_various_certificate_photo.xml",
    "activity_ocr.xml",
    "ac_batch_ocr_prepare.xml",
    "dialog_ocr_excel.xml",
    "image_scan_excel_bottom_tips.xml",
    "activity_signature.xml",
    "activity_pdf_signature.xml",
    "dialog_pdf_editing_encrypt.xml",
    "dialog_pdf_editing_watermark.xml",
    "activity_pdf_kit_compress.xml",
    "add_pdf_size_dialog.xml",
    "dialog_pdf_move.xml",
    "complete_pdf_to_word.xml",
    "offline_folder_password_layout.xml",
    "main_doc_search_ocr_button.xml",
    "layout_cloud_ocr.xml",
    "dialog_share_pdf_to_cs_layout.xml",
    "activity_ppt_preview.xml",
]

REA_RAW_AND_ASSETS = [
    "lottie_batch_process.json",
    "lottie_nps_crop.json",
    "lottie_nps_filter.json",
    "lottie_loading_to_image_restore.json",
    "lottie_pdf_kit_move.json",
    "lottie_loading_to_word.json",
    "lottie_surface_correction_guide.json",
    "assets/samm_embeded_soundeffect/eraser_draw.ogg",
    "res/drawable/bg_qrcode_svg.xml",
]


def find_apk():
    if len(sys.argv) > 1 and os.path.isfile(sys.argv[1]):
        return sys.argv[1]
    for p in CANDIDATE_PATHS:
        if os.path.isfile(p):
            return p
    return None


def main():
    apk_path = find_apk()
    if not apk_path:
        print("APK target tidak ditemukan di path kandidat.")
        sys.exit(1)

    print(f"APK Target: {apk_path}")
    actual_size = os.path.getsize(apk_path)
    h = hashlib.sha256()
    with open(apk_path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    actual_sha256 = h.hexdigest()

    with zipfile.ZipFile(apk_path, "r") as zf:
        names = zf.namelist()
    names_set = set(names)
    basenames = {os.path.basename(n) for n in names}

    print("\n=== 1. METADATA & SIGNATURE ===")
    meta_checks = [
        ("File Size", actual_size == REA_REPORTED_SIZE, f"REA={REA_REPORTED_SIZE}, Manual={actual_size}"),
        ("SHA-256", actual_sha256 == REA_REPORTED_SHA256, f"REA={REA_REPORTED_SHA256[:16]}..., Manual={actual_sha256[:16]}..."),
        ("META-INF/BNDLTOOL.SF", "META-INF/BNDLTOOL.SF" in names_set, "Split Base APK marker"),
        ("classes.dex - classes5.dex", all(f"classes{'' if i == 1 else i}.dex" in names_set for i in range(1, 6)), "5 DEX files"),
        ("AndroidManifest.xml", "AndroidManifest.xml" in names_set, "Manifest present"),
        ("resources.arsc", "resources.arsc" in names_set, "Resources table present"),
    ]
    meta_tp = sum(1 for _, ok, _ in meta_checks if ok)
    meta_fp = sum(1 for _, ok, _ in meta_checks if not ok)
    for label, ok, detail in meta_checks:
        print(f"  [{'TP' if ok else 'FP'}] {label}: {detail}")
    print(f"  Total Metadata: REA={len(meta_checks)}, TP={meta_tp}, FP={meta_fp}, FN=0")

    print("\n=== 2. INVENTARIS ENTRI KONTAINER ===")
    actual_entries = len(names)
    layout_total = sum(1 for n in names if n.startswith("res/layout"))
    raw_total = sum(1 for n in names if n.startswith("res/raw"))
    assets_total = sum(1 for n in names if n.startswith("assets/"))
    print(f"  REA reported entries : {REA_REPORTED_ENTRIES}")
    print(f"  Manual zip entries   : {actual_entries}")
    print(f"  Match                : {actual_entries == REA_REPORTED_ENTRIES}")
    print(f"  Breakdown manual     : res/layout*={layout_total}, res/raw*={raw_total}, assets/={assets_total}")

    print("\n=== 3. VERIFIKASI RESOURCE LAYOUT (res/layout/) ===")
    lay_tp = 0
    lay_fp = 0
    for item in REA_LAYOUTS:
        found = item in basenames or f"res/layout/{item}" in names_set
        if found:
            lay_tp += 1
        else:
            lay_fp += 1
            print(f"  [FP/MISSING] {item}")
    print(f"  Layout: REA={len(REA_LAYOUTS)}, TP={lay_tp}, FP={lay_fp}")

    print("\n=== 4. VERIFIKASI RESOURCE RAW & ASSETS ===")
    raw_tp = 0
    raw_fp = 0
    for item in REA_RAW_AND_ASSETS:
        found = item in names_set or os.path.basename(item) in basenames
        if found:
            raw_tp += 1
        else:
            raw_fp += 1
            print(f"  [FP/MISSING] {item}")
    print(f"  Raw/Assets: REA={len(REA_RAW_AND_ASSETS)}, TP={raw_tp}, FP={raw_fp}")

    # Cek apakah ada fitur scanner inti di res/layout atau res/raw yang tidak terpetakan di analisis_rea_camscanner.md
    # (FN check terhadap kata kunci modul fitur pemindai dokumen utama)
    feature_keywords = {
        "batch_capture": ["multi_capture", "batch"],
        "crop_trim": ["crop", "trim"],
        "filter_restore": ["filter", "restore"],
        "book_mode": ["book"],
        "id_card_photo": ["certificate", "id_card", "idcard"],
        "ocr": ["ocr"],
        "excel_table": ["excel"],
        "signature": ["signature"],
        "eraser": ["eraser"],
        "qrcode": ["qrcode"],
        "pdf_encrypt": ["encrypt"],
        "pdf_watermark": ["watermark"],
        "pdf_compress": ["compress"],
        "pdf_size": ["pdf_size"],
        "pdf_move_split": ["pdf_move"],
        "word_export": ["word"],
        "folder_password": ["folder_password"],
        "search_ocr": ["search_ocr"],
        "cloud_sync": ["cloud_ocr", "share_pdf_to_cs"],
        "ppt_curved": ["ppt_preview", "surface_correction"],
        "fax_print": ["fax", "print"],
        "translate": ["translate"],
    }
    print("\n=== 5. CEK POTENSI FITUR TERLEWAT (FN) DI APK ===")
    for feat, kws in feature_keywords.items():
        matches = [n for n in names if any(k in n.lower() for k in kws) and (n.startswith("res/layout") or n.startswith("res/raw"))]
        if feat in ("fax_print", "translate") and matches:
            print(f"  [FN-kandidat] {feat}: {len(matches)} resource (contoh: {matches[:3]})")


if __name__ == "__main__":
    main()
