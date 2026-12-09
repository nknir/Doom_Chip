`timescale 1ns / 1ps

module tb_uart_transmitter #(
    parameter CPB = 16,
    parameter FRAME = 12 * CPB
);
    reg clk = 0;
    always #5 clk = ~clk;
    reg [7:0] data = 8'h96;
    wire tx;
    reg [7:0] received;
    time frame_start, previous_start;
    integer i;

    uart_transmitter #(.CLOCKS_PER_BIT(CPB), .FRAME_CLOCKS(FRAME)) dut (
        .clk(clk), .data(data), .tx(tx)
    );

    task read_frame;
        output [7:0] value;
        integer bit_number;
        begin
            @(negedge tx);
            frame_start = $time;
            repeat (CPB / 2) @(negedge clk);
            if (tx !== 0) $fatal(1, "Missing start bit");
            for (bit_number = 0; bit_number < 8; bit_number = bit_number + 1) begin
                repeat (CPB) @(negedge clk);
                value[bit_number] = tx;
            end
            repeat (CPB) @(negedge clk);
            if (tx !== 1) $fatal(1, "Missing stop bit");
        end
    endtask

    task expect_next;
        input [7:0] expected;
        begin
            previous_start = frame_start;
            read_frame(received);
            if (received !== expected)
                $fatal(1, "TX expected %h, received %h", expected, received);
            if (frame_start - previous_start != FRAME * 10)
                $fatal(1, "Wrong packet interval");
        end
    endtask

    initial begin
        repeat (2) @(negedge clk);
        if (tx !== 1) $fatal(1, "UART must idle high");
        // Mid-packet input changes must not corrupt a latched snapshot.
        fork
            read_frame(received);
            begin
                @(negedge tx);
                repeat (3 * CPB) @(negedge clk);
                data = 8'h3C;
            end
        join
        if (received !== 8'h96) $fatal(1, "Snapshot changed during transmission");
        expect_next(8'h3C);
        data = 0; expect_next(8'h00);
        data = 8'hFF; expect_next(8'hFF);
        data = 8'h55; expect_next(8'h55);
        data = 8'hAA; expect_next(8'hAA);
        for (i = 0; i < 8; i = i + 1) begin
            data = 1 << i;
            expect_next(data);
        end
        $display("PASS: tb_uart_transmitter - framing, bit order, snapshots, packet interval");
        $finish;
    end

    initial begin
        #(FRAME * 10 * 20);
        $fatal(1, "Transmitter test timed out");
    end
endmodule
