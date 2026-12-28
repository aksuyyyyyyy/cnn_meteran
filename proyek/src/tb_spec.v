`timescale 1ns/1ps
// ============================================================
// Testbench self-checking terhadap spesifikasi BAB III (FR-01 .. FR-11)
// Modul uji : aksa_cnn_meteran
// Golden    : aksa_vektor_uji.v (digit dan 10 skor dari Python)
// Pemakaian : +N=<jumlah foto> membatasi jumlah foto (bawaan: semua)
// ============================================================
module tb_spec;
    localparam PERIODE_NS    = 10;       // 100 MHz
    localparam LAT_ACUAN     = 19019;    // siklus, Tabel 3.4
    localparam BATAS_SIKLUS  = 100000;   // FR-11: 1 ms pada 100 MHz

    reg        clk, rst_n, px_valid;
    reg  [7:0] px_data;
    wire       px_ready, digit_valid;
    wire [3:0] digit;

    aksa_cnn_meteran dut (.clk(clk), .rst_n(rst_n), .px_valid(px_valid), .px_data(px_data),
                          .px_ready(px_ready), .digit(digit), .digit_valid(digit_valid));
    aksa_vektor_uji vek ();

    initial clk = 1'b0;
    always #(PERIODE_NS/2) clk = ~clk;

    integer nrun, i, p, errors, err_total, benar, t;
    integer lat_hasil, lat_min, lat_maks;

    // ---- Monitor latensi dan perilaku px_ready (FR-01, FR-02, FR-11) ----
    integer mon_n, mon_cnt;
    reg     mon_aktif;
    integer ready_salah;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin mon_n = 0; mon_aktif = 1'b0; mon_cnt = 0; lat_hasil = 0; end
        else begin
            if (mon_aktif) begin
                mon_cnt = mon_cnt + 1;
                if (digit_valid) begin
                    lat_hasil = mon_cnt - 1;   // digit_valid terlihat satu tepi setelah di-set
                    mon_aktif = 1'b0;
                end else if (px_ready) ready_salah = ready_salah + 1;   // px_ready harus 0 saat menghitung
            end else if (px_valid && px_ready) begin
                if (mon_n == 63) begin mon_n = 0; mon_aktif = 1'b1; mon_cnt = 0; end
                else mon_n = mon_n + 1;
            end
        end
    end

    task kirim;   // jml piksel foto n; jeda=1 menyisipkan px_valid=0 secara acak
        input integer n, jml, jeda;
        begin
            for (p = 0; p < jml; p = p + 1) begin
                @(negedge clk);
                while (jeda && ($random & 1)) begin
                    px_valid = 1'b0; px_data = $random;
                    @(negedge clk);
                end
                px_valid = 1'b1;
                px_data  = vek.gambar[n][8*p +: 8];
            end
            @(negedge clk); px_valid = 1'b0;
        end
    endtask

    task tunggu_hasil;
        begin
            t = 0;
            while (!digit_valid && t < 2*BATAS_SIKLUS) begin @(negedge clk); t = t + 1; end
        end
    endtask

    task cek;     // bandingkan digit dan 10 skor dengan Python (FR-06)
        input integer n;
        begin
            tunggu_hasil;
            if (!digit_valid || digit !== vek.tebak[n] || dut.skor !== vek.skor[n]) begin
                errors = errors + 1;
                if (errors <= 10)
                    $display("FAIL: foto %0d, Verilog=%0d Python=%0d valid=%b", n, digit, vek.tebak[n], digit_valid);
            end
        end
    endtask

    task report;
        input [8*60-1:0] name;
        begin
            if (errors == 0) $display("[PASS] %0s", name);
            else             $display("[FAIL] %0s (%0d error)", name, errors);
            err_total = err_total + errors;
            errors = 0;
        end
    endtask

    initial begin
        if (!$value$plusargs("N=%d", nrun)) nrun = vek.N;
        if (nrun > vek.N) nrun = vek.N;
        $display("==============================================");
        $display(" Testbench spesifikasi aksa_cnn_meteran (FR-01 .. FR-11), %0d foto", nrun);
        $display("==============================================");
        errors = 0; err_total = 0; benar = 0; ready_salah = 0;
        lat_min = 1000000; lat_maks = 0;
        px_valid = 1'b0; px_data = 8'd0; rst_n = 1'b0;

        // ---- FR-07: keadaan setelah reset ----
        repeat (3) @(negedge clk);
        if (digit !== 4'd0 || digit_valid !== 1'b0 || px_ready !== 1'b1) errors = errors + 1;
        rst_n = 1'b1;
        report("FR-07 keadaan setelah reset (digit=0, valid=0, ready=1)");

        // ---- FR-01..06, 08, 11: seluruh foto uji ----
        for (i = 0; i < nrun; i = i + 1) begin
            // digit_valid harus turun begitu piksel pertama foto berikutnya diterima (FR-05)
            kirim(i, 64, 0);
            if (digit_valid !== 1'b0) errors = errors + 1;
            cek(i);
            if (digit === vek.label[i]) benar = benar + 1;
            @(negedge clk);   // beri monitor satu tepi untuk mencatat latensi
            if (i < 3) $display("  foto %0d: label asli = %0d, tebakan CNN = %0d, latensi = %0d siklus", i, vek.label[i], digit, lat_hasil);
            if (lat_hasil < lat_min) lat_min = lat_hasil;
            if (lat_hasil > lat_maks) lat_maks = lat_hasil;
            // hasil ditahan dan px_ready kembali 1 (FR-05, FR-02)
            repeat (5) @(negedge clk);
            if (digit_valid !== 1'b1 || digit !== vek.tebak[i] || px_ready !== 1'b1) errors = errors + 1;
        end
        report("FR-06 digit dan 10 skor sama dengan Python pada semua foto");

        if (lat_min == LAT_ACUAN && lat_maks == LAT_ACUAN) $display("[PASS] Latensi %0d siklus pada semua foto", lat_min);
        else begin $display("[FAIL] Latensi %0d..%0d siklus, acuan %0d", lat_min, lat_maks, LAT_ACUAN); err_total = err_total + 1; end
        if (lat_maks + 64 <= BATAS_SIKLUS) $display("[PASS] FR-11 total %0d siklus = %0d ns (batas 1 ms)", lat_maks + 64, (lat_maks + 64) * PERIODE_NS);
        else begin $display("[FAIL] FR-11 total %0d siklus melebihi 1 ms", lat_maks + 64); err_total = err_total + 1; end
        if (ready_salah == 0) $display("[PASS] FR-02 px_ready = 0 selama perhitungan");
        else begin $display("[FAIL] FR-02 px_ready = 1 saat menghitung (%0d kali)", ready_salah); err_total = err_total + 1; end

        // ---- FR-01: px_valid terputus-putus ----
        for (i = 0; i < 5 && i < nrun; i = i + 1) begin kirim(i, 64, 1); cek(i); end
        report("FR-01 px_valid terputus-putus");

        // ---- FR-07: reset asinkron saat memuat dan saat menghitung ----
        kirim(3 % nrun, 20, 0);
        #3 rst_n = 1'b0; #1;                                   // di antara dua tepi clock
        if (digit !== 4'd0 || digit_valid !== 1'b0 || px_ready !== 1'b1) errors = errors + 1;
        @(negedge clk); rst_n = 1'b1;
        kirim(1 % nrun, 64, 0); cek(1 % nrun);
        kirim(2 % nrun, 64, 0);
        repeat (777) @(negedge clk);
        #3 rst_n = 1'b0; #1;                                   // reset di tengah konvolusi
        if (digit !== 4'd0 || digit_valid !== 1'b0 || px_ready !== 1'b1) errors = errors + 1;
        @(negedge clk); rst_n = 1'b1;
        kirim(4 % nrun, 64, 0); cek(4 % nrun);
        report("FR-07 reset asinkron saat memuat dan menghitung");

        // ---- FR-01: piksel saat sibuk harus diabaikan ----
        kirim(5 % nrun, 64, 0);
        px_valid = 1'b1; px_data = 8'hFF;
        repeat (500) @(negedge clk);
        px_valid = 1'b0;
        cek(5 % nrun);
        report("FR-01 piksel saat sibuk diabaikan");

        // ---- FR-08: akurasi ----
        $display("----------------------------------------------");
        $display(" Akurasi terhadap label asli: %0d dari %0d foto (%0d.%0d%%)", benar, nrun, benar*100/nrun, (benar*1000/nrun)%10);
        if (nrun == vek.N) begin
            if (benar*100 >= 80*nrun) $display("[PASS] FR-08 akurasi >= 80%%");
            else begin $display("[FAIL] FR-08 akurasi < 80%%"); err_total = err_total + 1; end
        end
        if (err_total == 0) $display(" HASIL AKHIR: PASS");
        else                $display(" HASIL AKHIR: FAIL (%0d error)", err_total);
        $display("==============================================");
        $finish;
    end
endmodule
