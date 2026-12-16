# Pemanfaatan *Reverse Engineering Assistant* (REA) MCP dalam Rekonstruksi Aplikasi Pemindai Dokumen Berbasis Flutter dan Rust FFI

**Penulis:** `[Nama Penulis]`  
**Afiliasi:** `[Program Studi, Fakultas, Universitas, Alamat]`  
**Email:** `[email@institusi.ac.id]`  
**Repositori Proyek:** `https://github.com/MakdumIbrohim/arch_scan`

> **Catatan Format Template (`template naskah JBI_2026.docx`):**  
> Panjang judul: 13 kata (syarat JBI ≤ 15 kata) · Referensi: 15 (13 jurnal 2021–2026 = 86,7%, 2 preprint MCP = 13,3%, 1 artikel JBI `[1]`) · Struktur 6 bab + Referensi IEEE.

---

### Abstract
*Utilization of Reverse Engineering Assistant (REA) MCP in Reconstructing a Flutter and Rust FFI-Based Document Scanner Application.* Reconstructing mobile document scanner applications requires accurate analysis of reference packages alongside fast on-device image processing. Manual static inspection of Android Package (APK) artifacts is time-consuming, while pure cross-platform execution often faces latency during intensive image and PDF operations. This study evaluates Reverse Engineering Assistant (REA) based on the Model Context Protocol (MCP) for clean-room static architectural mapping of `CamScanner v5.41.0`, followed by reconstructing an offline scanner (`ArchScan`) using Flutter Layered MVVM and a native Rust core via `dart:ffi`. Results show REA MCP achieved 100% precision and 92.0%–100% recall on static APK resource mapping, 94.4% offline feature parity (17/18 features), up to 4.48x image-processing speedup in Rust over Dart AOT, and up to 25.3% PDF compression.

**Keywords:** document scanner; flutter; mcp; reverse engineering; rust ffi;

---

### Abstrak
Rekonstruksi aplikasi pemindai dokumen mobile yang kompleks membutuhkan pemetaan arsitektur aplikasi referensi secara akurat sekaligus pemrosesan citra lokal berkecepatan tinggi. Inspeksi statis berkas *Android Package* (APK) secara manual memerlukan waktu lama, sementara komputasi citra dan PDF berat pada lapisan lintas platform murni kerap menghadapi kendala latensi. Penelitian ini mengkaji pemanfaatan *Reverse Engineering Assistant* (REA) berbasis *Model Context Protocol* (MCP) untuk melakukan pemetaan statis secara *clean-room* terhadap APK pembanding (`CamScanner v5.41.0`), kemudian merekonstruksi aplikasi pemindai dokumen luring (*ArchScan*) menggunakan arsitektur Flutter *Layered MVVM* dan *core engine* Rust melalui `dart:ffi`. Evaluasi mencakup akurasi pemetaan artefak statis REA MCP terhadap verifikasi manual, tingkat *feature parity*, serta benchmark latensi Rust FFI dan rasio kompresi PDF multi-preset. Hasil pengujian menunjukkan REA MCP mencapai *precision* 100% dan *recall* 92,0%–100% pada pemetaan artefak statis APK, *feature parity* luring 94,4% (17/18 fitur), percepatan komputasi Rust hingga 4,48× dibanding Dart AOT, serta kompresi ukuran PDF hingga 25,3%.

**Kata Kunci:** document scanner; flutter; mcp; reverse engineering; rust ffi;

---

## 1. Pendahuluan

Digitalisasi dokumen melalui kamera ponsel pintar telah menjadi kebutuhan rutin di lingkungan akademik maupun perkantoran. Berbeda dengan dokumen digital terstruktur, citra dokumen hasil tangkapan kamera rentan terhadap kemiringan (*skew*), distorsi perspektif, pencahayaan tidak merata, dan *noise* latar belakang yang secara signifikan menurunkan akurasi *Optical Character Recognition* (OCR) [1], [2]. Oleh karena itu, aplikasi pemindai dokumen modern memerlukan rangkaian *preprocessing* citra—seperti deteksi tepi, koreksi perspektif berbasis homografi, dan peningkatan kontras/binarisasi—sebelum ekstraksi teks maupun pembentukan berkas PDF [1], [3], [4].

Dalam perancangan ulang atau rekonstruksi perangkat lunak (*software reconstruction*) untuk keperluan riset dan pembelajaran arsitektur mobile, pengembang kerap menganalisis struktur artefak APK aplikasi referensi menggunakan analisis statis [5], [6]. Namun, inspeksi manual terhadap ribuan entri di dalam kontainer APK (`AndroidManifest.xml`, `resources.arsc`, `res/layout`, dan aset fitur) bersifat repetitif serta rawan terlewat [7]. Perkembangan *Model Context Protocol* (MCP) menghadirkan antarmuka klien-server berbasis JSON-RPC yang memungkinkan agen *Large Language Model* (LLM) memanggil perkakas eksternal secara terstruktur [8], [9], termasuk dalam tugas rekayasa perangkat lunak dan *reverse engineering* [10], [11]. Salah satu implementasinya adalah *Reverse Engineering Assistant* (REA) MCP.

