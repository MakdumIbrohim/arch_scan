# Pemanfaatan *Reverse Engineering Assistant* (REA) MCP dalam Rekonstruksi Aplikasi Pemindai Dokumen Berbasis Flutter dan Rust FFI

**Penulis:** `[Nama Penulis]`**Afiliasi:** `[Program Studi, Fakultas, Universitas, Alamat]`**Email:** `[email@institusi.ac.id]`**Repositori Proyek:** `https://github.com/MakdumIbrohim/arch_scan`

> **Catatan Format Template (`template naskah JBI_2026.docx`):**
> Panjang judul: 13 kata (syarat JBI ≤ 15 kata) · Referensi: 16 (13 jurnal 2021–2026 = 81,25%, 2 preprint MCP + 1 dokumentasi resmi Dart = 18,75%, 1 artikel JBI `[1]`) · Struktur 6 bab + Referensi IEEE.

---

### Abstract

*Utilization of Reverse Engineering Assistant (REA) MCP in Reconstructing a Flutter and Rust FFI-Based Document Scanner Application.* Reconstructing mobile document scanner applications requires accurate analysis of reference packages alongside fast on-device image processing. Manual static inspection of Android Package (APK) artifacts is time-consuming, while pure cross-platform execution often faces latency during intensive image and PDF operations. This study evaluates Reverse Engineering Assistant (REA) based on the Model Context Protocol (MCP) for clean-room static architectural mapping of `CamScanner v5.41.0`, followed by reconstructing an offline scanner (`ArchScan`) using Flutter Layered MVVM and a native Rust core via `dart:ffi`. Results show REA MCP achieved 100% precision and 92.0%–100% recall on static APK resource mapping, 94.4% offline feature parity (17/18 features), up to 5.00x image-processing speedup in Rust over Dart AOT, and up to 48.2% PDF compression on real document photos.

**Keywords:** document scanner; flutter; mcp; reverse engineering; rust ffi;

---

### Abstrak

Rekonstruksi aplikasi pemindai dokumen mobile yang kompleks membutuhkan pemetaan arsitektur aplikasi referensi secara akurat sekaligus pemrosesan citra lokal berkecepatan tinggi. Inspeksi statis berkas *Android Package* (APK) secara manual memerlukan waktu lama, sementara komputasi citra dan PDF berat pada lapisan lintas platform murni kerap menghadapi kendala latensi. Penelitian ini mengkaji pemanfaatan *Reverse Engineering Assistant* (REA) berbasis *Model Context Protocol* (MCP) untuk melakukan pemetaan statis secara *clean-room* terhadap APK pembanding (`CamScanner v5.41.0`), kemudian merekonstruksi aplikasi pemindai dokumen luring (*ArchScan*) menggunakan arsitektur Flutter *Layered MVVM* dan *core engine* Rust melalui `dart:ffi`. Evaluasi mencakup akurasi pemetaan statis REA MCP terhadap verifikasi manual, *feature parity*, serta benchmark latensi Rust FFI dan kompresi PDF multi-preset. Hasil pengujian menunjukkan REA MCP mencapai *precision* 100% dan *recall* 92,0%–100% pada pemetaan artefak statis APK, *feature parity* luring 94,4% (17/18 fitur), percepatan Rust hingga 5,00× dibanding Dart AOT, serta kompresi PDF hingga 48,2% pada foto dokumen nyata.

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

Pada dokumen yang dipotret kamera, Shemiakina dkk. [3] membahas penilaian kualitas citra dokumen yang mengalami distorsi proyektif/perspektif (diuji pada dataset MIDV-2019) untuk menjaga keandalan pengenalan teks melalui analisis transformasi proyektif/homografi. Sementara itu, Yang dkk. [4] meninjau sekitar 60 metode binarisasi citra dokumen—termasuk *thresholding* global/adaptif (seperti Otsu dan Sauvola) hingga *deep learning*—dan menyimpulkan bahwa tidak ada satu metode binarisasi universal untuk seluruh jenis degradasi dokumen, di mana metode klasik unggul dari sisi kecepatan komputasi namun memiliki keterbatasan pada latar kompleks. Keempat studi tersebut menjadi landasan teknis bagi modul `detection.rs`, `perspective.rs`, dan `enhancement.rs` pada *engine* `ArchScan`.

### 2.2 Analisis Statis dan *Reverse Engineering* APK Android

