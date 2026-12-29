`timescale 1ns/1ps
// ============================================================
// Testbench self-checking untuk wrapper aksa_top_de1soc
// Menekan KEY[0] untuk citra 0-9, lalu membaca HEX0, HEX1, dan LEDR.
// Nilai harapan berasal dari golden model Python.
// ============================================================
module tb_top_de1soc;
    reg clk, rst_n; reg [3:0] key; reg [9:0] sw;
    wire [9:0] led; wire [6:0] h0, h1, h2, h3, h4, h5;
    integer i, t, errors, benar; reg [3:0] harap [0:9]; integer a, b;

    aksa_top_de1soc dut (.CLOCK_50(clk), .KEY({rst_n, key[2:0]}), .SW(sw), .LEDR(led),
                        .HEX0(h0), .HEX1(h1), .HEX2(h2), .HEX3(h3), .HEX4(h4), .HEX5(h5));
    initial clk = 1'b0;
    always #10 clk = ~clk;                       // 50 MHz

    function integer baca;                       // 7-segment ke angka
        input [6:0] s;
        case (s)
            7'h40: baca = 0; 7'h79: baca = 1; 7'h24: baca = 2; 7'h30: baca = 3; 7'h19: baca = 4;
            7'h12: baca = 5; 7'h02: baca = 6; 7'h78: baca = 7; 7'h00: baca = 8; 7'h10: baca = 9;
            default: baca = -1;
        endcase
    endfunction

    initial begin
        $dumpfile("tb_top.vcd"); $dumpvars(1, tb_top_de1soc);
        harap[0] = 4'd0;
        harap[1] = 4'd1;
        harap[2] = 4'd2;
        harap[3] = 4'd3;
        harap[4] = 4'd4;
        harap[5] = 4'd5;
        harap[6] = 4'd8;
        harap[7] = 4'd2;
        harap[8] = 4'd8;
        harap[9] = 4'd9;
        errors = 0; benar = 0; key = 4'hF; sw = 10'd0; rst_n = 1'b0;
        #205 rst_n = 1'b1; #200;
        if (h0 !== 7'h7F || led !== 10'd0) begin errors = errors + 1; $display("FAIL: keadaan awal"); end
        $display("Citra | HEX1 (label) | HEX0 (CNN) | LEDR9 | Waktu (us)");
        for (i = 0; i < 10; i = i + 1) begin
            sw = i; #200 key[0] = 1'b0; t = $time; #400 key[0] = 1'b1;
            if (!led[1]) begin errors = errors + 1; $display("FAIL: LEDR1 tidak menyala"); end
            while (!led[0] && $time - t < 2000000) @(negedge clk);
            a = baca(h1); b = baca(h0);
            if (!led[0] || b != harap[i] || a != i || baca(h5) != i || led[9] !== (b == a)) begin
                errors = errors + 1; $display("FAIL: citra %0d", i); end
            if (led[9]) benar = benar + 1;
            $display("  %0d   |      %0d       |     %0d      |   %b   | %0d", i, a, b, led[9], ($time - t) / 1000);
            #1000;
        end
        // tombol saat sedang menghitung harus diabaikan
        sw = 10'd3; #200 key[0] = 1'b0; #400 key[0] = 1'b1; #5000;
        sw = 10'd7; #200 key[0] = 1'b0; #400 key[0] = 1'b1;
        while (!led[0]) @(negedge clk);
        if (baca(h5) != 3 || baca(h0) != harap[3]) begin errors = errors + 1; $display("FAIL: tombol saat sibuk"); end
        $display("Sesuai label asli: %0d dari 10 citra", benar);
        if (errors == 0) $display("HASIL AKHIR WRAPPER: PASS"); else $display("HASIL AKHIR WRAPPER: FAIL (%0d error)", errors);
        $finish;
    end
endmodule
