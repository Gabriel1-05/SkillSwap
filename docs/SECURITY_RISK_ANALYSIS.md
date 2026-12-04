# Analisis Risiko Keamanan — SkillSwap

Dokumen ini merangkum hasil peninjauan risiko keamanan pada kode aplikasi **SkillSwap**, khususnya pada area **izin perangkat**, **penyimpanan sensitif**, dan **log**.

---

## Risiko Utama yang Dipilih: **Penyimpanan Sensitif**

### 1. Fitur Terkait
- **Penjadwalan Sesi (Mode Tatap Muka) & Data Lokal**
  - `lib/screens/booking_screen.dart`
  - `lib/services/local_skill_swap_repository.dart`
  - `lib/services/local_storage_service.dart`
- **Foto Profil Lokal**
  - `lib/providers/profile_photo_provider.dart`
  - `lib/services/local_storage_service.dart` (`setString`)

### 2. Pemicu (*Trigger*)
- User memilih mode belajar **Tatap muka** di halaman **Sesi**, menekan tombol **`Gunakan lokasi saat ini`**, lalu menyimpan jadwal melalui **`Buat jadwal sesi`**.
- User mengambil foto profil melalui tombol **`Ambil foto profil`** di halaman **Profil**.
- `LocalStorageService` menyimpan seluruh data tersebut sebagai teks JSON biasa (*plaintext*) ke dalam `shared_preferences` (`addItem` / `setString`) tanpa enkripsi, dan data tersebut **tidak dihapus otomatis** saat user melakukan `logout` (`AuthProvider.logout` hanya memanggil `_auth.signOut()`).

### 3. Data atau Akses yang Terpapar
- **Koordinat lokasi GPS akurat:** `latitude`, `longitude`, dan `locationAccuracyMeters`.
- **Detail jadwal pertemuan:** `date`, `startTime`, `endTime`, `meetingLink`, `teacherId`, dan `learnerId`.
- **Data foto profil:** byte gambar yang disimpan di `shared_preferences`.
- **Dampak paparan:** Pada platform Web (`localStorage` browser) atau Android (`SharedPreferences` XML tanpa enkripsi), pihak lain yang menggunakan perangkat/browser yang sama setelah user logout—atau skrip/ekstensi tidak tepercaya di browser—dapat membaca koordinat lokasi, jadwal pertemuan, dan foto profil milik pengguna sebelumnya.

### 4. Rekomendasi Mitigasi
- Gunakan penyimpanan terenkripsi (`flutter_secure_storage`) untuk data sensitif atau bersihkan kunci lokasi/foto dari `shared_preferences` saat user `logout` (atau beri opsi hapus otomatis).

---

## Catatan Pembanding (Area Lain)
- **Izin Perangkat (`location_capture_service.dart`, `profile_photo_service.dart`):** Izin kamera dan lokasi bersifat opsional, hanya diminta saat user menekan tombol eksplisit, dan penolakan izin ditangani dengan pesan yang jelas tanpa crash.
- **Log (`lib/core/logging/app_logger.dart`):** `AppLogger` hanya mencatat nama event yang tervalidasi (`^[a-z][a-z0-9_.-]{1,79}$`), `error.runtimeType`, dan `stackTrace` tanpa menyertakan email, token, UID, atau nilai form.