Dalam ranah analisis paket Android, Jusoh dkk. [5] menyusun taksonomi analisis statis APK yang mencakup tahap *reverse engineering*, ekstraksi fitur internal (*manifest*, komponen, sumber daya), serta tantangan *obfuscation* pada aplikasi komersial. Urooj dkk. [6] menunjukkan bahwa ekstraksi fitur statis menggunakan *reverse engineering* dan AndroGuard efektif memetakan kapabilitas internal aplikasi Android (mencapai akurasi klasifikasi 96,24%). Kusuma dan Putra [7] merumuskan kerangka *reverse engineering* sistematis enam tahap (inisialisasi, dekompilasi, analisis statis, *code reversal*, analisis perilaku, dan pelaporan) dengan efektivitas rata-rata 84,3%, di mana tahap *static analysis* mencatat efektivitas terendah (75%) sehingga disarankan integrasi AI untuk mengoptimalkan proses analisis. Meskipun ketiga penelitian tersebut berfokus pada domain keamanan dan deteksi malware, tahapan ekstraksi artefak statisnya relevan diadaptasi untuk pemetaan arsitektur dan inventarisasi fitur aplikasi utilitas secara terstruktur.

### 2.3 *Model Context Protocol* (MCP) dan LLM untuk Rekayasa Perangkat Lunak

Untuk mengotomasi interaksi antara agen AI dan perkakas analisis, Ehtesham dkk. [8] serta Ray [9] mengkaji *Model Context Protocol* (MCP) sebagai protokol klien-server berbasis JSON-RPC yang menstandardisasi negosiasi kapabilitas (*capability negotiation*) dan pemanggilan *tools* eksternal secara terstruktur oleh LLM. Dalam konteks rekayasa perangkat lunak, survei Zhang dkk. [10] memetakan 62 *LLM of Code* dari 926 studi pada 112 tugas terkait kode di lima fase rekayasa perangkat lunak, termasuk analisis kode, dekompilasi, perancangan, dan pemeliharaan. Lebih spesifik lagi, Feng dkk. [11] meneliti dekompilasi interaktif berbasis LLM (*ReF Decompile*) dan membuktikan bahwa mengatasi masalah kehilangan informasi (*information loss*) secara terarah lebih efektif daripada sekadar mengandalkan skala model umum. Hal ini memotivasi pemanfaatan server MCP khusus seperti REA MCP agar LLM memperoleh bukti artefak langsung dari perkakas inspeksi biner.

### 2.4 Arsitektur Flutter, `dart:ffi`, dan Rust

Białkowski dan Smołka [12] membandingkan efisiensi waktu eksekusi antara Flutter dan aplikasi Android *native* pada perangkat fisik menggunakan Perfetto, dan menyimpulkan bahwa aplikasi *native* lebih efisien ketika performa menjadi aspek kritis. Dalam konteks eksekusi *on-device* di Flutter Android, Suryanto dan Engel [13] mengevaluasi jalur *native* melalui `dart:ffi` (HNSW ObjectBox dengan latensi median 0,207 ms) terhadap eksekusi pencarian eksak pada Dart AOT murni (22,400 ms pada 10.000 data), yang menunjukkan pentingnya pemilihan kombinasi algoritma dan jalur eksekusi *native* yang tepat pada perangkat mobile. Ring dkk. [14] lebih lanjut mendemonstrasikan arsitektur pustaka lintas platform (`liblsl.dart`) yang memanfaatkan C-ABI `dart:ffi` untuk menghubungkan Dart/Flutter langsung ke pustaka kompilasi *native* pada Android, iOS, dan desktop dari satu basis kode. Di sisi bahasa *native*, Munch dkk. [15] menguraikan keunggulan Rust dalam menyediakan jaminan *memory safety* pada waktu kompilasi dibandingkan C/C++, menjadikannya kandidat ideal untuk membangun *core engine* pemrosesan citra dan PDF yang aman sekaligus cepat. Secara teknis, spesifikasi resmi `dart:ffi` [16] menjelaskan bagaimana aplikasi Dart Native memuat pustaka dinamis kompilasi C-ABI (`DynamicLibrary`), memetakan tipe dan fungsi *native* (`NativeFunction`), serta mengelola alokasi memori *heap* menggunakan `package:ffi`.

**Tabel 1. Ringkasan Posisi Penelitian terhadap Studi Terdahulu**

