`timescale 1ns / 1ps

module tb_input_filter;
    localparam WAIT_CLOCKS = 8;
    reg clk = 0;
    always #5 clk = ~clk;
    reg [7:0] raw = 0;
    wire [7:0] clean;
    integer i;

    input_filter #(.DEBOUNCE_CLOCKS(WAIT_CLOCKS)) dut (
        .clk(clk), .raw(raw), .clean(clean)
    );

    task clocks;
        input integer number;
        begin repeat (number) @(negedge clk); end
    endtask

    initial begin
        clocks(2);
        if (clean !== 0) $fatal(1, "Inputs must start at zero");

        // Short bounce: do not report a press.
        raw = 8'h01;
        clocks(3);
        raw = 0;
        clocks(WAIT_CLOCKS + 4);
        if (clean !== 0) $fatal(1, "Short bounce was accepted");

        // Two synchronization clocks, then the debounce interval.
        raw = 8'hA5;
        clocks(WAIT_CLOCKS + 1);
        if (clean !== 0) $fatal(1, "Inputs changed too early");
        clocks(1);
        if (clean !== 8'hA5) $fatal(1, "Stable inputs were not accepted");
        raw = 0;
        clocks(WAIT_CLOCKS + 3);
        if (clean !== 0) $fatal(1, "Release was not accepted");

        // A bouncing bit must not delay another stable bit.
        raw[0] = 1;
        for (i = 0; i < WAIT_CLOCKS + 6; i = i + 1) begin
            raw[1] = !raw[1];
            clocks(1);
        end
        if (clean[0] !== 1 || clean[1] !== 0)
            $fatal(1, "Inputs were not filtered independently");
        raw = 0;
        clocks(WAIT_CLOCKS + 3);

        // Check all eight inputs and their releases.
        for (i = 0; i < 8; i = i + 1) begin
            raw = 1 << i;
            clocks(WAIT_CLOCKS + 3);
            if (clean !== raw) $fatal(1, "Input bit %0d failed", i);
            raw = 0;
            clocks(WAIT_CLOCKS + 3);
            if (clean !== 0) $fatal(1, "Release of bit %0d failed", i);
        end
        $display("PASS: tb_input_filter - bounce, timing, independent inputs, all 8 bits");
        $finish;
    end

    initial begin
        #100000;
        $fatal(1, "Input-filter test timed out");
    end
endmodule
