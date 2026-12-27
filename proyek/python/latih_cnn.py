"""Melatih CNN digit meteran 8x8, mengubah bobot ke INT8, dan menulis ROM Verilog.
Penulis: Aksama Widi Nugraha - 101032400164

Pakai : python latih_cnn.py [--ch 32] [--out ..]
Butuh : numpy, torch, scikit-learn
Jaringan: Conv 3x3 (ch filter) -> ReLU -> MaxPool 2x2 -> FC 10
"""
import argparse, csv, os
import numpy as np, torch, torch.nn as nn, torch.nn.functional as F
from sklearn.model_selection import StratifiedGroupKFold

ap = argparse.ArgumentParser()
sini = os.path.dirname(os.path.abspath(__file__))
ap.add_argument('--ch', type=int, default=32)
ap.add_argument('--out', default=os.path.join(sini, '..'))
arg = ap.parse_args()
CH = arg.ch
torch.manual_seed(0)

# ---------- Data: foto meteran asli yang sudah dikecilkan ke 8x8 ----------
baris = list(csv.reader(open(os.path.join(sini, 'digit_meteran_asli_8x8.csv'))))[1:]
y = np.array([int(b[0]) for b in baris])
grup = np.array([int(b[1]) for b in baris])
X = np.array([[int(v) for v in b[3:]] for b in baris]).reshape(-1, 8, 8)


def samakan_latar(X):
    """Balik gambar bila tepi kiri/kanan lebih terang dari tengah (dihitung sama di Verilog)."""
    tepi = X[:, :, 0].sum(1) + X[:, :, 7].sum(1)          # 16 piksel
    tengah = X[:, 1:7, 2:6].sum((1, 2))                   # 24 piksel
    return np.where((3 * tepi > 2 * tengah)[:, None, None], 255 - X, X)


Xn = samakan_latar(X)
# Satu grup (meteran/foto yang sama) tidak pernah ada di data latih dan uji sekaligus.
latih, uji = next(StratifiedGroupKFold(5, shuffle=True, random_state=0).split(X, y, grup))
uji = np.random.RandomState(0).permutation(uji)      # acak urutan supaya digit yang tampil beragam


# ---------- Pelatihan ----------
class CNN(nn.Module):
    def __init__(s):
        super().__init__()
        s.conv = nn.Conv2d(1, CH, 3)
        s.fc = nn.Linear(CH * 9, 10)

    def forward(s, x):
        return s.fc(F.max_pool2d(F.relu(s.conv(x)), 2).flatten(1))


def augment(x):
    n = len(x)
    th = torch.zeros(n, 2, 3)
    skala = 1 + (torch.rand(n, 2) - .5) * .2
    th[:, 0, 0], th[:, 1, 1] = skala[:, 0], skala[:, 1]
    th[:, :, 2] = (torch.rand(n, 2) - .5) * .35
    return F.grid_sample(x, F.affine_grid(th, x.shape, align_corners=False),
                         padding_mode='border', align_corners=False)