| Klaster Kajian                           | Fokus Studi Terdahulu                                                                                                                                                                                          | Kontribusi dan Perbedaan Penelitian Ini                                                                                                                                       |
| :--------------------------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | :---------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Pemrosesan Citra Dokumen & OCR           | Evaluasi OCR pada slide [1], ekstraksi dokumen tidak terstruktur [2], penilaian kualitas citra terdistorsi proyektif [3], dan survei metode binarisasi [4]                                                     | Mengintegrasikan deteksi tepi, koreksi perspektif homografi, dan filter peningkatan citra ke dalam *engine* Rust luring serta menguji dampaknya terhadap akurasi OCR        |
| Analisis Statis APK Android              | Taksonomi analisis statis dan *obfuscation* [5], ekstraksi fitur APK [6], serta kerangka enam tahap *reverse engineering* [7]                                                                              | Studi terdahulu berfokus pada deteksi malware; penelitian ini mengadaptasi analisis statis untuk pemetaan fitur *clean-room* aplikasi pemindai dokumen                      |
| MCP & LLM untuk Rekayasa Perangkat Lunak | Protokol dan arsitektur MCP [8], [9], pemanfaatan LLM pada siklus rekayasa perangkat lunak [10], dan dekompilasi interaktif berbasis LLM [11]                                                                  | Memanfaatkan REA MCP untuk mengorkestrasi pemetaan artefak statis APK secara terstruktur serta mengukur *precision* dan *recall* terhadap verifikasi manual               |
| Flutter, *Dart FFI*, & Rust            | Efisiensi waktu Flutter vs *native* [12], benchmark pencarian *on-device* Flutter (FFI vs Dart AOT) [13], pola C-ABI *Dart FFI* [14], keamanan memori Rust [15], dan spesifikasi resmi `dart:ffi` [16] | Menggabungkan arsitektur *Layered MVVM* Flutter dengan *core engine* Rust melalui *Dart FFI* pada aplikasi pemindai dokumen luring dan membandingkannya dengan Dart AOT |

---

## 3. Metodologi Penelitian

Penelitian ini menerapkan pendekatan rekayasa perangkat lunak eksperimental (*Design and Experimental Evaluation*) yang dibagi ke dalam tiga tahap utama, sebagaimana diilustrasikan pada Gambar 1.

![Alur Metodologi Penelitian dan Arsitektur Rekonstruksi ArchScan](gambar/fig1_arsitektur_metodologi.png)

**Gambar 1.** Alur Metodologi Penelitian dan Arsitektur Rekonstruksi `ArchScan`

### 3.1 Tahap 1: Inspeksi Statis Menggunakan REA MCP

Analisis artefak target (`camscanner-5-41-0-20210414.apk`) dijalankan menggunakan server MCP `rea-agents` melalui mekanisme pemanggilan *tools* terstruktur:

1. `inspect_apk_signature`: Memverifikasi skema penandatanganan APK (v1/v2/v3), ukuran berkas, dan digest kriptografis SHA-256.
2. `inspect_artifact` dan `inspect_analysis_view`: Menginventarisasi struktur kontainer ZIP/APK (`classes*.dex`, `resources.arsc`, `res/layout/*`, `res/raw/*`, dan `assets/*`) guna memetakan modul fitur secara objektif.
3. **Keterbatasan Terdokumentasi:** Modul dekompilasi Java (`REA_JADX_MCP_JAR`) tidak terpasang pada lingkungan uji, sehingga evaluasi REA MCP difokuskan pada pemetaan artefak statis (metadata, *signature*, dan *resource*) dan bukan dekompilasi kode sumber penuh.

### 3.2 Tahap 2: Arsitektur Rekonstruksi `ArchScan`

Hasil pemetaan fitur dari Tahap 1 diterjemahkan secara *clean-room* ke dalam proyek `ArchScan` dengan pemisahan tanggung jawab ketat:

* **Lapisan *Frontend* (Flutter *Layered MVVM*):** Memisahkan antarmuka (`lib/features/*/widgets/`), pengelola status berbasis `ChangeNotifier` dan `ListenableBuilder` (`lib/features/*/viewmodel/`), serta repositori penyimpanan lokal (`lib/data/document_repository.dart`).
* **Jembatan *Native* (`dart:ffi`):** Binding C-ABI pada `lib/core/bridge/arch_scan_bridge.dart` yang memuat pustaka dinamis `libarch_scan_core.so` melalui `DynamicLibrary.open`, memetakan simbol `extern "C"` pada `rust/src/bridge.rs` dengan `NativeFunction`, serta memanfaatkan `package:ffi` (`calloc`, `toNativeUtf8`) untuk pengelolaan memori dan konversi string secara langsung tanpa *overhead* serialisasi pesan *Platform Channel* [13], [14], [16].
* **Lapisan *Core Engine* (Rust):**
  * `detection.rs`: Deteksi otomatis 4 sudut dokumen menggunakan operator gradien Sobel dari berkas citra maupun *stream* Y-plane kamera.
  * `perspective.rs`: Transformasi perspektif homografi untuk meluruskan dokumen terdistorsi [3].
  * `enhancement.rs`: Filter peningkatan citra (*Magic Color*, *B&W* / binarisasi adaptif [4], *Grayscale*, *Sharp*, *Whiteboard*, *Restorasi*), pemotongan mode buku 2 halaman (*Book Mode*), penggabungan Kartu ID 2 sisi, *long stitch*, *inpainting*, dan komposit tanda tangan.
  * `pdf.rs` dan `crypto.rs`: Pembentukan PDF multi-halaman *searchable*, dukungan 5 ukuran kertas (`A4`, `Letter`, `F4`, `Legal`, `Fit`), 4 preset kompresi resolusi/kualitas JPEG (`Original`, `High`, `Medium`, `Low`), margin, *watermark*, serta enkripsi kata sandi RC4/MD5.

### 3.3 Variabel dan Instrumen Evaluasi

Untuk menjawab rumusan masalah secara kuantitatif, penelitian ini menetapkan empat instrumen pengujian:

1. **Akurasi Pemetaan Statis REA MCP:** Membandingkan keluaran REA MCP terhadap verifikasi manual kontainer APK (`unzip`/`zipinfo`/`sha256sum`) menggunakan metrik *True Positive* (TP), *False Positive* (FP), *False Negative* (FN), *Precision*, dan *Recall*:
   $$
   \text{Precision} = \frac{TP}{TP + FP}, \quad \text{Recall} = \frac{TP}{TP + FN}
   $$
2. **Tingkat Kesesuaian Fitur (*Feature Parity*):** Persentase fitur inti lokal hasil inventarisasi REA MCP yang berhasil direkonstruksi dan lulus uji fungsional pada `ArchScan` (di luar fitur *cloud sync* yang dikecualikan pada batasan).
3. **Pengujian Kualitas Kode & Fungsionalitas:** Eksekusi `cargo test` (*unit* & *integration test* Rust), `flutter analyze` (analisis statis Dart), dan `flutter test` (*unit test* ViewModel).
4. **Benchmark Performa *Engine*, Kompresi PDF, & Akurasi OCR:**
   * Perbandingan waktu eksekusi (`ms`) pemrosesan filter citra dokumen pada **Rust FFI** terhadap implementasi pembanding di **Dart AOT** pada citra uji beresolusi identik.
   * Pengukuran ukuran berkas keluaran (KB), rasio kompresi (%), dan waktu ekspor (`ms`) untuk keempat preset kualitas PDF (`Original`, `High`, `Medium`, `Low`).
   * Evaluasi akurasi pengenalan teks OCR (*Word Accuracy* *case-sensitive* sesuai Persamaan (1) Nugraha [1]: $\text{Accuracy} = \frac{\text{jumlah kata tepat}}{\text{jumlah kata aktual}}$) menggunakan Tesseract 5.5.5 sebelum dan sesudah *pipeline* koreksi perspektif serta filter citra Rust.

---

## 4. Hasil dan Pembahasan

### 4.1 Hasil Inspeksi Statis Target Menggunakan REA MCP

Berdasarkan eksekusi `inspect_apk_signature` dan `inspect_artifact` terhadap berkas target `camscanner-5-41-0-20210414.apk`, REA MCP mengidentifikasi ukuran berkas sebesar `41.388.149` byte dengan digest `SHA-256: 78f0de11b3ceb7ea3114d5070db7e9c960b7937bf32f5ee6c929d1d102962be4` serta total `5.524` entri berkas di dalam paket split base APK (`BNDLTOOL.SF`). Rincian inventarisasi modul fitur dan tabel *Gap Analysis* terdokumentasi lengkap pada repositori proyek (`refrensi/analisis_rea_camscanner.md`).

### 4.2 Evaluasi Akurasi Pemetaan REA MCP