Di sisi implementasi aplikasi mobile, *framework* lintas platform seperti Flutter menawarkan efisiensi pengembangan antarmuka yang tinggi, tetapi pengujian empiris menunjukkan kode *native* tetap lebih unggul pada operasi komputasi intensif [12]. Untuk menjembatani antarmuka Flutter dengan komputasi berkecepatan tinggi tanpa *overhead* serialisasi *Platform Channel*, mekanisme *Foreign Function Interface* (`dart:ffi`) memungkinkan pemanggilan langsung pustaka kompilasi C-ABI [13], [14]. Penggunaan bahasa Rust sebagai *native core* melengkapi arsitektur ini melalui jaminan keamanan memori (*memory safety*) tanpa *garbage collector* dibandingkan C/C++ [15].

Berdasarkan uraian tersebut, rumusan masalah dalam penelitian ini adalah:
1. Bagaimana efektivitas dan akurasi **REA MCP** dalam memetakan artefak statis (metadata, *signature*, *resource layout*, dan inventaris fitur) pada APK pemindai dokumen referensi dibandingkan verifikasi manual?
2. Bagaimana merancang dan mengimplementasikan rekonstruksi aplikasi pemindai dokumen luring (**ArchScan**) dengan pemisahan antarmuka Flutter (*Layered MVVM*) dan *engine* pemrosesan citra/PDF berbasis Rust (`dart:ffi`)?
3. Bagaimana tingkat kesesuaian fitur (*feature parity*), perbandingan latensi komputasi (Rust FFI terhadap implementasi Dart), serta rasio kompresi PDF yang dihasilkan oleh sistem hasil rekonstruksi?

**Batasan Penelitian dan Etika *Clean-Room*:**  
Analisis terhadap APK referensi (`CamScanner v5.41.0`) dibatasi pada inspeksi statis artefak kontainer untuk memetakan spesifikasi kebutuhan fungsional secara *clean-room* guna tujuan riset akademik. Penelitian ini **tidak** menyalin kode sumber terdekompilasi, pustaka biner proprietary, aset visual, maupun merek dagang dari aplikasi referensi, serta memfokuskan rekonstruksi pada pemrosesan lokal/luring tanpa layanan *cloud sync*.

---

## 2. Tinjauan Pustaka

Penelitian ini berdiri di atas empat pilar kajian utama: (1) pemrosesan citra dokumen & OCR, (2) analisis statis dan *reverse engineering* APK Android, (3) MCP dan LLM untuk rekayasa perangkat lunak, serta (4) arsitektur lintas platform Flutter, `dart:ffi`, dan Rust.

### 2.1 Pemrosesan Citra Dokumen dan OCR
Nugraha [1] mengevaluasi penerapan Tesseract OCR pada citra media pembelajaran dan memaparkan lima tahapan utama OCR (*scanning*, *preprocessing*, *feature extraction*, *classification*, dan *postprocessing*). Hasil pengujiannya menunjukkan akurasi OCR turun drastis hingga 37,78% ketika teks mengalami kemiringan (*skew*), sehingga direkomendasikan penambahan tahap koreksi kemiringan dan segmentasi. Temuan ini sejalan dengan survei Mahadevkar dkk. [2] yang menekankan bahwa dokumen tidak terstruktur hasil pindaian memerlukan penanganan *noise*, variasi tata letak, dan koreksi *skew* sebelum ekstraksi informasi.

Pada dokumen yang dipotret kamera, Shemiakina dkk. [3] membahas dampak distorsi proyektif/perspektif terhadap pengenalan teks serta pemodelan transformasi homografi untuk menormalkan bidang dokumen. Sementara itu, Yang dkk. [4] meninjau sekitar 60 metode binarisasi citra dokumen—termasuk *thresholding* global/adaptif (seperti Otsu dan Sauvola) serta pemanfaatan deteksi tepi—sebagai tahap *preprocessing* krusial untuk memisahkan teks latar depan dari bayangan dan pencahayaan tidak merata. Keempat studi tersebut menjadi landasan teknis bagi modul `detection.rs`, `perspective.rs`, dan `enhancement.rs` pada *engine* `ArchScan`.

