# 🏋️‍♂️ PushUpLocker

**"Push Up Dulu, Baru Scrolling!"**

PushUpLocker adalah aplikasi disiplin diri untuk Android yang mengunci aplikasi media sosial (Instagram, TikTok, dll) dan hanya membukanya setelah Anda menyelesaikan target push-up.

---

## 🛠 Panduan Instalasi (Untuk Pemula)

Jika Anda belum pernah menggunakan Flutter, ikuti langkah ini dari nol:

### 1. Persiapan Awal
*   **Download & Install Flutter:** [Ikuti Panduan Resmi](https://docs.flutter.dev/get-started/install/windows) untuk Windows. Pastikan `flutter doctor` di terminal tidak menunjukkan error merah.
*   **Android Studio:** Install Android Studio dan SDK Android terbaru.
*   **Kabel Data:** Siapkan HP Android dan kabel data yang bagus.

### 2. Aktifkan Developer Options di HP
1.  Buka **Settings** -> **About Phone**.
2.  Ketuk **Build Number** sebanyak 7 kali sampai muncul "You are now a developer".
3.  Buka **Developer Options**, cari dan aktifkan:
    *   **USB Debugging** (Wajib)
    *   **Install via USB** (Optional)
    *   **USB Debugging (Security Settings)** (Penting jika Anda menggunakan Xiaomi/MIUI).

### 3. Masalah "Symlink Support" (Penting!)
Jika Anda menggunakan Windows, kini aplikasi memerlukan **Developer Mode** aktif untuk memproses plugin (seperti penyimpanan data profil):
1. Buka **Settings** di Windows.
2. Cari dan masuk ke **Privacy & Security** -> **For developers**.
3. Aktifkan (On) **Developer Mode**.

### 4. Jalankan Aplikasi
1.  **Download project ini** (Download ZIP atau gunakan `git clone`).
2.  Buka folder project di terminal (PowerShell/CMD).
3.  Ketik perintah berikut:
    ```bash
    flutter pub get
    ```
4.  Pastikan HP terhubung, lalu ketik `flutter run` atau tekan **F5** di VS Code.

---

## ⚙️ Pengaturan Wajib di Dalam Aplikasi

Agar aplikasi tidak dimatikan oleh sistem Android, lakukan **Setup Wajib** di menu utama:
1.  **Usage Access:** Izinkan untuk mendeteksi aplikasi apa yang sedang Anda buka.
2.  **Display Over Other Apps:** Izinkan untuk menampilkan layar kunci di atas aplikasi lain.
3.  **Battery Optimization:** Pilih "Jangan Batasi" (No Restrictions) agar monitor tetap jalan saat layar mati.

---

## 📜 Log Perkembangan Proyek (Changelog)

Berikut adalah riwayat pengembangan fitur dan perbaikan bug:

### **[v1.3.0] - 2026-04-09 (Phase 4: Personal Dashboard & Fitness Tracking)**
*   **Fitur Baru: Section "Me" (Dashboard)** — Pemantauan aktivitas push-up harian secara visual dengan ring progress.
*   **Fitur Baru: Profil Pengguna & Target Kustom** — Pengaturan Tinggi Badan, Berat Badan, Usia, dan **Target Push-Up Harian** pribadi.
*   **Fitur Baru: Pelacakan Kalori** — Estimasi pembakaran kalori otomatis berdasarkan profil fisik pengguna (Formula MET).
*   **Fitur Baru: Real-time Data Sync** — Sinkronisasi statistik instan antara Lock Screen dan Dashboard menggunakan `ValueNotifier`.
*   **Pembaruan Visual: Premium Dark Fitness Theme** — Antarmuka seragam bertema gelap premium untuk Home, Lock Screen, dan Dashboard.
*   **Pembaruan Visual: Navigasi Bottom Bar** — Integrasi navigasi bawah yang modern dan responsif.
*   **Perbaikan Bug:** Perbaikan *null-safety* pada mekanisme penarikan konfigurasi aplikasi selama proses kunci.

### **[v1.2.0] - 2026-04-09 (Phase 3: Multi-App Support)**
*   **Fitur Baru:** Dukungan mengunci banyak aplikasi sekaligus (**Multi-App Selection**).
*   **Fitur Baru:** Target Push-Up berbeda per-aplikasi (Custom Target).
*   **Fitur Baru:** Persistensi data JSON — Konfigurasi tidak hilang saat HP reboot.
*   **Perbaikan Bug:** Memperbaiki build error `.withValues` agar kompatibel dengan Flutter versi lama.
*   **Pembaruan:** Dokumentasi README profesional & Bahan Presentasi PPT.

### **[v1.1.0] - 2026-04-08 (Phase 2: UX & Stability)**
*   **Fitur Baru:** **Grace Period 1 Menit** — Memberikan kelonggaran waktu sebelum aplikasi dikunci kembali.
*   **Fitur Baru:** Universal Background Setup Guide untuk berbagai merk HP (Xiaomi, Oppo, Vivo, dll).
*   **Perbaikan Bug:** Tombol 'Back' sekarang mengarahkan balik ke Home Screen saat cancel, bukan balik ke menu PushUpLocker.
*   **Perbaikan Bug:** Mencegah penumpukan layar kunci jika aplikasi dibuka berulang kali secara cepat.

### **[v1.0.0] - 2026-04-07 (Phase 1: Inisiasi)**
*   **Fitur Baru:** Core Engine (Android Foreground Service) untuk monitor aplikasi.
*   **Fitur Baru:** Layar Lock Screen transparan dengan counter push-up manual.
*   **Pembaruan:** Integrasi dasar MethodChannel antara Dart dan Kotlin.

---

## 🏗 Teknologi
*   **Frontend:** Flutter (Dart) - Material 3 UI.
*   **Native Engine:** Kotlin (Android Service).
*   **Database:** SharedPreferences (JSON String Storage).

*Aplikasi ini dikembangkan untuk kebutuhan edukasi dan peningkatan disiplin diri.*