Pengujian verifikasi silang dijalankan menggunakan skrip `artikel_penelitian/eksperimen/verify_rea_accuracy.py` (dengan `hashlib` dan `zipfile` Python) terhadap berkas asli `camscanner_real.apk` pada lingkungan uji Linux `7.3.6-1-cachyos x86_64`, prosesor Intel Core i3-1115G4 @ 3,00 GHz (4 *thread*), RAM 11 GiB. Hasil perbandingan antara keluaran REA MCP dan verifikasi manual dirangkum pada Tabel 2.

**Tabel 2. Hasil Uji Akurasi Pemetaan Artefak Statis REA MCP vs Verifikasi Manual**

| Kategori Artefak / Fitur                           | Ditemukan REA MCP | Terverifikasi Manual (TP) |     Keliru (FP)     | Terlewat (FN) |                 Precision / Recall                 |
| :------------------------------------------------- | :---------------: | :-----------------------: | :-----------------: | :-----------: | :------------------------------------------------: |
| Metadata & *Signature* APK                       |       `6`       |           `6`           |        `0`        |     `0`     |              `100,0%` / `100,0%`              |
| Inventaris Entri Kontainer                         |     `5.524`     |         `5.523`         | `1` *(selisih)* |     `0`     |               Kesesuaian `99,98%`               |
| Pemetaan Fitur via `res/layout/`                 |      `23`      |          `23`          |        `0`        |     `2`     |               `100,0%` / `92,0%`               |
| Pemetaan Aset/Animasi (`res/raw/` & `assets/`) |       `9`       |           `9`           |        `0`        |     `0`     |              `100,0%` / `100,0%`              |
| Dekompilasi Java (JADX)                            |      `N/A`      |           `-`           |        `-`        |     `-`     | Tidak aktif (`REA_JADX_MCP_JAR` belum terpasang) |

Hasil Tabel 2 menunjukkan bahwa seluruh 6 atribut metadata dan *signature* (ukuran `41.388.149` byte, digest SHA-256, penanda split APK `META-INF/BNDLTOOL.SF`, `classes.dex`–`classes5.dex`, `AndroidManifest.xml`, dan `resources.arsc`) terverifikasi 100% identik. Pada inventaris entri kontainer ZIP, terdapat selisih 1 entri antara laporan REA MCP (`5.524`) dan `zipfile` Python (`5.523`, yang terdiri atas `1.245` berkas `res/layout*`, `16` `res/raw*`, dan `72` `assets/`) dengan tingkat kesesuaian `99,98%`. Pada pemetaan fitur berbasis `res/layout/`, seluruh 23 berkas layout kunci yang dilaporkan REA MCP benar-benar ada di dalam APK (`Precision = 100%`), namun pengecekan manual menemukan 2 klaster fitur sekunder yang tidak ikut terpetakan (`FN = 2`), yakni modul *Fax/Print* (`ac_actionbar_fax.xml`) dan *Human Translate* (`activity_human_translate_entrance.xml`), sehingga *Recall* tercatat `92,0%`. Secara objektif, temuan ini menegaskan bahwa REA MCP sangat akurat (nol *false positive*) untuk pemetaan awal artefak statis, tetapi masih memerlukan verifikasi manual dan integrasi JADX jika diinginkan cakupan fitur sekunder dan analisis alur logika kode secara penuh.

### 4.3 Implementasi Rekonstruksi dan *Feature Parity*

Arsitektur `ArchScan` berhasil diimplementasikan dengan pemisahan lapisan Flutter *Layered MVVM* dan *engine* Rust FFI. Pengujian fungsional, analisis statis kode, dan rekapitulasi *feature parity* terhadap 18 fitur inti luring pada `refrensi/analisis_rea_camscanner.md` dirangkum pada Tabel 3.

**Tabel 3. Ringkasan Pengujian Unit, Analisis Statis, dan *Feature Parity***

| Aspek Pengujian                                      | Hasil Teramati                                                                   |
| :--------------------------------------------------- | :------------------------------------------------------------------------------- |
| `cargo test` (*Engine* Rust)                     | `9/9` lulus (`5` *unit test* modul + `4` *integration test*)           |
| `flutter analyze`                                  | `0` error (`No issues found!`, waktu `5,4` detik)                          |
| `flutter test`                                     | `5/5` lulus (termasuk *End-to-End Flutter–Rust FFI* & *UI smoke test*)    |
| Tingkat *Feature Parity* (Fitur Inti Luring)       | `17/18` fitur terimplementasi (`94,4%`); `1` belum (*Curved Dewarp/PPT*) |
| Tingkat *Feature Parity* (Termasuk *Cloud Sync*) | `17/19` fitur (`89,5%`; *Cloud Sync* dikecualikan sesuai batasan)          |