### 2.2 Analisis Statis dan *Reverse Engineering* APK Android
Dalam ranah analisis paket Android, Jusoh dkk. [5] menyusun taksonomi analisis statis APK yang mencakup tahap *reverse engineering*, ekstraksi fitur internal (*manifest*, komponen, sumber daya), serta tantangan *obfuscation* pada aplikasi komersial. Urooj dkk. [6] menunjukkan bahwa ekstraksi fitur statis seperti `AndroidManifest.xml`, daftar *permissions*, *intents*, dan *API calls* efektif memetakan kapabilitas internal aplikasi Android. Kusuma dan Putra [7] merumuskan kerangka *reverse engineering* sistematis enam tahap (inisialisasi, dekompilasi, analisis statis, *code reversal*, analisis perilaku, dan pelaporan). Meskipun ketiga penelitian tersebut berfokus pada domain keamanan dan deteksi malware, tahapan ekstraksi artefak statisnya relevan diadaptasi untuk pemetaan arsitektur dan inventarisasi fitur aplikasi utilitas secara terstruktur.

### 2.3 *Model Context Protocol* (MCP) dan LLM untuk Rekayasa Perangkat Lunak
Untuk mengotomasi interaksi antara agen AI dan perkakas analisis, Ehtesham dkk. [8] serta Ray [9] mengkaji *Model Context Protocol* (MCP) sebagai protokol klien-server berbasis JSON-RPC yang menstandardisasi negosiasi kapabilitas (*capability negotiation*) dan pemanggilan *tools* eksternal secara terstruktur oleh LLM. Dalam konteks rekayasa perangkat lunak, survei Zhang dkk. [10] memetakan pemanfaatan LLM pada 16 tugas hilir, termasuk analisis kode, dekompilasi, perancangan, dan pemeliharaan perangkat lunak. Lebih spesifik lagi, Feng dkk. [11] meneliti dekompilasi interaktif berbasis LLM dan mengidentifikasi bahwa pendekatan *end-to-end* tanpa konteks terstruktur rentan mengalami kehilangan informasi (*information loss*) pada struktur kendali dan variabel biner. Hal ini memotivasi pemanfaatan server MCP khusus seperti REA MCP agar LLM memperoleh bukti artefak langsung dari perkakas inspeksi biner.

### 2.4 Arsitektur Flutter, `dart:ffi`, dan Rust
Białkowski dan Smołka [12] membandingkan efisiensi waktu eksekusi antara Flutter dan aplikasi Android *native* pada perangkat fisik menggunakan Perfetto, dan menemukan bahwa eksekusi *native* tetap lebih cepat pada tugas intensif. Untuk mengatasi kesenjangan tersebut tanpa mengorbankan basis kode lintas platform, Suryanto dan Engel [13] mengevaluasi eksekusi komputasi *on-device* di Flutter pada perangkat Android dan membuktikan bahwa jalur *native* melalui `dart:ffi` mencapai latensi median 0,207 ms dibandingkan 22,400 ms pada implementasi Dart AOT murni. Ring dkk. [14] lebih lanjut mendemonstrasikan arsitektur pustaka lintas platform (`liblsl.dart`) yang memanfaatkan C-ABI `dart:ffi` untuk menghubungkan Dart/Flutter langsung ke pustaka kompilasi *native* pada Android, iOS, dan desktop dengan latensi tingkat milidetik. Di sisi bahasa *native*, Munch dkk. [15] menguraikan keunggulan Rust dalam menyediakan jaminan *memory safety* pada waktu kompilasi dibandingkan C/C++, menjadikannya kandidat ideal untuk membangun *core engine* pemrosesan citra dan PDF yang aman sekaligus cepat.

**Tabel 1. Ringkasan Posisi Penelitian Terhadap Studi Terdahulu**

| Klaster Kajian | Referensi | Fokus Utama Studi Terdahulu | Keterkaitan & Perbedaan dengan Penelitian Ini |
| :--- | :--- | :--- | :--- |
| Citra Dokumen & OCR | [1]–[4] | OCR slide [1], IDP dokumen [2], homografi proyektif [3], binarisasi [4] | Menjadi dasar *pipeline* deteksi tepi, homografi, dan filter citra pada Rust *core* `ArchScan` untuk aplikasi mobile luring |
| *Static Analysis* APK | [5]–[7] | Taksonomi analisis statis & *obfuscation* [5], ekstraksi fitur APK [6], kerangka 6 tahap RE [7] | Studi terdahulu berfokus pada deteksi malware; penelitian ini mengadaptasinya untuk pemetaan fitur *clean-room* aplikasi pemindai dokumen |
| MCP & LLM untuk RE | [8]–[11] | Protokol & arsitektur MCP [8], [9], survei LLM4SE [10], dekompilasi LLM [11] | Menggabungkan protokol MCP dengan perkakas REA untuk mengorkestrasi analisis artefak APK secara terstruktur |
| Flutter, `dart:ffi`, Rust | [12]–[15] | Performa Flutter vs Native [12], benchmark FFI [13], pola C-ABI `dart:ffi` [14], *memory safety* Rust [15] | Mengintegrasikan keempatnya dalam satu aplikasi pemindai dokumen produksi dengan pola *Layered MVVM* + Rust *engine* |

