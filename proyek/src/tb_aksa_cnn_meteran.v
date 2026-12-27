`timescale 1ns/1ps
// ============================================================
// Self-checking testbench untuk aksa_cnn_meteran
// Setiap foto uji dibandingkan dengan hasil Python: digit dan
// kesepuluh skor harus sama persis.
// Penulis : Aksama Widi Nugraha - 101032400164
// ============================================================
module tb_aksa_cnn_meteran;
    reg        clk, rst_n, px_valid;
    reg  [7:0] px_data;
    wire       px_ready, digit_valid;
    wire [3:0] digit;

    integer i, p, errors, err_total, benar, siklus, siklus_awal;

    aksa_cnn_meteran dut (
        .clk(clk), .rst_n(rst_n),
        .px_valid(px_valid), .px_data(px_data), .px_ready(px_ready),
        .digit(digit), .digit_valid(digit_valid)
    );
    aksa_vektor_uji vek ();

    // Clock 100 MHz (periode 10 ns)
    initial clk = 1'b0;
    always #5 clk = ~clk;
    initial siklus = 0;
    always @(posedge clk) siklus = siklus + 1;

    // Kirim jml piksel gambar ke-n; jeda=1 menyisipkan px_valid=0 secara acak
    task kirim;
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

    // Tunggu hasil (dengan batas waktu), lalu cocokkan dengan Python
    task cek;
        input integer n;
        integer t;
        begin
            t = 0;
            while (!digit_valid && t < 50000) begin @(negedge clk); t = t + 1; end
            if (!digit_valid || digit !== vek.tebak[n] || dut.skor !== vek.skor[n]) begin
                errors = errors + 1;
                if (errors <= 10)
                    $display("FAIL: foto %0d, Verilog=%0d Python=%0d valid=%b",
                             n, digit, vek.tebak[n], digit_valid);
            end
        end
    endtask

    task report;
        input [8*48-1:0] name;
        begin
            if (errors == 0) $display("[PASS] %0s", name);
            else             $display("[FAIL] %0s (%0d error)", name, errors);
            err_total = err_total + errors;
            errors = 0;
        end
    endtask

    initial begin
        $display("==============================================");
        $display(" Testbench aksa_cnn_meteran oleh Aksama Widi Nugraha - 101032400164");
        $display("==============================================");
        errors = 0; err_total = 0; benar = 0;
        px_valid = 1'b0; px_data = 8'd0;

        // ---- Skenario 1: reset ----
        rst_n = 1'b0;
        repeat (3) @(negedge clk);
        if (digit !== 4'd0 || digit_valid !== 1'b0 || px_ready !== 1'b1) errors = errors + 1;
        rst_n = 1'b1;
        report("Reset (rst_n = 0)");

        // ---- Skenario 2: seluruh foto uji ----
        for (i = 0; i < vek.N; i = i + 1) begin
            kirim(i, 64, 0);
            siklus_awal = siklus;
            cek(i);
            if (digit === vek.label[i]) benar = benar + 1;
            if (i < 10)
                $display("  foto %0d: label asli = %0d, tebakan CNN = %0d", i, vek.label[i], digit);
            if (i % 30 == 29) $display("  ... %0d dari %0d foto selesai", i + 1, vek.N);
        end
        $display("  waktu hitung per foto = %0d clock", siklus - siklus_awal);
        report("Semua foto uji sama dengan Python");

        // ---- Skenario 3: piksel datang tersendat ----
        for (i = 0; i < 10; i = i + 1) begin
            kirim(i, 64, 1);
            cek(i);
        end
        report("px_valid terputus-putus");

        // ---- Skenario 4: reset saat memuat dan saat menghitung ----
        kirim(3, 20, 0);
        rst_n = 1'b0; @(negedge clk); rst_n = 1'b1;
        kirim(1, 64, 0); cek(1);
        kirim(2, 64, 0);
        repeat (777) @(negedge clk);
        rst_n = 1'b0; @(negedge clk); rst_n = 1'b1;
        kirim(4, 64, 0); cek(4);
        report("Reset di tengah proses");

        // ---- Skenario 5: piksel saat sibuk harus diabaikan ----
        kirim(5, 64, 0);
        px_valid = 1'b1; px_data = 8'hFF;
        repeat (500) @(negedge clk);
        px_valid = 1'b0;
        cek(5);
        report("Piksel saat sibuk diabaikan");

        $display("----------------------------------------------");
        $display(" Akurasi terhadap label asli: %0d dari %0d foto", benar, vek.N);
        if (err_total == 0) $display(" HASIL AKHIR: PASS  (Verilog = Python, 0 error)");
        else                $display(" HASIL AKHIR: FAIL  (%0d error)", err_total);
        $display("==============================================");
        $stop;
    end
endmodule