### 4.4 Benchmark Performa Rust FFI dan Kompresi PDF

Pengujian performa dilakukan menggunakan foto dokumen kertas cetak nyata dari kamera ponsel (`artikel_penelitian/eksperimen/image.png`, beresolusi `899 × 1600` piksel, `4.315.200` byte RGB mentah, `256,4` KB JPEG kualitas 92) yang memiliki kemiringan, rotasi 90°, latar belakang meja/keyboard, serta bayangan lipatan buku. Pengukuran perbandingan *apples-to-apples* antara implementasi **Dart AOT** (`dart compile exe` pada `arch_scan/tool/benchmark_research.dart`) dan **Rust (`--release`)** (`arch_scan/rust/examples/bench_core.rs`) dijalankan pada algoritma piksel yang identik sebanyak 10 iterasi setelah 1 kali *warm-up* (Tabel 4 dan Gambar 2).

**Tabel 4. Perbandingan Waktu Eksekusi Pemrosesan Citra Foto Dokumen Nyata (`899 × 1600` px): Rust vs Dart AOT**

| Operasi Citra (Algoritma Identik, 10 Iterasi)      | Dart AOT (`ms`) | Rust `--release` (`ms`) | Percepatan (*Speedup*) |
| :------------------------------------------------- | :---------------: | :-------------------------: | :----------------------: |
| Filter *Grayscale* & Binarisasi Otsu (B&W)       |     `9,99`     |          `5,56`          |        `1,80×`        |
| Filter *Magic Color* (*Contrast & Brightness*) |     `48,16`     |          `9,64`          |        `5,00×`        |
| Koreksi Perspektif (*Homography Bilinear Warp*)  |     `51,81`     |          `50,46`          |        `1,03×`        |

![Perbandingan Waktu Eksekusi Pemrosesan Citra: Dart AOT vs Rust (--release)](gambar/fig2_benchmark_rust_vs_dart.png)

**Gambar 2.** Perbandingan Waktu Eksekusi Pemrosesan Citra Foto Dokumen Nyata (`899 × 1600` px): Dart AOT vs Rust (`--release`)

![Perbandingan Visual Tahapan Pipeline Pemrosesan Citra Engine Rust](gambar/fig4_visual_pipeline_rust.png)

**Gambar 3.** Perbandingan Visual Tahapan *Pipeline* Pemrosesan Citra *Engine* Rust pada Foto Dokumen Nyata: (a) Foto Asli, (b) *Perspective Warp* + Rotasi 270°, (c) *Magic Color*, dan (d) *Adaptive B&W*

Pada Tabel 4 dan Gambar 2, Rust secara konsisten lebih cepat dibanding Dart AOT pada seluruh operasi piksel, dengan percepatan paling mencolok sebesar **`5,00×`** pada operasi *Magic Color* (`9,64 ms` vs `48,16 ms`) dan **`1,80×`** pada *Grayscale/B&W* (`5,56 ms` vs `9,99 ms`) berkat optimasi *bounds-check* dan vektorisasi LLVM pada kompilasi `--release`. Pada *Homography Warp*, selisih percepatan lebih kecil (`1,03×`) karena akses memori acak (*random memory access*) pada interpolasi bilinear lebih dibatasi oleh latensi *cache* memori. Selain itu, pengujian jalur produksi penuh `ArchScanBridge.processPage` melalui `dart:ffi` (mencakup *decode* JPEG, *perspective warp*, rotasi 270°, filter adaptif `arch_scan_core`, dan *encode* JPEG) mencatat rata-rata **`80,38 ms`** (Warp Original), **`82,99 ms`** (Adaptive B&W), dan **`129,07 ms`** (Magic Color)—seluruhnya di bawah 0,13 detik. Secara visual (Gambar 3), *pipeline* Rust berhasil meluruskan halaman buku, memotong latar belakang meja/keyboard, menjernihkan bayangan kertas kekuningan pada mode *Magic Color*, dan menghasilkan binarisasi hitam-putih bersih siap OCR pada mode *Adaptive B&W*. Temuan ini sejalan dengan studi terdahulu [12], [13] serta mekanisme interoperabilitas langsung `dart:ffi` [16] yang menunjukkan bahwa memindahkan komputasi intensif dari Dart ke pustaka *native* kompilasi C-ABI menekan latensi sekaligus menjaga *UI thread* Flutter tetap responsif.