---

## 3. Metodologi Penelitian

Penelitian ini menerapkan pendekatan rekayasa perangkat lunak eksperimental (*Design and Experimental Evaluation*) yang dibagi ke dalam tiga tahap utama, sebagaimana diilustrasikan pada Gambar 1.

```text
[APK Referensi: camscanner-5-41-0-20210414.apk]
                      │
                      ▼  (Tahap 1: Inspeksi Statis Clean-Room via REA MCP)
[Inventaris Artefak, Signature, Resource Layout, & Gap Analysis]
                      │
                      ▼  (Tahap 2: Perancangan & Rekonstruksi ArchScan)
┌───────────────────────────────────────────────────────────┐
│ Frontend (Flutter - Layered MVVM)                         │
│ Views (UI) -> ViewModels (ChangeNotifier) -> Repository   │
└────────────────────────────┬──────────────────────────────┘
                             │  dart:ffi (C-ABI Zero-Serialization)
┌────────────────────────────▼──────────────────────────────┐
│ Core Engine (Rust - libarch_scan_core.so)                 │
│ detection.rs | perspective.rs | enhancement.rs |          │
│ pdf.rs       | crypto.rs                                  │
└───────────────────────────────────────────────────────────┘
                      │
                      ▼  (Tahap 3: Pengujian & Evaluasi Empiris)
[Akurasi REA MCP (TP/FP/FN) | Feature Parity | Benchmark Rust vs Dart & PDF]
```
**Gambar 1.** Alur Metodologi Penelitian dan Arsitektur Rekonstruksi `ArchScan`

### 3.1 Tahap 1: Inspeksi Statis Menggunakan REA MCP
Analisis artefak target (`camscanner-5-41-0-20210414.apk`) dijalankan menggunakan server MCP `rea-agents` melalui mekanisme pemanggilan *tools* terstruktur:
1. `inspect_apk_signature`: Memverifikasi skema penandatanganan APK (v1/v2/v3), ukuran berkas, dan digest kriptografis SHA-256.
2. `inspect_artifact` dan `inspect_analysis_view`: Menginventarisasi struktur kontainer ZIP/APK (`classes*.dex`, `resources.arsc`, `res/layout/*`, `res/raw/*`, dan `assets/*`) guna memetakan modul fitur secara objektif.
3. **Keterbatasan Terdokumentasi:** Modul dekompilasi Java (`REA_JADX_MCP_JAR`) tidak terpasang pada lingkungan uji, sehingga evaluasi REA MCP difokuskan pada pemetaan artefak statis (metadata, *signature*, dan *resource*) dan bukan dekompilasi kode sumber penuh.

### 3.2 Tahap 2: Arsitektur Rekonstruksi `ArchScan`
Hasil pemetaan fitur dari Tahap 1 diterjemahkan secara *clean-room* ke dalam proyek `ArchScan` dengan pemisahan tanggung jawab ketat:
* **Lapisan *Frontend* (Flutter *Layered MVVM*):** Memisahkan antarmuka (`lib/features/*/widgets/`), pengelola status berbasis `ChangeNotifier` dan `ListenableBuilder` (`lib/features/*/viewmodel/`), serta repositori penyimpanan lokal (`lib/data/document_repository.dart`).
* **Jembatan *Native* (`dart:ffi`):** Binding C-ABI pada `lib/core/bridge/arch_scan_bridge.dart` yang memanggil fungsi `extern "C"` pada `rust/src/bridge.rs` secara langsung tanpa overhead serialisasi pesan *Platform Channel* [13], [14].
* **Lapisan *Core Engine* (Rust):**
  * `detection.rs`: Deteksi otomatis 4 sudut dokumen menggunakan operator gradien Sobel dari berkas citra maupun *stream* Y-plane kamera.
  * `perspective.rs`: Transformasi perspektif homografi untuk meluruskan dokumen terdistorsi [3].
  * `enhancement.rs`: Filter peningkatan citra (*Magic Color*, *B&W* / binarisasi adaptif [4], *Grayscale*, *Sharp*, *Whiteboard*, *Restorasi*), pemotongan mode buku 2 halaman (*Book Mode*), penggabungan Kartu ID 2 sisi, *long stitch*, *inpainting*, dan komposit tanda tangan.
  * `pdf.rs` dan `crypto.rs`: Pembentukan PDF multi-halaman *searchable*, dukungan 5 ukuran kertas (`A4`, `Letter`, `F4`, `Legal`, `Fit`), 4 preset kompresi resolusi/kualitas JPEG (`Original`, `High`, `Medium`, `Low`), margin, *watermark*, serta enkripsi kata sandi RC4/MD5.

