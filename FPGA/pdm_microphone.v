`timescale 1ns / 1ps

// Read the on-board ADMP421 PDM microphone and turn its 1-bit stream into
// signed audio samples.
//
//   M_CLK  = 100 MHz / CLK_DIV           (2.5 MHz with the default 40)
//   PCM    = 4th-order CIC, decimate by 160 -> 15,625 samples per second
//   sample = PCM with the DC offset removed, about +/-160,000 at full scale
//
// M_LRSEL is held low, so the microphone's bit is read at the rising edge of
// M_CLK (Nexys 4 DDR / Nexys A7 reference manual, "Microphone").
module pdm_microphone #(
    parameter CLK_DIV = 40,   // must be even; 1.0-3.3 MHz is allowed by the mic
    parameter DECIMATE = 160
) (
    input wire clk,
    input wire m_data,
    output reg m_clk = 1'b0,
    output wire m_lrsel,
    output reg signed [19:0] sample = 20'sd0,
    output reg sample_valid = 1'b0
);
    assign m_lrsel = 1'b0;

    // ---- Microphone clock and bit capture --------------------------------
    integer div = CLK_DIV / 2;   // start in the low half of M_CLK
    (* ASYNC_REG = "TRUE" *) reg data_sync1 = 1'b0;
    (* ASYNC_REG = "TRUE" *) reg data_sync2 = 1'b0;
    reg bit_valid = 1'b0;
    reg pdm_bit = 1'b0;

    always @(posedge clk) begin
        data_sync1 <= m_data;
        data_sync2 <= data_sync1;
        bit_valid <= 1'b0;

        if (div == CLK_DIV - 1) div <= 0;
        else div <= div + 1;

        if (div == CLK_DIV - 1) m_clk <= 1'b1;      // rising edge
        if (div == CLK_DIV / 2 - 1) m_clk <= 1'b0;  // falling edge

        // data_sync2 now holds the bit that was on M_DATA at the rising edge.
        if (div == 1) begin
            pdm_bit <= data_sync2;
            bit_valid <= 1'b1;
        end
    end

    // ---- CIC decimator ----------------------------------------------------
    // Integrators run once per PDM bit. Arithmetic wraps modulo 2^32, which is
    // correct for a CIC as long as the output fits: 160^4 < 2^31.
    reg [31:0] int0 = 0, int1 = 0, int2 = 0, int3 = 0;
    reg [31:0] comb0 = 0, comb1 = 0, comb2 = 0, comb3 = 0;
    reg [31:0] diff0 = 0, diff1 = 0, diff2 = 0, diff3 = 0;
    integer bit_count = 0;
    reg [5:0] stage = 6'b0;          // one-hot: comb pipeline position

    // DC removal: dc = dc_acc / 256, a first-order high-pass near 10 Hz.
    reg signed [39:0] dc_acc = 40'sd160000 <<< 8;
    reg signed [22:0] centered = 0;
    wire signed [22:0] pcm = {2'b00, diff3[31:11]};  // 0..320,000, middle 160,000

    always @(posedge clk) begin
        sample_valid <= 1'b0;
        stage <= {stage[4:0], 1'b0};

        if (bit_valid) begin
            if (bit_count == DECIMATE - 1) begin
                bit_count <= 0;
                diff0 <= int3 - comb0;   // comb stage 1 (uses the value
                comb0 <= int3;           // before this bit is added)
                stage[0] <= 1'b1;
            end else
                bit_count <= bit_count + 1;
            int3 <= int3 + int2;
            int2 <= int2 + int1;
            int1 <= int1 + int0;
            int0 <= int0 + pdm_bit;
        end

        if (stage[0]) begin diff1 <= diff0 - comb1; comb1 <= diff0; end
        if (stage[1]) begin diff2 <= diff1 - comb2; comb2 <= diff1; end
        if (stage[2]) begin diff3 <= diff2 - comb3; comb3 <= diff2; end
        if (stage[3]) centered <= pcm - (dc_acc >>> 8);
        if (stage[4]) begin
            dc_acc <= dc_acc + centered;
            // Clamp to 20 bits; only the start-up transient can exceed it.
            if (centered > 23'sd524287) sample <= 20'sd524287;
            else if (centered < -23'sd524287) sample <= -20'sd524287;
            else sample <= centered[19:0];
            sample_valid <= 1'b1;
        end
    end
endmodule