model = CNN()
xt = torch.tensor(Xn[latih], dtype=torch.float32)[:, None] / 255
yt = torch.tensor(y[latih])
EPOCH = 150
opt = torch.optim.AdamW(model.parameters(), 4e-3, weight_decay=1e-3)
jadwal = torch.optim.lr_scheduler.OneCycleLR(opt, 1e-2, total_steps=EPOCH * -(-len(xt) // 64))
for _ in range(EPOCH):
    for b in torch.randperm(len(xt)).split(64):
        opt.zero_grad()
        F.cross_entropy(model(augment(xt[b])), yt[b]).backward()
        opt.step()
        jadwal.step()
model.eval()

# ---------- Kuantisasi INT8 ----------
W, B = model.conv.weight.detach().numpy()[:, 0], model.conv.bias.detach().numpy()
A, C = model.fc.weight.detach().numpy(), model.fc.bias.detach().numpy()
s1, s2 = 127 / abs(W).max(), 127 / abs(A).max()
Wi, Bi = np.rint(W * s1).astype(int), np.rint(B * s1 * 255).astype(int)
Ai = np.rint(A * s2).astype(int)


def conv_int(X):
    return np.stack([sum(X[:, i:i + 6, j:j + 6] * k[i, j] for i in range(3) for j in range(3)) + b
                     for k, b in zip(Wi, Bi)], 1)


GESER = max(0, int(np.ceil(np.log2(conv_int(Xn[latih]).max() / 255))))
Ci = np.rint(C * s2 * s1 * 255 / 2 ** GESER).astype(int)


def skor_int(X):
    a = np.clip(conv_int(X).clip(0) >> GESER, 0, 255).reshape(len(X), CH, 3, 2, 3, 2).max((3, 5))
    return a.reshape(len(X), -1) @ Ai.T + Ci


# Batas terburuk harus muat di akumulator Verilog (conv 21 bit, skor 26 bit, bertanda).
assert (abs(Wi).sum((1, 2)) * 255 + abs(Bi)).max() < 2 ** 20
assert (abs(Ai).sum(1) * 255 + abs(Ci)).max() < 2 ** 25

skor = skor_int(Xn[uji])
tebak = skor.argmax(1)
with torch.no_grad():
    fl = model(torch.tensor(Xn[uji], dtype=torch.float32)[:, None] / 255).argmax(1).numpy()
print(f'data latih {len(latih)}, data uji {len(uji)}, parameter {Wi.size + Bi.size + Ai.size + Ci.size}')
print(f'akurasi uji: float {(fl == y[uji]).mean():.4f}  INT8 {(tebak == y[uji]).mean():.4f} '
      f'({(tebak == y[uji]).sum()}/{len(uji)}), geser {GESER}')

# ---------- Ekspor ----------
KEPALA = '''`timescale 1ns/1ps
// ============================================================
// Berkas     : {}
// Deskripsi  : {}
//              DIBUAT OTOMATIS oleh python/latih_cnn.py
// Penulis    : Aksama Widi Nugraha - 101032400164
// ============================================================
'''


def heks(v, bit):
    return f"{bit}'h{int(v) & (2 ** bit - 1):0{-(-bit // 4)}X}"


def rom(nama, data, bit, abit):
    s = f'''
module {nama} (
    input  wire            clk,
    input  wire [{abit - 1}:0] addr,
    output reg  signed [{bit - 1}:0] q
);
    always @(posedge clk)
        case (addr)
'''
    s += ''.join(f"            {abit}'d{i}: q <= {heks(v, bit)};\n" for i, v in enumerate(data))
    return s + f"            default: q <= {bit}'h0;\n        endcase\nendmodule\n"


fcw = Ai.reshape(10, CH, 9).transpose(1, 2, 0).ravel()    # urutan: filter, sel pool, digit
v = KEPALA.format('aksa_cnn_rom.v', 'ROM bobot dan bias CNN (INT8)')
v += rom('aksa_rom_conv', Wi.ravel(), 8, 9)
v += rom('aksa_rom_fc', fcw, 8, 12)
v += rom('aksa_rom_bias_conv', Bi, 21, 5)
v += f'''
// Bias FC (digit 0 di bit terbawah) dan parameter jaringan
module aksa_cnn_konstanta (
    output wire [259:0] bias_fc,
    output wire [4:0]   ch_akhir,
    output wire [3:0]   geser
);
    assign bias_fc  = {{{', '.join(heks(x, 26) for x in Ci[::-1])}}};
    assign ch_akhir = 5'd{CH - 1};
    assign geser    = 4'd{GESER};
endmodule
'''
open(os.path.join(arg.out, 'src/aksa_cnn_rom.v'), 'w').write(v)

for nama, d, bit in (('bobot_conv', Wi.ravel(), 8), ('bobot_fc', fcw, 8), ('bias_conv', Bi, 24), ('bias_fc', Ci, 28)):
    with open(os.path.join(arg.out, 'bobot', nama + '.hex'), 'w') as h:
        h.writelines(f'{int(x) & (2 ** bit - 1):0{bit // 4}X}\n' for x in d)

n = len(uji)
v = KEPALA.format('aksa_vektor_uji.v', f'{n} foto uji 8x8, label, dan hasil Python (simulasi saja)')
v += f'''
module aksa_vektor_uji;
    localparam N = {n};
    reg [511:0] gambar [0:N-1];   // piksel 0 di byte terbawah
    reg [3:0]   label  [0:N-1];
    reg [3:0]   tebak  [0:N-1];   // tebakan Python INT8
    reg [259:0] skor   [0:N-1];   // skor Python, digit 0 di bit terbawah
    initial begin
'''
for i, u in enumerate(uji):
    px = ''.join(f'{p:02X}' for p in X[u].ravel()[::-1])
    sk = sum((int(z) & (2 ** 26 - 1)) << (26 * d) for d, z in enumerate(skor[i]))
    v += f"        gambar[{i}] = 512'h{px}; label[{i}] = {y[u]}; tebak[{i}] = {tebak[i]}; skor[{i}] = 260'h{sk:065X};\n"
open(os.path.join(arg.out, 'src/aksa_vektor_uji.v'), 'w').write(v + '    end\nendmodule\n')