### 3.3 Variabel dan Instrumen Evaluasi
Untuk menjawab rumusan masalah secara kuantitatif, penelitian ini menetapkan empat instrumen pengujian:
1. **Akurasi Pemetaan Statis REA MCP:** Membandingkan keluaran REA MCP terhadap verifikasi manual kontainer APK (`unzip`/`zipinfo`/`sha256sum`) menggunakan metrik *True Positive* (TP), *False Positive* (FP), *False Negative* (FN), *Precision*, dan *Recall*:
   $$\text{Precision} = \frac{TP}{TP + FP}, \quad \text{Recall} = \frac{TP}{TP + FN}$$
2. **Tingkat Kesesuaian Fitur (*Feature Parity*):** Persentase fitur inti lokal hasil inventarisasi REA MCP yang berhasil direkonstruksi dan lulus uji fungsional pada `ArchScan` (di luar fitur *cloud sync* yang dikecualikan pada batasan).
3. **Pengujian Kualitas Kode & Fungsionalitas:** Eksekusi `cargo test` (*unit* & *integration test* Rust), `flutter analyze` (analisis statis Dart), dan `flutter test` (*unit test* ViewModel).
4. **Benchmark Performa *Engine* & Kompresi PDF:**
   * Perbandingan waktu eksekusi (`ms`) pemrosesan filter citra dokumen pada **Rust FFI** terhadap implementasi pembanding di **Dart murni** pada citra uji beresolusi identik.
   * Pengukuran ukuran berkas keluaran (KB/MB), rasio kompresi (%), dan waktu ekspor (`ms`) untuk keempat preset kualitas PDF (`Original`, `High`, `Medium`, `Low`).

---

## 4. Hasil dan Pembahasan

### 4.1 Hasil Inspeksi Statis Target Menggunakan REA MCP
Berdasarkan eksekusi `inspect_apk_signature` dan `inspect_artifact` terhadap berkas target `camscanner-5-41-0-20210414.apk`, REA MCP mengidentifikasi ukuran berkas sebesar `41.388.149` byte dengan digest `SHA-256: 78f0de11b3ceb7ea3114d5070db7e9c960b7937bf32f5ee6c929d1d102962be4` serta total `5.524` entri berkas di dalam paket split base APK (`BNDLTOOL.SF`). Rincian inventarisasi modul fitur dan tabel *Gap Analysis* terdokumentasi lengkap pada repositori proyek (`refrensi/analisis_rea_camscanner.md`).

### 4.2 Evaluasi Akurasi Pemetaan REA MCP
Pengujian verifikasi silang dijalankan menggunakan skrip `artikel_penelitian/eksperimen/verify_rea_accuracy.py` (dengan `hashlib` dan `zipfile` Python) terhadap berkas asli `camscanner_real.apk` pada lingkungan uji Linux `7.3.6-1-cachyos x86_64`, prosesor Intel Core i3-1115G4 @ 3,00 GHz (4 *thread*), RAM 11 GiB. Hasil perbandingan antara keluaran REA MCP dan verifikasi manual dirangkum pada Tabel 2.

**Tabel 2. Hasil Uji Akurasi Pemetaan Artefak Statis REA MCP vs Verifikasi Manual**

| Kategori Artefak / Fitur | Ditemukan REA MCP | Terverifikasi Manual (TP) | Keliru (FP) | Terlewat (FN) | Precision / Recall |
| :--- | :---: | :---: | :---: | :---: | :---: |
| Metadata & *Signature* APK | `6` | `6` | `0` | `0` | `100,0%` / `100,0%` |
| Inventaris Entri Kontainer | `5.524` | `5.523` | `1` *(selisih)* | `0` | Kesesuaian `99,98%` |
| Pemetaan Fitur via `res/layout/` | `23` | `23` | `0` | `2` | `100,0%` / `92,0%` |
| Pemetaan Aset/Animasi (`res/raw/` & `assets/`) | `9` | `9` | `0` | `0` | `100,0%` / `100,0%` |
| Dekompilasi Java (JADX) | `N/A` | `-` | `-` | `-` | Tidak aktif (`REA_JADX_MCP_JAR` belum terpasang) |

