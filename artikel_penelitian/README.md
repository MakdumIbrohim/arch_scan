# Artikel Penelitian

**Judul:**  
*Pemanfaatan Reverse Engineering Assistant (REA) MCP dalam Rekonstruksi Aplikasi Pemindai Dokumen Berbasis Flutter dan Rust FFI*

## Struktur Folder
Simpan draf artikel ilmiah, naskah bab penelitian (`.docx` / `.pdf` / `.md`), gambar diagram arsitektur, dan tabel hasil pengujian di folder ini.

## Ringkasan Pokok Penelitian
1. **Latar Belakang & Tujuan:** Memanfaatkan agen **REA (*Reverse Engineering Assistant*) berbasis Model Context Protocol (MCP)** untuk menganalisis struktur artefak dan fitur aplikasi pemindai dokumen komersial (studi kasus: CamScanner), lalu merekonstruksinya dengan arsitektur hybrid **Flutter (MVVM)** + **Rust Core (`dart:ffi`)**.
2. **Evaluasi & Metrik:**
   - Akurasi pemetaan artefak & fitur oleh REA MCP.
   - Tingkat kesesuaian fitur (*Feature Parity*) antara target referensi dan hasil rekonstruksi `arch_scan`.
   - Performa eksekusi native Rust (kompresi PDF, enkripsi RC4/MD5, deteksi tepi, filter restorasi).
