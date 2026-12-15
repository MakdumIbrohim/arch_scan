# Pemanfaatan *Reverse Engineering Assistant* (REA) MCP dalam Rekonstruksi Aplikasi Pemindai Dokumen Berbasis Flutter dan Rust FFI

**Penulis:** `[Nama Penulis]`  
**Program Studi / Instansi:** `[Program Studi / Universitas]`  
**Repositori Proyek:** `https://github.com/MakdumIbrohim/arch_scan`

---

## Abstrak
Pengembangan ulang atau rekonstruksi aplikasi mobile kompleks seperti pemindai dokumen (*document scanner*) sering terkendala pada lamanya proses analisis arsitektur aplikasi pembanding serta tingginya beban komputasi pemrosesan citra di sisi antarmuka. Penelitian ini mengkaji pemanfaatan **Reverse Engineering Assistant (REA) berbasis Model Context Protocol (MCP)** untuk memetakan struktur artefak, resource, dan fitur aplikasi target (*CamScanner v5.41.0.20210414*), lalu merekonstruksi sistem serupa bernama **ArchScan** menggunakan arsitektur hybrid **Flutter (MVVM)** dan **Rust Core via `dart:ffi`**. Evaluasi dilakukan melalui tiga aspek: (1) akurasi identifikasi komponen oleh REA MCP terhadap pengecekan manual, (2) tingkat kesesuaian fitur (*feature parity*), dan (3) pengujian fungsional serta performa engine native Rust.

**Kata Kunci:** *Reverse Engineering Assistant*, *Model Context Protocol*, Flutter, Rust FFI, *Document Scanner*, Rekonstruksi Perangkat Lunak.

---

## 1. Pendahuluan
### 1.1 Latar Belakang
Aplikasi pemindai dokumen mobile modern menuntut dua hal sekaligus: antarmuka yang responsif serta pemrosesan citra berkecepatan tinggi (*perspective warp*, koreksi warna, segmentasi halaman, hingga pembentukan serta enkripsi berkas PDF). Pada tahap perancangan aplikasi pembanding (*cloning* / rekonstruksi), pengembang umumnya melakukan analisis manual terhadap paket APK referensi untuk memahami cakupan fitur dan pipeline pemrosesannya—proses yang memakan waktu jika dilakukan secara konvensional.

Hadirnya **Model Context Protocol (MCP)** memungkinkan agen AI berinteraksi langsung dengan perkakas analisis biner seperti **REA (*Reverse Engineering Assistant*) MCP** secara terstruktur. Di sisi implementasi, pemisahan antara lapisan antarmuka menggunakan **Flutter (arsitektur Layered MVVM)** dan lapisan komputasi native menggunakan **Rust melalui `dart:ffi`** menawarkan performa mendekati C/C++ dengan jaminan keamanan memori (*memory safety*).

### 1.2 Rumusan Masalah
1. Bagaimana efektivitas dan akurasi **REA MCP** dalam memetakan struktur artefak dan fitur pada APK pemindai dokumen target?
2. Bagaimana merancang arsitektur rekonstruksi aplikasi pemindai dokumen (**ArchScan**) dengan pemisahan *frontend* (Flutter MVVM) dan *backend/engine* (Rust FFI)?
3. Bagaimana tingkat kesesuaian fitur (*feature parity*) serta performa dan stabilitas engine hasil rekonstruksi?

### 1.3 Tujuan & Batasan
- **Tujuan:** Memetakan fitur target menggunakan REA MCP, merekonstruksi aplikasi pemindai dokumen offline di `arch_scan/`, serta mengukur akurasi pemetaan REA MCP dan performa sistem.
- **Batasan:** Analisis target dibatasi pada inspeksi statis artefak APK tanpa memodifikasi biner asli; rekonstruksi difokuskan pada pemrosesan lokal/offline tanpa layanan *cloud sync*.

---

## 2. Metode Penelitian

```text
[APK Target: camscanner_real.apk]
               │
               ▼  (Inspeksi Statis: REA MCP)
[Inventaris Artefak, Resource, & Gap Analysis]
               │
               ▼  (Perancangan & Rekonstruksi)
┌─────────────────────────────────────────────┐
│ Frontend (Flutter - Layered MVVM)           │
│ Views -> ViewModels -> DocumentRepository   │
└──────────────────────┬──────────────────────┘
                       │  dart:ffi (C-ABI)
┌──────────────────────▼──────────────────────┐
│ Core Engine (Rust - libarch_scan_core.so)   │
│ detection | perspective | enhancement |     │
│ pdf | crypto                                │
└─────────────────────────────────────────────┘
               │
               ▼  (Pengujian & Evaluasi)
[Akurasi REA | Feature Parity | Uji Unit & Performa]
```