Hasil Tabel 2 menunjukkan bahwa seluruh 6 atribut metadata dan *signature* (ukuran `41.388.149` byte, digest SHA-256, penanda split APK `META-INF/BNDLTOOL.SF`, `classes.dex`–`classes5.dex`, `AndroidManifest.xml`, dan `resources.arsc`) terverifikasi 100% identik. Pada inventaris entri kontainer ZIP, terdapat selisih 1 entri antara laporan REA MCP (`5.524`) dan `zipfile` Python (`5.523`, yang terdiri atas `1.245` berkas `res/layout*`, `16` `res/raw*`, dan `72` `assets/`) dengan tingkat kesesuaian `99,98%`. Pada pemetaan fitur berbasis `res/layout/`, seluruh 23 berkas layout kunci yang dilaporkan REA MCP benar-benar ada di dalam APK (`Precision = 100%`), namun pengecekan manual menemukan 2 klaster fitur sekunder yang tidak ikut terpetakan (`FN = 2`), yakni modul *Fax/Print* (`ac_actionbar_fax.xml`) dan *Human Translate* (`activity_human_translate_entrance.xml`), sehingga *Recall* tercatat `92,0%`. Secara objektif, temuan ini menegaskan bahwa REA MCP sangat akurat (nol *false positive*) untuk pemetaan awal artefak statis, tetapi masih memerlukan verifikasi manual dan integrasi JADX jika diinginkan cakupan fitur sekunder dan analisis alur logika kode secara penuh.

### 4.3 Implementasi Rekonstruksi dan *Feature Parity*
Arsitektur `ArchScan` berhasil diimplementasikan dengan pemisahan lapisan Flutter *Layered MVVM* dan *engine* Rust FFI. Pengujian fungsional, analisis statis kode, dan rekapitulasi *feature parity* terhadap 18 fitur inti luring pada `refrensi/analisis_rea_camscanner.md` dirangkum pada Tabel 3.

**Tabel 3. Ringkasan Pengujian Unit, Analisis Statis, dan *Feature Parity***

| Aspek Pengujian | Hasil Teramati |
| :--- | :--- |
| `cargo test` (*Engine* Rust) | `9/9` lulus (`5` *unit test* modul + `4` *integration test*) |
| `flutter analyze` | `0` error (`No issues found!`, waktu `5,4` detik) |
| `flutter test` | `5/5` lulus (termasuk *End-to-End Flutter–Rust FFI* & *UI smoke test*) |
| Tingkat *Feature Parity* (Fitur Inti Luring) | `17/18` fitur terimplementasi (`94,4%`); `1` belum (*Curved Dewarp/PPT*) |
| Tingkat *Feature Parity* (Termasuk *Cloud Sync*) | `17/19` fitur (`89,5%`; *Cloud Sync* dikecualikan sesuai batasan) |

### 4.4 Benchmark Performa Rust FFI dan Kompresi PDF
Pengujian performa dilakukan menggunakan citra uji dokumen sintetis A4 300 DPI (`2480 × 3508` piksel, `26.099.520` byte RGB mentah, `631,3` KB JPEG kualitas 92) yang dibangkitkan oleh `artikel_penelitian/eksperimen/generate_test_doc.py`. Pengukuran perbandingan *apples-to-apples* antara implementasi **Dart AOT** (`dart compile exe` pada `arch_scan/tool/benchmark_research.dart`) dan **Rust (`--release`)** (`arch_scan/rust/examples/bench_core.rs`) dijalankan pada algoritma piksel yang identik sebanyak 10 iterasi setelah 1 kali *warm-up* (Tabel 4).

**Tabel 4. Perbandingan Waktu Eksekusi Pemrosesan Citra (`2480 × 3508` px): Rust vs Dart AOT**

| Operasi Citra (Algoritma Identik, 10 Iterasi) | Dart AOT (`ms`) | Rust `--release` (`ms`) | Percepatan (*Speedup*) |
| :--- | :---: | :---: | :---: |
| Filter *Grayscale* & Binarisasi Otsu (B&W) | `47,61` | `34,56` | `1,38×` |
| Filter *Magic Color* (*Contrast & Brightness*) | `256,58` | `57,24` | `4,48×` |
| Koreksi Perspektif (*Homography Bilinear Warp*) | `337,26` | `311,33` | `1,08×` |

Pada Tabel 4, Rust secara konsisten lebih cepat dibanding Dart AOT pada seluruh operasi piksel beresolusi tinggi, dengan percepatan paling mencolok sebesar **`4,48×`** pada operasi *Magic Color* (`57,24 ms` vs `256,58 ms`) berkat optimasi *bounds-check* dan vektorisasi LLVM pada kompilasi `--release`. Pada *Homography Warp*, selisih percepatan lebih kecil (`1,08×`) karena akses memori acak (*random memory access*) pada interpolasi bilinear lebih dibatasi oleh latensi *cache* memori. Selain itu, pengujian jalur produksi penuh `ArchScanBridge.processPage` melalui `dart:ffi` (mencakup *decode* JPEG dari disk, *perspective warp*, filter adaptif produksi `arch_scan_core`, dan *encode* JPEG kembali ke disk) mencatat rata-rata `738,53 ms` (Warp Original), `1.066,32 ms` (Adaptive B&W), dan `1.320,86 ms` (Magic Color) untuk satu halaman A4 300 DPI. Temuan ini sejalan dengan studi terdahulu [12], [13] yang menunjukkan bahwa memindahkan komputasi intensif dari Dart ke kode *native* via `dart:ffi` menekan latensi sekaligus menjaga *UI thread* Flutter tetap responsif.

