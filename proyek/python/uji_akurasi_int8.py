"""Menguji akurasi model CNN INT8 (golden model Python) TANPA melatih ulang dan tanpa scikit-learn.
Membaca bobot dari bobot/*.hex dan 181 foto uji beserta labelnya dari src/aksa_vektor_uji.v
(foto uji yang sama dengan yang dipakai testbench), lalu menghitung akurasi.
Butuh: numpy saja.
Pemakaian (dari folder proyek):  python python/uji_akurasi_int8.py
"""
import os, re
import numpy as np

sini = os.path.dirname(os.path.abspath(__file__))
proyek = os.path.join(sini, "..")
CH, GESER = 32, 8          # jumlah filter dan pergeseran (sama dengan konstanta di aksa_cnn_rom.v)

def baca_hex(nama, bit):
    v = [int(l.strip(), 16) for l in open(os.path.join(proyek, "bobot", nama)) if l.strip()]
    return np.array([x - (1 << bit) if x >= (1 << (bit - 1)) else x for x in v], dtype=np.int64)

Wi = baca_hex("bobot_conv.hex", 8).reshape(CH, 3, 3)
Bi = baca_hex("bias_conv.hex", 24)
Ai = baca_hex("bobot_fc.hex", 8).reshape(CH, 9, 10).transpose(2, 0, 1).reshape(10, CH * 9)
Ci = baca_hex("bias_fc.hex", 28)

# Foto uji: gambar[i] = 512'h<64 byte, piksel 0 di byte terbawah>; label[i] = <digit>
teks = open(os.path.join(proyek, "src", "aksa_vektor_uji.v")).read()
pola = re.findall(r"gambar\[\d+\] = 512'h([0-9A-Fa-f]{128}); label\[\d+\] = (\d+);", teks)
X = np.array([[int(h[k:k + 2], 16) for k in range(0, 128, 2)][::-1] for h, _ in pola], dtype=np.int64).reshape(-1, 8, 8)
y = np.array([int(l) for _, l in pola])

def samakan_latar(X):
    tepi = X[:, :, 0].sum(1) + X[:, :, 7].sum(1)
    tengah = X[:, 1:7, 2:6].sum((1, 2))
    return np.where((3 * tepi > 2 * tengah)[:, None, None], 255 - X, X)

def skor_int(X):
    konv = np.stack([sum(X[:, i:i + 6, j:j + 6] * k[i, j] for i in range(3) for j in range(3)) + b
                     for k, b in zip(Wi, Bi)], 1)
    a = np.clip(konv.clip(0) >> GESER, 0, 255).reshape(len(X), CH, 3, 2, 3, 2).max((3, 5))
    return a.reshape(len(X), -1) @ Ai.T + Ci

tebak = skor_int(samakan_latar(X)).argmax(1)
benar = int((tebak == y).sum())
print(f"data uji: {len(y)} foto")
print(f"akurasi INT8: {benar}/{len(y)} = {100 * benar / len(y):.2f}%")

print("\nAkurasi per digit (benar/jumlah):")
for d in range(10):
    m = y == d
    print(f"  digit {d}: {int((tebak[m] == d).sum())}/{int(m.sum())}")

print("\nMatriks kebingungan (baris = label asli, kolom = tebakan):")
cm = np.zeros((10, 10), dtype=int)
for a, b in zip(y, tebak): cm[a, b] += 1
print("      " + " ".join(f"{d:3d}" for d in range(10)))
for d in range(10): print(f"  {d:2d}: " + " ".join(f"{v:3d}" for v in cm[d]))