### 2.1 Tahap Analisis dengan REA MCP
Inspeksi dilakukan menggunakan server MCP `rea-agents` terhadap berkas target `camscanner_real.apk` melalui tool:
- `inspect_apk_signature`: Verifikasi metadata skema penandatanganan (v1/v2/v3), ukuran berkas, dan digest SHA-256.
- `inspect_artifact` & `inspect_analysis_view`: Inventarisasi seluruh entri kontainer ZIP/APK (`classes*.dex`, `resources.arsc`, `res/layout/*`, `res/raw/*`, `assets/*`) untuk memetakan daftar fitur nyata secara objektif.

### 2.2 Arsitektur Rekonstruksi (`arch_scan`)
- **UI & State Management:** Pola **Layered MVVM** resmi Flutter (`lib/features/*/viewmodel/`, `lib/features/*/widgets/`, `lib/data/document_repository.dart`) menggunakan `ChangeNotifier` dan `ListenableBuilder`.
- **Jembatan Native (`dart:ffi`):** Binding C-ABI di `lib/core/bridge/arch_scan_bridge.dart` ke fungsi `extern "C"` di `rust/src/bridge.rs`.
- **Engine Rust:**
  - `detection.rs`: Deteksi 4 sudut dokumen berbasis gradien Sobel (baik dari file gambar maupun stream Y-plane kamera).
  - `perspective.rs`: Transformasi perspektif homografi.
  - `enhancement.rs`: Filter citra (*Magic Color*, *B&W*, *Grayscale*, *Sharp*, *Whiteboard*, *Restorasi*), pemotongan buku 2 halaman (*Book Mode*), penggabungan KTP 2 sisi, *long stitch*, *inpainting*, dan komposit tanda tangan.
  - `pdf.rs` & `crypto.rs`: Pembentukan PDF multi-halaman *searchable*, dukungan ukuran kertas (`A4`, `Letter`, `F4`, `Legal`, `Fit`), kompresi resolusi & kualitas JPEG (`Original`, `High`, `Medium`, `Low`), margin, watermark, serta enkripsi kata sandi RC4/MD5.

### 2.3 Instrumen Evaluasi & Pengujian
1. **Akurasi Pemetaan REA MCP:** Mengukur *Precision*, *Recall*, dan persentase kesesuaian temuan REA MCP dibanding verifikasi manual isi APK.
2. **Feature Parity:** Membandingkan daftar fitur inti hasil temuan REA MCP terhadap implementasi di `arch_scan`.
3. **Uji Fungsional & Performa:** Menjalankan `cargo test`, `flutter test`, `flutter analyze`, serta mengukur rasio kompresi ukuran file PDF dan waktu eksekusi pada skenario uji.

---

## 3. Hasil dan Pembahasan *(Kerangka Pengisian Data)*

### 3.1 Hasil Inspeksi Target dengan REA MCP
- Berkas target `camscanner_real.apk` teridentifikasi berukuran `41.388.149` byte (`SHA-256: 78f0de11b3ceb7ea3114d5070db7e9c960b7937bf32f5ee6c929d1d102962be4`) dengan total `5.524` entri file di dalam paket (`BNDLTOOL.SF` split base APK).
- Rincian pemetaan resource dan tabel *Gap Analysis* terdokumentasi di [`../refrensi/analisis_rea_camscanner.md`](../refrensi/analisis_rea_camscanner.md).

### 3.2 Hasil Uji Akurasi Pemetaan REA MCP
| Kategori Artefak / Fitur | Ditemukan REA MCP | Terverifikasi Manual (TP) | Keliru (FP) | Terlewat (FN) | Akurasi / Catatan |
| :--- | :---: | :---: | :---: | :---: | :--- |
| Metadata & Signature APK | `[Isi]` | `[Isi]` | `[Isi]` | `[Isi]` | `[Isi %]` |
| Daftar Fitur via `res/layout/` | `[Isi]` | `[Isi]` | `[Isi]` | `[Isi]` | `[Isi %]` |
| Daftar Aset/Animasi via `res/raw/` | `[Isi]` | `[Isi]` | `[Isi]` | `[Isi]` | `[Isi %]` |
| Dekompilasi Java (JADX) | `N/A` | `[Isi]` | `-` | `-` | Terkendala `REA_JADX_MCP_JAR` belum terpasang |

### 3.3 Hasil Pengujian Fungsional & Kompresi PDF
| Pengujian | Hasil Teramati |
| :--- | :--- |
| `cargo test` (Engine Rust) | `9/9` unit & integration test lulus |
| `flutter analyze` | `0` error (`No issues found!`) |
| `flutter test test/home_viewmodel_test.dart` | `1/1` test lulus |
| Uji Kompresi PDF (`Original` vs `High` vs `Medium` vs `Low`) | `[Catat ukuran KB/MB tiap preset pada dokumen uji]` |
| Uji Waktu Proses Filter & Ekspor (`ms`) | `[Catat waktu eksekusi pada perangkat uji]` |

---

## 4. Kesimpulan
*(Ringkas hasil temuan setelah tabel Bagian 3.2 dan 3.3 terisi lengkap dengan data pengujian aktual).*
