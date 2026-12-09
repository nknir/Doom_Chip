`timescale 1ns / 1ps

module tb_scoreboard;
    reg clk = 0;
    always #5 clk = ~clk;
    reg [2:0] game = 0;
    reg valid = 0;
    reg [7:0] value = 0;
    wire [31:0] digits;
    wire visible;
    wire [7:0] an;
    wire [6:0] seg;

    scoreboard_receiver #(.REFRESH_TIMEOUT_CLOCKS(160)) receiver (
        .clk(clk), .selected_game(game), .rx_valid(valid), .rx_byte(value),
        .digits(digits), .visible(visible)
    );
    seven_segment_score #(.SCAN_CLOCKS(2)) display (
        .clk(clk), .visible(visible), .digits(digits), .anodes(an), .segments(seg)
    );

    task receive;
        input [7:0] next;
        begin
            @(negedge clk);
            valid = 1;
            value = next;
            @(negedge clk);
            valid = 0;
        end
    endtask

    task packet;
        input [7:0] header;
        input [31:0] payload;
        begin
            receive(header);
            receive(payload[31:24]);
            receive(payload[23:16]);
            receive(payload[15:8]);
            receive(payload[7:0]);
        end
    endtask

    integer i;
    integer active_slots;
    initial begin
        #1;
        if (visible !== 0 || an !== 8'hff) $fatal(1, "Menu must be blank");
        game = 1;
        receive(8'hC1);
        receive(0);
        receive(0);
        receive(1);
        if (visible !== 0) $fatal(1, "Partial frame was displayed");
        receive(0);
        if (!visible || digits !== 32'h00000100) $fatal(1, "Doom health");
        active_slots = 0;
        repeat (16) begin
            @(negedge clk);
            case (an)
                8'hfe, 8'hfd: begin
                    active_slots = active_slots + 1;
                    if (seg !== 7'b0000001) $fatal(1, "Bad zero segment code");
                end
                8'hfb: begin
                    active_slots = active_slots + 1;
                    if (seg !== 7'b1001111) $fatal(1, "Bad one segment code");
                end
                8'hff: ;
                default: $fatal(1, "Leading zeros were displayed");
            endcase
        end
        if (active_slots != 3) $fatal(1, "Doom scan missed a digit");

        game = 2;
        @(negedge clk);
        if (visible !== 0) $fatal(1, "Old game score still visible");
        packet(8'hC1, 32'h00000095);
        if (visible !== 0) $fatal(1, "Ignored game updated the display");
        packet(8'hC2, 32'h00000003);
        if (!visible || digits !== 32'h00000003) $fatal(1, "Geometry Dash attempts");
        packet(8'hC2, 32'h00000A11);
        if (!visible || digits !== 32'h00000003) $fatal(1, "Malformed packet accepted");
        receive(8'hA2);
        if (!visible || digits !== 32'h00000003) $fatal(1, "LED command affected display");

        game = 4;
        packet(8'hC4, 32'h12345678);
        if (!visible || digits !== 32'h12345678) $fatal(1, "Tetris eight digits");
        repeat (161) @(negedge clk);
        if (visible !== 0 || an !== 8'hff) $fatal(1, "Timeout did not blank the display");
        packet(8'hC4, 32'h00000000);
        active_slots = 0;
        repeat (16) begin
            @(negedge clk);
            if (an == 8'hfe && seg == 7'b0000001) active_slots = active_slots + 1;
            else if (an !== 8'hff) $fatal(1, "Zero has extra digits");
        end
        if (active_slots != 1) $fatal(1, "Zero was blank");
        receive(8'hC0);
        if (visible !== 0 || an !== 8'hff) $fatal(1, "Clear command failed");
        $display("PASS: all three games, packet validation, timeout, and seven-segment scan");
        $finish;
    end
endmodule
