`timescale 1ns / 1ps

// Feed a recorded PDM bit stream into pdm_microphone and compare every output
// sample with the reference model (test_vectors/pdm_expected.txt).
// The microphone clock is sped up (CLK_DIV = 4) only to make the simulation
// faster; the filter works per PDM bit, so the samples are identical.
module tb_pdm_microphone;
    reg clk = 0;
    always #5 clk = ~clk;
    reg m_data = 0;
    wire m_clk, m_lrsel;
    wire signed [19:0] sample;
    wire sample_valid;
    integer bits, expected, status, value, count = 0, errors = 0;

    pdm_microphone #(.CLK_DIV(4)) dut (
        .clk(clk), .m_data(m_data), .m_clk(m_clk), .m_lrsel(m_lrsel),
        .sample(sample), .sample_valid(sample_valid)
    );

    initial begin
        bits = $fopen("test_vectors/pdm_bits.txt", "r");
        expected = $fopen("test_vectors/pdm_expected.txt", "r");
        if (bits == 0 || expected == 0) $fatal(1, "Run from the project folder; test_vectors missing");
        value = $fgetc(bits);
        m_data = value == "1";
    end

    // Like the real microphone, change DATA after the falling edge of M_CLK.
    always @(negedge m_clk) begin
        value = $fgetc(bits);
        if (value == -1) begin
            if (count < 1000) $fatal(1, "Too few samples compared (%0d)", count);
            if (errors != 0) $fatal(1, "%0d sample mismatches", errors);
            if (m_lrsel !== 1'b0) $fatal(1, "M_LRSEL must be low");
            $display("PASS: tb_pdm_microphone - %0d samples match the reference model", count);
            $finish;
        end
        #2 m_data = value == "1";
    end

    always @(posedge clk) begin
        if (sample_valid) begin
            status = $fscanf(expected, "%d\n", value);
            if (status != 1) $fatal(1, "Expected file ended early");
            if (sample !== value) begin
                errors = errors + 1;
                if (errors < 10) $display("Sample %0d: got %0d, expected %0d", count, sample, value);
            end
            count = count + 1;
        end
    end
endmodule
