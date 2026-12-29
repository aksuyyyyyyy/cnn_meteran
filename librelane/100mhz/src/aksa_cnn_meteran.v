`timescale 1ns/1ps
// ============================================================
// Modul      : aksa_cnn_meteran
// Deskripsi  : CNN INT8 untuk mengenali satu digit meteran 8x8.
//              Conv 3x3 -> ReLU -> MaxPool 2x2 -> FC 10 -> argmax.
//              Satu pengali dipakai bergantian supaya areanya kecil.
//              Verilog-2001, synthesizable.
// Pemakaian  : kirim 64 piksel (baris demi baris) lewat px_data
//              saat px_valid=1 dan px_ready=1. Hasil ada di digit
//              saat digit_valid=1, sampai piksel berikutnya masuk.
// Penulis    : Aksama Widi Nugraha - 101032400164
// ============================================================
module aksa_cnn_meteran (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       px_valid,
    input  wire [7:0] px_data,
    output wire       px_ready,
    output reg  [3:0] digit,
    output reg        digit_valid
);
    localparam S_LOAD = 3'd0,   // terima 64 piksel
               S_INIT = 3'd1,   // tentukan pembalikan, isi bias FC
               S_CONV = 3'd2,   // 9 perkalian untuk satu posisi filter
               S_POOL = 3'd3,   // ReLU, geser, simpan nilai maksimum
               S_FC   = 3'd4,   // 10 perkalian, satu per digit
               S_NEXT = 3'd5,   // sel pool / filter berikutnya
               S_ARG  = 3'd6;   // cari skor terbesar

    reg [2:0] state;
    reg [3:0] step;             // hitungan langkah di dalam state

    // ---- Konstanta dan ROM bobot ----
    wire [259:0] bias_fc;
    wire [4:0]   ch_akhir;
    wire [3:0]   geser;
    aksa_cnn_konstanta u_konst (.bias_fc(bias_fc), .ch_akhir(ch_akhir), .geser(geser));

    reg  [8:0]  a_conv;         // alamat bobot conv
    reg  [8:0]  a_conv_awal;    // alamat bobot pertama filter aktif
    reg  [11:0] a_fc;           // alamat bobot FC, selalu berurutan
    reg  [4:0]  ch;
    wire signed [7:0]  w_conv, w_fc;
    wire signed [20:0] b_conv;
    aksa_rom_conv      u_rom_conv (.clk(clk), .addr(a_conv), .q(w_conv));
    aksa_rom_fc        u_rom_fc   (.clk(clk), .addr(a_fc),   .q(w_fc));
    aksa_rom_bias_conv u_rom_bias (.clk(clk), .addr(ch),     .q(b_conv));

    // ---- Memori gambar dan penyamaan latar ----
    reg [7:0]  img [0:63];
    reg [5:0]  n_px;
    reg [11:0] sum_tepi;        // kolom 0 dan 7       (16 piksel)
    reg [12:0] sum_tengah;      // baris 1-6, kolom 2-5 (24 piksel)
    reg        balik;           // 1 = latar terang, gambar dibalik

    wire       ambil    = px_valid && px_ready;
    wire       di_tepi  = (n_px[2:0] == 3'd0) || (n_px[2:0] == 3'd7);
    wire       di_tengah = (n_px[5:3] != 3'd0) && (n_px[5:3] != 3'd7) &&
                           (n_px[2:0] >= 3'd2) && (n_px[2:0] <= 3'd5);
    assign px_ready = (state == S_LOAD);

    always @(posedge clk)
        if (ambil) img[n_px] <= px_data;

    // ---- Posisi filter: sel pool (pr,pc), posisi dalam sel (q), elemen kernel (kr,kc) ----
    reg  [1:0] pr, pc, q, kr, kc;
    wire [2:0] baris = {pr, q[1]} + {1'b0, kr};
    wire [2:0] kolom = {pc, q[0]} + {1'b0, kc};

    // ---- Jalur data: baca -> kali -> akumulasi ----
    reg         [7:0]  px_q, maks;
    reg                v1, v2;
    wire               fc   = (state == S_FC);
    wire signed [8:0]  op_a = {1'b0, fc ? maks : px_q};
    wire signed [7:0]  op_b = fc ? w_fc : w_conv;
    reg  signed [16:0] hasil_kali;
    reg  signed [20:0] acc;

    wire        [20:0] tergeser = acc >> geser;
    wire        [7:0]  aktif = acc[20]          ? 8'd0   :     // ReLU
                               (|tergeser[20:8]) ? 8'd255 :     // saturasi
                                                   tergeser[7:0];

    // Skor 10 digit disimpan sebagai cincin: elemen terdepan selalu skor[25:0]
    reg         [259:0] skor;
    wire signed [25:0]  depan = skor[25:0];
    reg  signed [25:0]  terbaik;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_LOAD;  step <= 4'd0;
            n_px <= 6'd0;     sum_tepi <= 12'd0;  sum_tengah <= 13'd0;  balik <= 1'b0;
            a_conv <= 9'd0;   a_conv_awal <= 9'd0; a_fc <= 12'd0;       ch <= 5'd0;
            pr <= 2'd0; pc <= 2'd0; q <= 2'd0; kr <= 2'd0; kc <= 2'd0;
            px_q <= 8'd0;     maks <= 8'd0;       v1 <= 1'b0;           v2 <= 1'b0;
            hasil_kali <= 17'd0; acc <= 21'd0;    skor <= 260'd0;       terbaik <= 26'd0;
            digit <= 4'd0;    digit_valid <= 1'b0;
        end else begin
            // Pipeline yang selalu berjalan
            px_q       <= img[{baris, kolom}] ^ {8{balik}};
            hasil_kali <= op_a * op_b;
            v1         <= (state == S_CONV && step < 4'd9) || (fc && step < 4'd10);
            v2         <= v1;

            case (state)
                S_LOAD: if (ambil) begin
                    digit_valid <= 1'b0;
                    n_px        <= n_px + 6'd1;
                    if (di_tepi)   sum_tepi   <= sum_tepi   + {4'b0, px_data};
                    if (di_tengah) sum_tengah <= sum_tengah + {5'b0, px_data};
                    if (n_px == 6'd63) state <= S_INIT;
                end

                S_INIT: begin
                    // rata-rata tepi > rata-rata tengah  <=>  3*tepi > 2*tengah
                    balik <= ({2'b0, sum_tepi} + {1'b0, sum_tepi, 1'b0}) > {sum_tengah, 1'b0};
                    sum_tepi <= 12'd0;  sum_tengah <= 13'd0;
                    skor <= bias_fc;
                    ch <= 5'd0;  a_conv <= 9'd0;  a_conv_awal <= 9'd0;  a_fc <= 12'd0;
                    maks <= 8'd0;  step <= 4'd0;
                    state <= S_CONV;
                end

                S_CONV: begin
                    step <= step + 4'd1;
                    if (step < 4'd9) begin
                        a_conv <= a_conv + 9'd1;
                        if (kc == 2'd2) begin
                            kc <= 2'd0;
                            kr <= (kr == 2'd2) ? 2'd0 : kr + 2'd1;
                        end else
                            kc <= kc + 2'd1;
                    end
                    if (step == 4'd1) acc <= b_conv;
                    else if (v2)      acc <= acc + {{4{hasil_kali[16]}}, hasil_kali};
                    if (step == 4'd11) begin
                        step <= 4'd0;
                        state <= S_POOL;
                    end
                end

                S_POOL: begin
                    if (aktif > maks) maks <= aktif;
                    a_conv <= a_conv_awal;
                    q      <= q + 2'd1;
                    state  <= (q == 2'd3) ? S_FC : S_CONV;
                end

                S_FC: begin
                    step <= step + 4'd1;
                    if (step < 4'd10) a_fc <= a_fc + 12'd1;
                    if (v2) skor <= {depan + {{9{hasil_kali[16]}}, hasil_kali}, skor[259:26]};
                    if (step == 4'd12) begin
                        step <= 4'd0;
                        state <= S_NEXT;
                    end
                end

                S_NEXT: begin
                    maks  <= 8'd0;
                    state <= S_CONV;
                    if (pc != 2'd2) pc <= pc + 2'd1;
                    else begin
                        pc <= 2'd0;
                        if (pr != 2'd2) pr <= pr + 2'd1;
                        else begin
                            pr <= 2'd0;
                            if (ch == ch_akhir) state <= S_ARG;
                            else begin
                                ch          <= ch + 5'd1;
                                a_conv      <= a_conv_awal + 9'd9;
                                a_conv_awal <= a_conv_awal + 9'd9;
                            end
                        end
                    end
                end

                S_ARG: begin
                    step <= step + 4'd1;
                    skor <= {depan, skor[259:26]};
                    if (step == 4'd0 || depan > terbaik) begin
                        terbaik <= depan;
                        digit   <= step;
                    end
                    if (step == 4'd9) begin
                        step        <= 4'd0;
                        digit_valid <= 1'b1;
                        state       <= S_LOAD;
                    end
                end

                default: state <= S_LOAD;
            endcase
        end
    end
endmodule
