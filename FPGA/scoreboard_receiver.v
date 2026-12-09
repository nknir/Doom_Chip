`timescale 1ns / 1ps

// PC-to-FPGA: C1/C2/C4 selects a game, then four packed BCD bytes
// (most significant first). C0 clears the display.
module scoreboard_receiver #(
    parameter REFRESH_TIMEOUT_CLOCKS = 100000000
) (
    input wire clk,
    input wire [2:0] selected_game,
    input wire rx_valid,
    input wire [7:0] rx_byte,
    output reg [31:0] digits = 0,
    output wire visible
);
    reg [2:0] pending_game = 0, display_game = 0;
    reg [1:0] byte_index = 0;
    reg [23:0] partial_digits = 0;
    integer refresh_timeout = 0;
    wire valid_bcd = rx_byte[7:4] <= 9 && rx_byte[3:0] <= 9;

    assign visible = (display_game != 0) &&
                     (display_game == selected_game) && (refresh_timeout != 0);

    always @(posedge clk) begin
        if (refresh_timeout != 0)
            refresh_timeout <= refresh_timeout - 1;
        if (display_game != selected_game)
            display_game <= 0;

        if (rx_valid) begin
            case (rx_byte)
                8'hC0: begin
                    pending_game <= 0;
                    display_game <= 0;
                    refresh_timeout <= 0;
                end
                8'hC1, 8'hC2, 8'hC4: begin
                    pending_game <= rx_byte[2:0];
                    byte_index <= 0;
                end
                default: begin
                    if (!valid_bcd) begin
                        pending_game <= 0;
                    end else if (pending_game != 0) begin
                        partial_digits <= {partial_digits[15:0], rx_byte};
                        if (byte_index == 3) begin
                            if (pending_game == selected_game) begin
                                digits <= {partial_digits, rx_byte};
                                display_game <= pending_game;
                                refresh_timeout <= REFRESH_TIMEOUT_CLOCKS;
                            end
                            pending_game <= 0;
                        end else
                            byte_index <= byte_index + 1;
                    end
                end
            endcase
        end
    end
endmodule
