# Referensi Analisis REA MCP & Matriks Perbandingan Fitur

Dokumen ini merangkum bukti hasil inspeksi statis menggunakan **REA MCP** (`rea-agents`) terhadap berkas APK target serta pemetaannya terhadap implementasi proyek `arch_scan`.

---

## 1. Identitas Artefak Target (Hasil `inspect_apk_signature` & `inspect_artifact`)
- **Nama File:** `camscanner_real.apk` (CamScanner `v5.41.0.20210414`)
- **Ukuran:** `41.388.149` byte (~41,4 MB)
- **SHA-256:** `78f0de11b3ceb7ea3114d5070db7e9c960b7937bf32f5ee6c929d1d102962be4`
- **Skema Signing:** `v1`, `v2`, `v3` (`strongest_scheme: v3`, `source_stamp_present: true`)
- **Struktur Paket:** Split Base APK (`META-INF/BNDLTOOL.SF`), `5.524` total entri berkas (`classes.dex` – `classes5.dex`, `resources.arsc`, `AndroidManifest.xml`, `res/`, `assets/`).
- **Keterbatasan Tercatat:**
  - `inspect_android_package` membutuhkan `REA_JADX_MCP_JAR` (belum dikonfigurasi), sehingga analisis diarahkan melalui `inspect_artifact` dan `inspect_analysis_view` pada resource `res/layout/*`, `res/raw/*`, dan `assets/*`.
  - Library native `.so` berada di split APK terpisah (`split_config.arm64_v8a.apk`).

---

## 2. Pemetaan Fitur Target (`camscanner_real.apk`) vs `arch_scan`

| Fitur di `camscanner_real.apk` | Bukti Resource di APK Target | Status di `arch_scan` | Lokasi Implementasi di `arch_scan/` |
| :--- | :--- | :--- | :--- |
| **Single & Batch Capture** | `fragment_multi_capture_preview.xml`, `lottie_batch_process.json` | **Terimplementasi** | `lib/screens/camera_scan_screen.dart`, `batch_process_screen.dart` |
| **Live Edge Preview (Kamera)** | `dialog_capture_preview_trim.xml` | **Terimplementasi** | `lib/features/camera/viewmodel/camera_scan_viewmodel.dart`, `rust/src/detection.rs` |
| **Auto-Crop & Perspective** | `lottie_nps_crop.json` | **Terimplementasi** | `lib/screens/crop_screen.dart`, `rust/src/perspective.rs` |
| **Filter & Image Restore** | `lottie_nps_filter.json`, `lottie_loading_to_image_restore.json` | **Terimplementasi** | `lib/screens/filter_screen.dart`, `rust/src/enhancement.rs` (`FilterType::Restore`) |
| **Book Mode (Split 2 Hal.)** | `ac_book_edit.xml`, `fragment_booksplitter_edit.xml` | **Terimplementasi** | `rust/src/enhancement.rs::split_book_image`, `camera_scan_screen.dart` |
| **ID Card 2 Sisi & Pas Foto** | `include_certificate_viewfindder.xml`, `activity_various_certificate_photo.xml` | **Terimplementasi** | `lib/screens/id_card_scan_screen.dart`, `id_photo_screen.dart` |
| **OCR & Batch OCR** | `activity_ocr.xml`, `ac_batch_ocr_prepare.xml` | **Terimplementasi** | `lib/screens/ocr_screen.dart`, `lib/features/ocr/viewmodel/ocr_viewmodel.dart` |
| **OCR Tabel ke Excel/CSV** | `dialog_ocr_excel.xml`, `image_scan_excel_bottom_tips.xml` | **Terimplementasi** | `lib/features/ocr/widgets/ocr_table_view.dart` |
| **Tanda Tangan Digital** | `activity_signature.xml`, `activity_pdf_signature.xml` | **Terimplementasi** | `lib/widgets/signature_pad.dart`, `rust/src/enhancement.rs` |
| **Magic Eraser (Inpainting)** | `assets/samm_embeded_soundeffect/eraser_draw.ogg` | **Terimplementasi** | `lib/screens/erase_screen.dart`, `rust/src/enhancement.rs` |
| **Scan QR (Terintegrasi)** | `res/drawable/bg_qrcode_svg.xml` | **Terimplementasi** | `lib/screens/camera_scan_screen.dart` (mode `Kode QR`) |
| **PDF Password & Watermark** | `dialog_pdf_editing_encrypt.xml`, `dialog_pdf_editing_watermark.xml` | **Terimplementasi** | `rust/src/crypto.rs`, `rust/src/pdf.rs`, `pdf_export_sheet.dart` |
| **Kompresi & Ukuran Kertas PDF** | `activity_pdf_kit_compress.xml`, `add_pdf_size_dialog.xml` | **Terimplementasi** | `rust/src/pdf.rs` (`A4`, `Letter`, `F4`, `Legal`, `Fit`; `Original`–`Low`) |
| **Split / Merge PDF** | `dialog_pdf_move.xml`, `lottie_pdf_kit_move.json` | **Terimplementasi** | `document_detail_screen.dart`, `home_viewmodel.dart` |
| **Export ke Word (`.docx`)** | `complete_pdf_to_word.xml`, `lottie_loading_to_word.json` | **Terimplementasi** | `lib/services/docx_exporter.dart` |
| **Folder Privat Terkunci PIN** | `offline_folder_password_layout.xml` | **Terimplementasi** | `lib/features/home/widgets/documents_tab_view.dart`, `document_storage.dart` |
| **Full-Text Search OCR** | `main_doc_search_ocr_button.xml` | **Terimplementasi** | `lib/models/document_model.dart::findOcrMatch`, `home_viewmodel.dart` |
| **Cloud Sync & Cloud OCR** | `layout_cloud_ocr.xml`, `dialog_share_pdf_to_cs_layout.xml` | **Di luar cakupan** | Sengaja ditunda (fokus offline/lokal) |
| **Curved Dewarp / PPT** | `lottie_surface_correction_guide.json`, `activity_ppt_preview.xml` | **Belum** | Kandidat pengembangan lanjutan |

---

## 3. Protokol Pengambilan Data Uji (Untuk Bab 4)
1. **Uji Kompresi PDF:** Siapkan 3 dokumen uji (1 halaman teks, 5 halaman campuran, 10 halaman foto resolusi tinggi), ekspor dengan preset `Original`, `High`, `Medium`, `Low`, lalu catat ukuran berkas akhir (KB/MB) dan keterbacaan visual.
2. **Uji Akurasi REA MCP:** Ambil sampel `N` layout/fitur dari `camscanner_real.apk`, cocokkan hasil identifikasi REA MCP dengan verifikasi manual untuk menghitung `Precision = TP / (TP + FP)` dan `Recall = TP / (TP + FN)`.
3. **Uji Kestabilan Kode:** Lampirkan log `cargo test`, `flutter test`, dan `flutter analyze`.