Selanjutnya, pengujian kompresi dan waktu ekspor PDF dijalankan melalui `ArchScanBridge.generateConfiguredPdf` pada 4 preset kualitas menggunakan halaman hasil pindai nyata (`out_rust_magic.jpg`) untuk skenario dokumen 1 halaman dan 5 halaman (rata-rata 5 iterasi setelah 1 *warm-up*, Tabel 5 dan Gambar 4).

**Tabel 5. Hasil Pengujian Kompresi dan Waktu Ekspor PDF Multi-Preset (Foto Dokumen Nyata)**

| Skenario Dokumen    | Preset Kualitas PDF   | Ukuran Keluaran (KB) |   Rasio Kompresi (%)   | Waktu Ekspor (`ms`) |
| :------------------ | :-------------------- | :------------------: | :---------------------: | :-------------------: |
| **1 Halaman** | `Original`          |      `201,2`      | `0,0%` *(Baseline)* |       `34,36`       |
| **1 Halaman** | `High` (~300 DPI)   |      `201,2`      |        `0,0%`        |       `25,26`       |
| **1 Halaman** | `Medium` (~150 DPI) |      `139,2`      |        `30,8%`        |       `26,18`       |
| **1 Halaman** | `Low` (~96 DPI)     |      `104,3`      |        `48,1%`        |       `28,30`       |
| **5 Halaman** | `Original`          |     `1.004,8`     | `0,0%` *(Baseline)* |      `141,75`      |
| **5 Halaman** | `High` (~300 DPI)   |     `1.004,8`     |        `0,0%`        |      `131,43`      |
| **5 Halaman** | `Medium` (~150 DPI) |      `694,8`      |        `30,8%`        |      `134,02`      |
| **5 Halaman** | `Low` (~96 DPI)     |      `520,3`      |        `48,2%`        |      `149,54`      |

![Evaluasi Ukuran Berkas dan Waktu Ekspor PDF Multi-Preset](gambar/fig3_kompresi_pdf.png)

**Gambar 4.** Evaluasi Ukuran Berkas dan Waktu Ekspor PDF Multi-Preset untuk Dokumen 1 Halaman dan 5 Halaman Foto Dokumen Nyata

Data pada Tabel 5 dan Gambar 4 memperlihatkan dua temuan penting. Pertama, preset `High` (~300 DPI) menghasilkan ukuran berkas identik dengan `Original` (`201,2 KB` untuk 1 halaman; `1.004,8 KB` untuk 5 halaman) karena dimensi halaman pindai nyata sudah berada di bawah batas *downscaling* 300 DPI. Kedua, preset `Medium` dan `Low` secara konsisten memangkas ukuran berkas sebesar **`30,8%`** dan **`48,1%–48,2%`** (hampir separuh ukuran asli) dengan waktu ekspor di bawah `150 ms` untuk dokumen 5 halaman, memberikan opsi *trade-off* yang terukur antara ukuran penyimpanan dan ketajaman visual dokumen.

### 4.5 Evaluasi Akurasi OCR Sebelum dan Sesudah *Pipeline* Rust

Untuk menjawab saran penelitian terdahulu oleh Nugraha [1] terkait perlunya koreksi kemiringan (*skew correction*) dan *preprocessing* citra sebelum OCR, dilakukan pengujian kuantitatif menggunakan `Tesseract 5.5.5` (`-l eng --psm 6`) pada keempat tahap *pipeline* foto dokumen buku nyata (`164` kata *ground truth*, skrip `artikel_penelitian/eksperimen/evaluate_ocr_accuracy.py`). Hasil pengukuran disajikan pada Tabel 6.

**Tabel 6. Evaluasi Akurasi OCR (*Word Accuracy*) Sebelum dan Sesudah *Pipeline* Citra Rust (`164` Kata *Ground Truth*)**

