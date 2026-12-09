`timescale 1ns / 1ps

// Synchronize and debounce all eight switches/buttons independently.
module input_filter #(
    parameter DEBOUNCE_CLOCKS = 500000
) (
    input wire clk,
    input wire [7:0] raw,
    output reg [7:0] clean = 8'b0
);
    (* ASYNC_REG = "TRUE" *) reg [7:0] sync1 = 8'b0;
    (* ASYNC_REG = "TRUE" *) reg [7:0] sync2 = 8'b0;
    integer count [0:7];
    integer i;

    initial begin
        for (i = 0; i < 8; i = i + 1)
            count[i] = 0;
    end

    always @(posedge clk) begin
        sync1 <= raw;   // First flip-flop takes the asynchronous input.
        sync2 <= sync1; // Second flip-flop brings it into the clock domain.

        for (i = 0; i < 8; i = i + 1) begin
            if (sync2[i] == clean[i])
                count[i] <= 0;
            else if (count[i] == DEBOUNCE_CLOCKS - 1) begin
                clean[i] <= sync2[i];
                count[i] <= 0;
            end else
                count[i] <= count[i] + 1;
        end
    end
endmodule
