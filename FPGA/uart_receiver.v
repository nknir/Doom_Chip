`timescale 1ns / 1ps

// Receive a PC reply. "valid" is high for one clock after a good stop bit.
module uart_receiver #(
    parameter CLOCKS_PER_BIT = 10417
) (
    input wire clk,
    input wire rx,
    output reg [7:0] data = 8'b0,
    output reg valid = 1'b0
);
    localparam IDLE = 0, START = 1, DATA = 2, STOP = 3;
    reg [1:0] state = IDLE;
    (* ASYNC_REG = "TRUE" *) reg sync1 = 1'b1;
    (* ASYNC_REG = "TRUE" *) reg sync2 = 1'b1;
    integer count = 0;
    integer bit_number = 0;

    always @(posedge clk) begin
        sync1 <= rx;
        sync2 <= sync1;
        valid <= 0;

        case (state)
            IDLE: begin
                count <= 0;
                if (sync2 == 0)
                    state <= START;
            end
            START: begin
                if (count == CLOCKS_PER_BIT / 2 - 1) begin
                    count <= 0;
                    if (sync2 == 0) begin
                        bit_number <= 0;
                        state <= DATA;
                    end else
                        state <= IDLE; // A short low pulse was noise.
                end else
                    count <= count + 1;
            end
            DATA: begin
                if (count == CLOCKS_PER_BIT - 1) begin
                    data[bit_number] <= sync2;
                    count <= 0;
                    if (bit_number == 7)
                        state <= STOP;
                    else
                        bit_number <= bit_number + 1;
                end else
                    count <= count + 1;
            end
            STOP: begin
                if (count == CLOCKS_PER_BIT - 1) begin
                    valid <= sync2; // Only a high stop bit is valid.
                    count <= 0;
                    state <= IDLE;
                end else
                    count <= count + 1;
            end
            default: state <= IDLE;
        endcase
    end
endmodule