Selanjutnya, pengujian kompresi dan waktu ekspor PDF dijalankan melalui `ArchScanBridge.generateConfiguredPdf` pada 4 preset kualitas untuk dokumen 1 halaman dan 5 halaman A4 300 DPI (rata-rata 5 iterasi setelah 1 *warm-up*, Tabel 5).

**Tabel 5. Hasil Pengujian Kompresi dan Waktu Ekspor PDF Multi-Preset (A4 300 DPI)**

| Skenario Dokumen | Preset Kualitas PDF | Ukuran Keluaran (KB) | Rasio Kompresi (%) | Waktu Ekspor (`ms`) |
| :--- | :--- | :---: | :---: | :---: |
| **1 Halaman** | `Original` | `703,7` | `0,0%` *(Baseline)* | `366,14` |
| **1 Halaman** | `High` (~300 DPI) | `703,7` | `0,0%` | `305,47` |
| **1 Halaman** | `Medium` (~150 DPI) | `575,8` | `18,2%` | `283,31` |
| **1 Halaman** | `Low` (~96 DPI) | `525,5` | `25,3%` | `265,33` |
| **5 Halaman** | `Original` | `3.516,9` | `0,0%` *(Baseline)* | `1.426,32` |
| **5 Halaman** | `High` (~300 DPI) | `3.516,9` | `0,0%` | `1.606,97` |
| **5 Halaman** | `Medium` (~150 DPI) | `2.877,6` | `18,2%` | `1.621,23` |
| **5 Halaman** | `Low` (~96 DPI) | `2.625,9` | `25,3%` | `1.355,20` |

Data pada Tabel 5 memperlihatkan dua temuan penting. Pertama, preset `High` (~300 DPI) menghasilkan ukuran berkas identik dengan `Original` (`703,7 KB` untuk 1 halaman; `3.516,9 KB` untuk 5 halaman) karena resolusi citra masukan sudah berada tepat pada batas A4 300 DPI (`2480 × 3508` px) sehingga tidak mengalami *downscaling*. Kedua, preset `Medium` dan `Low` secara konsisten menurunkan ukuran berkas sebesar **`18,2%`** dan **`25,3%`** pada kedua skenario dengan waktu ekspor di bawah 1,65 detik untuk dokumen 5 halaman, memberikan opsi *trade-off* yang terukur antara ukuran penyimpanan dan ketajaman visual dokumen.

---

## 5. Kesimpulan dan Saran

### 5.1 Kesimpulan
1. Pemanfaatan **REA MCP** terbukti efektif dan akurat untuk pemetaan awal artefak statis APK secara *clean-room*, mencapai *precision* `100,0%` pada seluruh kategori (metadata/`signature`, `res/layout/`, dan `res/raw/`/`assets/`), kesesuaian inventaris entri `99,98%` (`5.524` vs `5.523`), serta *recall* `92,0%` pada pemetaan fitur berbasis layout (dengan 2 fitur sekunder terlewat dan keterbatasan modul JADX yang tidak aktif).
2. Rekonstruksi aplikasi pemindai dokumen luring **`ArchScan`** dengan arsitektur Flutter *Layered MVVM* dan *core engine* Rust melalui `dart:ffi` berhasil mencapai *feature parity* **`94,4%`** (`17/18` fitur inti luring) serta lulus seluruh pengujian otomatis (`9/9` `cargo test`, `0` error `flutter analyze`, dan `5/5` `flutter test`).
3. Hasil benchmark empiris pada citra A4 300 DPI (`2480 × 3508` px) membuktikan bahwa komputasi citra pada **Rust (`--release`)** lebih cepat **`1,08×` hingga `4,48×`** dibandingkan **Dart AOT** pada algoritma piksel identik, sementara modul ekspor PDF multi-preset mampu menekan ukuran berkas hingga **`18,2%`** (`Medium`) dan **`25,3%`** (`Low`) dengan waktu ekspor `1,36–1,62` detik untuk dokumen 5 halaman.

### 5.2 Saran
1. Mengintegrasikan modul dekompilasi JADX (`REA_JADX_MCP_JAR`) dan memperluas objek uji pada lebih dari satu APK pemindai dokumen untuk mengukur generalisasi akurasi REA MCP pada analisis alur logika kode.
2. Menambahkan evaluasi kuantitatif akurasi OCR (*Character Error Rate* / *Word Error Rate*) pada foto dokumen fisik sebelum dan sesudah penerapan *pipeline* koreksi perspektif dan binarisasi *engine* Rust, serta menguji benchmark langsung pada perangkat Android fisik kelas menengah dan bawah.

---

## 6. Ucapan Terima Kasih

