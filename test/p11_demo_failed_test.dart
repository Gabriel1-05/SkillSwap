// ===========================================================================
// P11 DEMO: Unit Test yang Sengaja GAGAL (Failed)
//
// Tujuan:
//   Mendemonstrasikan bahwa jika unit test ada yang FAIL, maka:
//   1. CI/CD pipeline akan BERHENTI (tidak lanjut ke build & deploy)
//   2. Status GitHub Actions menjadi MERAH (failed)
//   3. Aplikasi TIDAK akan ter-deploy ke Firebase Hosting
//
// File ini dibuat khusus untuk P11 — setelah screenshot diambil,
// file ini di-REVERT atau dihapus agar pipeline kembali hijau.
// ===========================================================================

import 'package:flutter_test/flutter_test.dart';
import 'package:skillswap/core/utils/validators.dart';

void main() {
  group('P11 DEMO — Failed Tests (sengaja gagal untuk demonstrasi)', () {
    // -----------------------------------------------------------------------
    // FAILED TEST #1: Validator email — ekspektasi yang salah sengaja
    // -----------------------------------------------------------------------
    test('[FAIL DEMO] validateEmail harus return null untuk email valid', () {
      // Ini SENGAJA GAGAL: email valid → seharusnya null, tapi kita expect 'error'
      final result = validateEmail('valid@example.com');
      expect(
        result,
        'Format email tidak valid.', // ← SALAH: padahal null yang benar
        reason:
            'DEMO FAIL: email valid seharusnya lolos (null), '
            'bukan dikira invalid',
      );
    });

    // -----------------------------------------------------------------------
    // FAILED TEST #2: Validator password — threshold salah
    // -----------------------------------------------------------------------
    test('[FAIL DEMO] validatePassword — ekspektasi threshold salah', () {
      // Password "12345678" (8 char) → seharusnya null (valid)
      // Tapi kita expect ada error message → SENGAJA GAGAL
      final result = validatePassword('12345678');
      expect(
        result,
        'Kata sandi minimal 8 karakter.',
        reason:
            'DEMO FAIL: password 8 karakter seharusnya valid (null), '
            'bukan dikira terlalu pendek',
      );
    });

    // -----------------------------------------------------------------------
    // FAILED TEST #3: Validator nama — boundary condition salah
    // -----------------------------------------------------------------------
    test('[FAIL DEMO] validateName — nama 2 karakter dikira invalid', () {
      // "AB" (2 karakter) → seharusnya valid (null)
      // Tapi kita expect ada error → SENGAJA GAGAL
      final result = validateName('AB');
      expect(
        result,
        'Nama harus 2 sampai 50 karakter.',
        reason:
            'DEMO FAIL: nama 2 karakter seharusnya lolos minimum boundary, '
            'bukan dikira terlalu pendek',
      );
    });

    // -----------------------------------------------------------------------
    // FAILED TEST #4: Logika bisnis — nilai hardcoded salah
    // -----------------------------------------------------------------------
    test('[FAIL DEMO] 2 + 2 bukan 5 (contoh logika salah)', () {
      // Contoh paling sederhana: developer salah nulis ekspektasi
      const hasil = 2 + 2;
      expect(
        hasil,
        5, // ← SENGAJA SALAH: 2+2=4, bukan 5
        reason: 'DEMO FAIL: ini contoh bug logika — developer salah ekspektasi',
      );
    });

    // -----------------------------------------------------------------------
    // FAILED TEST #5: Null safety — expect non-null tapi dapat null
    // -----------------------------------------------------------------------
    test('[FAIL DEMO] validateEmail untuk string kosong dikira valid', () {
      // Email kosong → pasti invalid (tidak null)
      // Kita expect null (valid) → SENGAJA GAGAL
      final result = validateEmail('');
      expect(
        result,
        isNull,
        reason:
            'DEMO FAIL: email kosong seharusnya TIDAK valid, '
            'tapi kita expect valid (null)',
      );
    });
  });
}
