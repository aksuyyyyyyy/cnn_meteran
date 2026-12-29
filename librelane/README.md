# LibreLane: aksa_cnn_meteran

LibreLane 3.0.17, PDK SKY130 (sky130_fd_sc_hd), FP_CORE_UTIL 25.

| | `100mhz/` | `50mhz/` |
|---|---|---|
| CLOCK_PERIOD | 10 ns | 20 ns |
| Ukuran chip | 551,88 x 562,60 um | 569,24 x 579,96 um |
| Setup slack terburuk (ss, 100C, 1,6 V) | -4,90 ns | 5,21 ns |
| Hold slack terburuk | 0,11 ns | 0,11 ns |
| DRC / LVS | 0 / cocok | 0 / cocok |
| Net melanggar antena | 2 | 0 |
| Pelanggaran max slew / max cap | 3300 / 22 | 1425 / 57 |

Isi tiap folder: `config.json`, `src/`, dan `runs/` berisi log, laporan, serta hasil akhir (`final/gds`, `final/metrics.csv`).
Berkas antara yang besar (odb, spef, sdf, def) tidak disertakan. Jalankan ulang untuk membuatnya:

    cd ~/librelane && nix-shell
    librelane config.json