| Tahap *Pipeline* Citra                     | Kata Tepat (*Case-Sensitive*) | *Word Accuracy* (*Case-Sensitive*) | *Word Accuracy* (*Case-Insensitive*) |  Peningkatan vs Foto Asli  |
| :------------------------------------------- | :-----------------------------: | :------------------------------------: | :--------------------------------------: | :------------------------: |
| Foto Asli (Tanpa *Pipeline*)               |           `3 / 164`           |               `1,83%`               |                `1,83%`                | `0,00` pp *(Baseline)* |
| *Perspective Warp* + Rotasi 270°          |          `132 / 164`          |               `80,49%`               |                `84,15%`                |       `+78,66` pp       |
| *Magic Color* (*Warp* + *Enhancement*) |          `134 / 164`          |               `81,71%`               |                `84,76%`                |       `+79,88` pp       |
| *Adaptive B&W* (*Warp* + Binarisasi)     |          `85 / 164`          |               `51,83%`               |                `52,44%`                |       `+50,00` pp       |

Tabel 6 mengonfirmasi secara empiris temuan Nugraha [1] dan Shemiakina dkk. [3]: pada foto asli yang miring, terrotasi, dan berbayangan, akurasi OCR hanya mencapai **`1,83%`** (hampir gagal total). Setelah melewati tahap *Perspective Warp* dan rotasi pada *engine* Rust, akurasi melonjak drastis menjadi **`80,49%`** (`+78,66` poin persentase) dan mencapai puncak **`81,71%`** (`84,76%` *case-insensitive*) pada mode ***Magic Color***. Temuan menarik lainnya adalah mode *Adaptive B&W* menghasilkan akurasi lebih rendah (`51,83%`) dibanding *Magic Color* karena penebalan guratan huruf (*stroke thickening*) pada teks buku berukuran kecil membuat spasi antarkata yang sempit menyatu—sejalan dengan kesimpulan Yang dkk. [4] bahwa tidak ada satu metode binarisasi universal untuk seluruh jenis degradasi dokumen—sekaligus memvalidasi keputusan desain `ArchScan` untuk menetapkan ***Magic Color*** sebagai filter pindaian bawaan (*default*).

---

## 5. Kesimpulan dan Saran

### 5.1 Kesimpulan

1. Pemanfaatan **REA MCP** terbukti efektif dan akurat untuk pemetaan awal artefak statis APK secara *clean-room*, mencapai *precision* `100,0%` pada seluruh kategori (metadata/`signature`, `res/layout/`, dan `res/raw/`/`assets/`), kesesuaian inventaris entri `99,98%` (`5.524` vs `5.523`), serta *recall* `92,0%` pada pemetaan fitur berbasis layout (dengan 2 fitur sekunder terlewat dan keterbatasan modul JADX yang tidak aktif).
2. Rekonstruksi aplikasi pemindai dokumen luring **`ArchScan`** dengan arsitektur Flutter *Layered MVVM* dan *core engine* Rust melalui `dart:ffi` berhasil mencapai *feature parity* **`94,4%`** (`17/18` fitur inti luring) serta lulus seluruh pengujian otomatis (`9/9` `cargo test`, `0` error `flutter analyze`, dan `5/5` `flutter test`).
3. Hasil benchmark empiris pada foto dokumen nyata (`899 × 1600` px) membuktikan bahwa komputasi citra pada **Rust (`--release`)** lebih cepat **`1,03×` hingga `5,00×`** dibandingkan **Dart AOT** pada algoritma piksel identik (latensi *end-to-end* Rust FFI `80,38–129,07 ms`), modul ekspor PDF menekan ukuran berkas hingga **`30,8%`** (`Medium`) dan **`48,2%`** (`Low`), serta *pipeline* koreksi perspektif dan *Magic Color* meningkatkan akurasi OCR dari **`1,83%`** menjadi **`81,71%`** (`84,76%` *case-insensitive*).

### 5.2 Saran

1. Mengintegrasikan modul dekompilasi JADX (`REA_JADX_MCP_JAR`) dan memperluas objek uji pada lebih dari satu APK pemindai dokumen untuk menguji generalisasi akurasi REA MCP pada analisis alur logika kode.
2. Menyempurnakan parameter *thresholding* pada filter *Adaptive B&W* agar tidak menebalkan guratan teks berukuran kecil, serta menguji benchmark langsung pada perangkat Android fisik kelas menengah dan bawah.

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

[16] Dart Team, "C interop using dart:ffi," *Dart Documentation*, [Online]. Available: https://dart.dev/interop/c-interop. [Accessed: Dec. 17, 2026].
