`timescale 1ns / 1ps

// Repeatedly send one controls byte: start bit, 8 data bits, stop bit.
module uart_transmitter #(
    parameter CLOCKS_PER_BIT = 10417,
    parameter FRAME_CLOCKS = 1000000
) (
    input wire clk,
    input wire [7:0] data,
    output wire tx
);
    localparam IDLE_CLOCKS = FRAME_CLOCKS - 10 * CLOCKS_PER_BIT;
    reg [9:0] frame = 10'b1111111111;
    integer bits_left = 0;
    integer count = 0;

    assign tx = frame[0];

    always @(posedge clk) begin
        if (bits_left == 0) begin
            if (count == IDLE_CLOCKS - 1) begin
                frame <= {1'b1, data, 1'b0}; // Take one complete snapshot.
                bits_left <= 10;
                count <= 0;
            end else
                count <= count + 1;
        end else if (count == CLOCKS_PER_BIT - 1) begin
            frame <= {1'b1, frame[9:1]}; // Send the next bit, LSB first.
            bits_left <= bits_left - 1;
            count <= 0;
        end else
            count <= count + 1;
    end
endmodule