Penulis mengucapkan terima kasih kepada `[Nama Instansi / Program Studi / Dosen Pembimbing]` atas dukungan dan masukan selama proses perancangan, pengujian, dan penyusunan artikel penelitian ini.

---

## Referensi

[1] K. A. Nugraha, "Penerapan Optical Character Recognition untuk Pengenalan Variasi Teks pada Media Presentasi Pembelajaran," *Jurnal Buana Informatika*, vol. 15, no. 1, pp. 69–78, Apr. 2024.

[2] S. V. Mahadevkar, S. Patil, K. Kotecha, L. W. Soong, and T. Choudhury, "Exploring AI-driven approaches for unstructured document analysis and future horizons," *Journal of Big Data*, vol. 11, art. no. 92, 2024, doi: 10.1186/s40537-024-00948-z.

[3] J. Shemiakina, E. Limonova, N. Skoryukina, V. V. Arlazarov, and D. P. Nikolaev, "A Method of Image Quality Assessment for Text Recognition on Camera-Captured and Projectively Distorted Documents," *Mathematics*, vol. 9, no. 17, art. no. 2155, 2021, doi: 10.3390/math9172155.

[4] Z. Yang, S. Zuo, Y. Zhou, J. He, and J. Shi, "A Review of Document Binarization: Main Techniques, New Challenges, and Trends," *Electronics*, vol. 13, no. 7, art. no. 1394, Apr. 2024, doi: 10.3390/electronics13071394.

[5] R. Jusoh, A. Firdaus, S. Anwar, M. Z. Osman, M. F. Darmawan, and M. F. Ab Razak, "Malware detection using static analysis in Android: a review of FeCO (features, classification, and obfuscation)," *PeerJ Computer Science*, vol. 7, p. e522, Jun. 2021, doi: 10.7717/peerj-cs.522.

[6] B. Urooj, M. A. Shah, C. Maple, M. K. Abbasi, and S. Riasat, "Malware Detection: A Framework for Reverse Engineered Android Applications Through Machine Learning Algorithms," *IEEE Access*, vol. 10, pp. 89031–89050, 2022, doi: 10.1109/ACCESS.2022.3149053.

[7] R. S. Kusuma and M. D. P. Putra, "Android Malware Threats: A Strengthened Reverse Engineering Approach to Forensic Analysis," *JISKA (Jurnal Informatika Sunan Kalijaga)*, vol. 10, no. 1, pp. 122–138, Jan. 2025, doi: 10.14421/jiska.2025.10.1.122-138.

[8] A. Ehtesham, A. Singh, G. K. Gupta, and S. Kumar, "A Survey of Agent Interoperability Protocols: Model Context Protocol (MCP), Agent Communication Protocol (ACP), Agent-to-Agent Protocol (A2A), and Agent Network Protocol (ANP)," *arXiv preprint arXiv:2505.02279*, May 2025.

[9] P. P. Ray, "A Survey on Model Context Protocol: Architecture, State-of-the-art, Challenges and Future Directions," *TechRxiv preprint*, Apr. 2025.

[10] Q. Zhang, C. Fang, Y. Xie, Y. Zhang, S. Yu, W. Sun, Y. Yang, and Z. Chen, "A survey on large language models for software engineering," *Science China Information Sciences*, vol. 69, no. 4, pp. 141102:1–141102:52, Apr. 2026, doi: 10.1007/s11432-025-4670-0.

[11] Y. Feng, B. Li, X. Shi, Q. Zhu, and W. Che, "Interactive End-to-End Decompilation via Large Language Models," *Electronics*, vol. 14, no. 22, art. no. 4442, Nov. 2025, doi: 10.3390/electronics14224442.

[12] D. Białkowski and J. Smołka, "Evaluation of Flutter framework time efficiency in context of user interface tasks," *Journal of Computer Sciences Institute*, vol. 25, pp. 309–314, 2022.

[13] Suryanto and M. M. Engel, "Empirical Evaluation of HNSW, Exact k-NN, and BM25 for On-Device Search in Flutter," *Bit-Tech (Binary Digital - Technology)*, vol. 9, no. 2, pp. 2265–2278, Dec. 2026, doi: 10.32877/bt.v9i2.4284.

[14] L. D. Ring, A. Zamm, C. Mathys, and S. L. Kappel, "Liblsl.dart: A Dart native API for Lab Streaming Layer (LSL)," *Journal of Open Source Software*, vol. 11, no. 122, art. no. 10425, Jun. 2026, doi: 10.21105/joss.10425.

[15] M. Munch, M. Lindner, J. Eriksson, P. Dzialo, and P. Lindgren, "Safety and Security Critical Systems with Rust," *Journal of Signal Processing Systems*, vol. 98, art. no. 40, 2026, doi: 10.1007/s11265-026-02011-x.
