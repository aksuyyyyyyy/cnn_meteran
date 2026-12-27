# CNN INT8 pengenal digit meteran 8x8: aksa_cnn_meteran

**Aksama Widi Nugraha (101032400164)**

Jaringan: Conv 3x3 (32 filter) -> ReLU -> MaxPool 2x2 -> FC 10 -> argmax. Total 3.210 parameter, bobot INT8.

| Isi | Berkas |
|---|---|
| Desain utama | `src/aksa_cnn_meteran.v` |
| ROM bobot (dibuat otomatis) | `src/aksa_cnn_rom.v` |
| Testbench dan data uji | `src/tb_aksa_cnn_meteran.v`, `src/aksa_vektor_uji.v` |
| Pelatihan dan kuantisasi | `python/latih_cnn.py` |
| Bobot dalam heksadesimal | `bobot/*.hex` |

## Hasil
- Data: 921 foto digit meteran asli, 740 untuk latih dan 181 untuk uji. Foto dari sumber yang sama tidak dicampur antara latih dan uji.
- Akurasi data uji: float 83,98%, INT8 84,53% (153 dari 181).
- Verilog dan Python menghasilkan digit dan skor yang sama persis untuk 181 foto uji (Icarus Verilog).
- Waktu hitung 19.019 clock per foto, sekitar 0,19 ms pada 100 MHz.

## Menjalankan
1. **ModelSim**: File > Change Directory ke folder ini, lalu ketik `do sim.do`. Simulasi penuh bisa makan beberapa menit.
2. **Quartus**: dari folder `quartus_cli`, jalankan `quartus_sh -t build.tcl`.
3. **LibreLane**: `librelane config.json` dari dalam nix-shell.

## Batasan
- Masukan berupa satu digit yang sudah dipotong, dikecilkan ke 8x8, dan kontrasnya direntangkan ke 0-255. Langkah itu dikerjakan di luar chip.
- Digit yang sedang berputar di antara dua angka tidak dikenali.

## Sumber
- Foto: https://github.com/jomjol/neural-network-digital-counter-readout
- Acuan arsitektur: https://github.com/123-code/cnn_chip (MIT). Verilog di sini ditulis ulang.
