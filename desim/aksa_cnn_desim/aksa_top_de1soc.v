// ============================================================
// Modul      : aksa_top_de1soc
// Deskripsi  : Wrapper FPGA untuk board Terasic DE1-SoC
//              (Cyclone V SoC 5CSEMA5F31C6) dan emulator DESim.
//              Core tidak diubah.
// Pemakaian  : pilih citra 0-9 dengan SW[3:0], tekan KEY[0].
//              KEY[3] = reset.
//              HEX0 = hasil CNN, HEX1 = label asli, HEX5 = nomor citra
//              LEDR[0] = hasil siap, LEDR[1] = sedang menghitung,
//              LEDR[9] = hasil sama dengan label asli
// ============================================================
module aksa_top_de1soc (
    input  wire       CLOCK_50,
    input  wire [3:0] KEY,        // aktif rendah
    input  wire [9:0] SW,
    output wire [9:0] LEDR,
    output wire [6:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5
);
    // Reset dari KEY[3]: aktif seketika, dilepas sinkron dengan clock.
    // Nilai awal 0 membuat rangkaian langsung ter-reset saat dinyalakan.
    wire      reset_n = KEY[3];
    reg [1:0] rst_ff  = 2'b00;
    always @(posedge CLOCK_50 or negedge reset_n)
        if (!reset_n) rst_ff <= 2'b00;
        else          rst_ff <= {rst_ff[0], 1'b1};
    wire rst_n = rst_ff[1];

    // Sinkronisasi tombol dan sakelar
    reg [2:0] key_ff;
    reg [3:0] sw_a, sw_b;
    always @(posedge CLOCK_50 or negedge rst_n)
        if (!rst_n) begin
            key_ff <= 3'b111; sw_a <= 4'd0; sw_b <= 4'd0;
        end else begin
            key_ff <= {key_ff[1:0], KEY[0]};
            sw_a   <= SW[3:0];
            sw_b   <= sw_a;
        end
    wire tekan = key_ff[2] && !key_ff[1];

    // Pengirim piksel ke core
    reg        kirim, ada_hasil;
    reg  [5:0] n;
    reg  [3:0] nomor;
    wire       px_ready, digit_valid;
    wire [7:0] px_data;
    wire [3:0] digit, label;

    always @(posedge CLOCK_50 or negedge rst_n)
        if (!rst_n) begin
            kirim <= 1'b0; n <= 6'd0; nomor <= 4'd0; ada_hasil <= 1'b0;
        end else if (!kirim) begin
            if (tekan && px_ready) begin
                kirim     <= 1'b1;
                n         <= 6'd0;
                nomor     <= (sw_b > 4'd9) ? 4'd0 : sw_b;
                ada_hasil <= 1'b1;
            end
        end else if (px_ready) begin
            n <= n + 6'd1;
            if (n == 6'd63) kirim <= 1'b0;
        end

    aksa_citra_demo u_citra (.nomor(nomor), .alamat(n), .piksel(px_data), .label(label));

    aksa_cnn_meteran u_core (
        .clk(CLOCK_50), .rst_n(rst_n),
        .px_valid(kirim), .px_data(px_data), .px_ready(px_ready),
        .digit(digit), .digit_valid(digit_valid)
    );

    // Penampil
    wire siap = digit_valid && ada_hasil;
    assign LEDR = {siap && (digit == label), 7'b0, kirim || !px_ready, siap};
    assign HEX0 = siap      ? seg7(digit) : 7'h7F;
    assign HEX1 = ada_hasil ? seg7(label) : 7'h7F;
    assign HEX2 = 7'h7F;
    assign HEX3 = 7'h7F;
    assign HEX4 = 7'h7F;
    assign HEX5 = ada_hasil ? seg7(nomor) : 7'h7F;

    function [6:0] seg7;          // aktif rendah, urutan gfedcba
        input [3:0] x;
        case (x)
            4'd0: seg7 = 7'h40;  4'd1: seg7 = 7'h79;
            4'd2: seg7 = 7'h24;  4'd3: seg7 = 7'h30;
            4'd4: seg7 = 7'h19;  4'd5: seg7 = 7'h12;
            4'd6: seg7 = 7'h02;  4'd7: seg7 = 7'h78;
            4'd8: seg7 = 7'h00;  4'd9: seg7 = 7'h10;
            default: seg7 = 7'h7F;
        endcase
    endfunction
endmodule
