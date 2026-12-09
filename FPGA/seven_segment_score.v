`timescale 1ns / 1ps

// Nexys display: AN[0] is on the right. Both outputs are active low.
module seven_segment_score #(
    parameter SCAN_CLOCKS = 100000  // 1 ms per digit, 125 Hz display refresh
) (
    input wire clk,
    input wire visible,
    input wire [31:0] digits,
    output reg [7:0] anodes,
    output reg [6:0] segments
);
    localparam COUNTER_BITS = SCAN_CLOCKS > 1 ? $clog2(SCAN_CLOCKS) : 1;
    reg [COUNTER_BITS-1:0] scan_count = 0;
    reg [2:0] position = 0;
    reg [3:0] digit;
    reg show_digit;

    always @(posedge clk) begin
        if (scan_count == SCAN_CLOCKS - 1) begin
            scan_count <= 0;
            position <= position + 1;
        end else
            scan_count <= scan_count + 1;
    end

    always @* begin
        digit = digits[4 * position +: 4];
        // Include all higher digits to preserve zeros inside the number.
        show_digit = (position == 0) || ((digits >> (4 * position)) != 0);

        anodes = 8'hFF;
        segments = 7'b1111111;
        if (visible && show_digit && (scan_count != 0 || SCAN_CLOCKS == 1)) begin
            anodes = ~(8'b00000001 << position);
            case (digit)               // Order: A B C D E F G
                0: segments = 7'b0000001;
                1: segments = 7'b1001111;
                2: segments = 7'b0010010;
                3: segments = 7'b0000110;
                4: segments = 7'b1001100;
                5: segments = 7'b0100100;
                6: segments = 7'b0100000;
                7: segments = 7'b0001111;
                8: segments = 7'b0000000;
                9: segments = 7'b0000100;
                default: segments = 7'b1111111;
            endcase
        end
    end
endmodule
