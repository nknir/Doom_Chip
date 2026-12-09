`timescale 1ns / 1ps

module tb_uart_receiver;
    localparam CPB = 32;
    reg clk = 0;
    always #5 clk = ~clk;
    reg rx = 1;
    wire [7:0] data;
    wire valid;
    reg previous_valid = 0;
    reg [7:0] last_byte;
    integer received_count = 0;
    integer i, before_count;

    uart_receiver #(.CLOCKS_PER_BIT(CPB)) dut (
        .clk(clk), .rx(rx), .data(data), .valid(valid)
    );

    always @(posedge clk) begin
        #1;
        if (valid) begin
            if (previous_valid) $fatal(1, "Valid lasted more than one clock");
            last_byte = data;
            received_count = received_count + 1;
        end
        previous_valid = valid;
    end

    task clocks;
        input integer number;
        begin repeat (number) @(negedge clk); end
    endtask

    task send_byte;
        input [7:0] value;
        input integer bit_clocks;
        input stop_bit;
        integer bit_number;
        begin
            rx = 0; clocks(bit_clocks);
            for (bit_number = 0; bit_number < 8; bit_number = bit_number + 1) begin
                rx = value[bit_number]; clocks(bit_clocks);
            end
            rx = stop_bit; clocks(bit_clocks);
            rx = 1;
        end
    endtask

    initial begin
        clocks(4);
        rx = 0; clocks(3); rx = 1; clocks(2 * CPB);
        if (received_count != 0) $fatal(1, "False start was accepted");

        // Test every byte, with only one stop bit between frames.
        for (i = 0; i < 256; i = i + 1) begin
            send_byte(i, CPB, 1);
            if (received_count != i + 1 || last_byte !== i[7:0])
                $fatal(1, "RX failed for byte %h", i[7:0]);
        end
        send_byte(8'hA5, CPB - 1, 1);
        if (received_count != 257 || last_byte !== 8'hA5)
            $fatal(1, "Faster sender was not decoded");
        send_byte(8'h5A, CPB + 1, 1);
        if (received_count != 258 || last_byte !== 8'h5A)
            $fatal(1, "Slower sender was not decoded");

        before_count = received_count;
        send_byte(8'hA2, CPB, 0);
        clocks(2 * CPB);
        if (received_count != before_count) $fatal(1, "Bad stop bit was accepted");
        send_byte(8'hA4, CPB, 1);
        if (received_count != before_count + 1 || last_byte !== 8'hA4)
            $fatal(1, "Receiver did not recover after a bad frame");
        $display("PASS: tb_uart_receiver - all 256 bytes, back-to-back, baud mismatch, noise");
        $finish;
    end

    initial begin
        #2000000;
        $fatal(1, "Receiver test timed out");
    end
endmodule
