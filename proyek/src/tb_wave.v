`timescale 1ns/1ps
// Testbench ringkas untuk waveform: satu foto penuh, jeda, lalu tiga piksel foto berikutnya
// (menunjukkan digit_valid turun saat piksel baru diterima). Hasil: tb_wave.vcd (GTKWave).
module tb_wave;
    reg        clk, rst_n, px_valid;
    reg  [7:0] px_data;
    wire       px_ready, digit_valid;
    wire [3:0] digit;
    integer p, errors;

    aksa_cnn_meteran dut (.clk(clk), .rst_n(rst_n), .px_valid(px_valid), .px_data(px_data),
                          .px_ready(px_ready), .digit(digit), .digit_valid(digit_valid));
    aksa_vektor_uji vek ();

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        $dumpfile("tb_wave.vcd");
        $dumpvars(0, clk, rst_n, px_valid, px_data, px_ready, digit, digit_valid);
        $dumpvars(0, dut.state, dut.ch);
        errors = 0; px_valid = 1'b0; px_data = 8'd0; rst_n = 1'b0;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        repeat (2) @(negedge clk);
        for (p = 0; p < 64; p = p + 1) begin
            px_valid = 1'b1; px_data = vek.gambar[0][8*p +: 8];
            @(negedge clk);
        end
        px_valid = 1'b0;
        while (!digit_valid) @(negedge clk);
        if (digit === vek.tebak[0] && dut.skor === vek.skor[0])
            $display("foto 0: digit=%0d golden=%0d  PASS", digit, vek.tebak[0]);
        else begin $display("foto 0: digit=%0d golden=%0d  FAIL", digit, vek.tebak[0]); errors = 1; end
        repeat (20) @(negedge clk);
        for (p = 0; p < 3; p = p + 1) begin      // piksel foto berikutnya
            px_valid = 1'b1; px_data = vek.gambar[1][8*p +: 8];
            @(negedge clk);
        end
        px_valid = 1'b0;
        repeat (10) @(negedge clk);
        if (errors == 0) $display("*** WAVE TB PASSED ***"); else $display("*** WAVE TB FAILED ***");
        $finish;
    end
endmodule
