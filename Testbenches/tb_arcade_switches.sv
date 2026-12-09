`timescale 1ns / 1ps

module tb_arcade_switches;
    localparam CPB = 16, FRAME = 12 * CPB, DEBOUNCE = 8;
    reg clk = 0;
    always #5 clk = ~clk;
    reg [2:0] SW = 0;
    reg SW15 = 0;
    reg BTNU = 0, BTND = 0, BTNL = 0, BTNR = 0, BTNC = 0;
    reg uart_rx = 1;
    wire uart_tx;
    wire [15:0] LED;
    wire M_CLK, M_LRSEL;
    reg M_DATA = 0;
    reg ACL_MISO = 0;
    wire ACL_MOSI, ACL_SCLK, ACL_CSN;
    reg [7:0] snapshot, last_packet;
    integer packet_count = 0;
    integer i;

    localparam HOLD = 4 * FRAME;
    arcade_switches #(
        .CLOCKS_PER_BIT(CPB), .FRAME_CLOCKS(FRAME), .DEBOUNCE_CLOCKS(DEBOUNCE),
        .SOUND_HOLD_CLOCKS(HOLD),
        .ACCEL_HALF_PERIOD(4), .ACCEL_INTERVAL(128), .TILT_CALIBRATION_SAMPLES(8)
    ) dut (
        .CLK100MHZ(clk), .SW(SW), .SW15(SW15), .BTNU(BTNU), .BTND(BTND),
        .BTNL(BTNL), .BTNR(BTNR), .BTNC(BTNC),
        .uart_rx(uart_rx), .uart_tx(uart_tx),
        .M_CLK(M_CLK), .M_DATA(M_DATA), .M_LRSEL(M_LRSEL), .LED(LED),
        .ACL_MISO(ACL_MISO), .ACL_MOSI(ACL_MOSI), .ACL_SCLK(ACL_SCLK), .ACL_CSN(ACL_CSN)
    );

    task automatic clocks;
        input integer number;
        begin repeat (number) @(negedge clk); end
    endtask

    // Decode TX continuously, just as the computer would.
    initial begin : monitor_tx
        integer bit_number;
        forever begin
            @(negedge uart_tx);
            clocks(CPB / 2);
            if (uart_tx !== 0) $fatal(1, "TX start bit failed");
            for (bit_number = 0; bit_number < 8; bit_number = bit_number + 1) begin
                clocks(CPB);
                snapshot[bit_number] = uart_tx;
            end
            clocks(CPB);
            if (uart_tx !== 1) $fatal(1, "TX stop bit failed");
            last_packet = snapshot;
            packet_count = packet_count + 1;
        end
    end

    task expect_controls;
        input [7:0] expected;
        integer target_packet;
        begin
            {BTNC, BTNR, BTNL, BTND, BTNU, SW[2:0]} = expected;
            clocks(DEBOUNCE + 3);
            target_packet = packet_count + 2;
            wait (packet_count >= target_packet);
            #1;
            if (last_packet !== expected)
                $fatal(1, "Controls expected %h, received %h", expected, last_packet);
        end
    endtask

    // Model the register interface and verify the SPI bytes sent by the FPGA.
    reg signed [11:0] sensor_x = 0, sensor_y = 0;
    localparam [11:0] SENSOR_Z = 12'd1000;
    wire [47:0] sensor_axes = {
        sensor_x[7:0], {4{sensor_x[11]}}, sensor_x[11:8],
        sensor_y[7:0], {4{sensor_y[11]}}, sensor_y[11:8],
        SENSOR_Z[7:0], 4'b0000, SENSOR_Z[11:8]
    };
    localparam [23:0] SENSOR_ID = 24'hAD1DF2;
    reg [63:0] spi_command = 0;
    integer spi_bits = 0, transactions = 0;

    always @(negedge ACL_CSN) begin
        spi_command = 0;
        spi_bits = 0;
        ACL_MISO = 0;
    end

    always @(posedge ACL_SCLK) begin
        if (ACL_CSN) $fatal(1, "SPI clocked without chip select");
        spi_command = {spi_command[62:0], ACL_MOSI};
        spi_bits = spi_bits + 1;
    end

    always @(negedge ACL_SCLK) begin
        if (!ACL_CSN && spi_bits >= 16) begin
            if (transactions == 1 && spi_bits < 40)
                ACL_MISO = SENSOR_ID[39 - spi_bits];
            else if (transactions >= 4 && spi_bits < 64)
                ACL_MISO = sensor_axes[63 - spi_bits];
        end
    end

    always @(posedge ACL_CSN) begin
        if (spi_bits != 0) begin
            case (transactions)
                0: if (spi_bits != 24 || spi_command[23:0] != 24'h0A1F52)
                    $fatal(1, "Wrong ADXL362 reset command");
                1: if (spi_bits != 40 || spi_command[39:24] != 16'h0B00)
                    $fatal(1, "Wrong ADXL362 ID read command");
                2: if (spi_bits != 24 || spi_command[23:0] != 24'h0A2C13)
                    $fatal(1, "Wrong ADXL362 filter setup");
                3: if (spi_bits != 24 || spi_command[23:0] != 24'h0A2D02)
                    $fatal(1, "Wrong ADXL362 measurement setup");
                default: if (spi_bits != 64 || spi_command[63:48] != 16'h0B0E)
                    $fatal(1, "Wrong ADXL362 axes read command");
            endcase
            transactions = transactions + 1;
        end
    end

    task expect_motion;
        input [7:0] expected;
        input [8*40-1:0] message;
        begin
            repeat (24) @(posedge dut.motion_input.sample_valid);
            expect_controls_now(expected, message);
        end
    endtask

    task send_reply;
        input [7:0] value;
        input stop_bit;
        integer bit_number;
        begin
            @(negedge clk);
            uart_rx = 0; clocks(CPB);
            for (bit_number = 0; bit_number < 8; bit_number = bit_number + 1) begin
                uart_rx = value[bit_number]; clocks(CPB);
            end
            uart_rx = stop_bit; clocks(CPB);
            uart_rx = 1; clocks(2 * CPB);
        end
    endtask

    // Pretend the detector heard "jump" (the audio path has its own tests).
    task sound_jump_pulse;
        begin
            @(negedge clk);
            force dut.sound_pulse = 1'b1;
            @(negedge clk);
            release dut.sound_pulse;
        end
    endtask

    // Check the next complete packets without changing any input.
    task expect_controls_now;
        input [7:0] expected;
        input [8*40-1:0] message;
        integer target_packet;
        begin
            target_packet = packet_count + 2;
            wait (packet_count >= target_packet);
            #1;
            if (last_packet !== expected)
                $fatal(1, "%0s: expected %h, received %h", message, expected, last_packet);
        end
    endtask

    initial begin
        clocks(2);
        if (LED[2:0] !== 0) $fatal(1, "LEDs must start off");
        expect_controls(8'h00);
        for (i = 0; i < 8; i = i + 1)
            expect_controls(1 << i);
        expect_controls(8'hFF);
        expect_controls(8'h07);
        expect_controls(8'h42); // SW1 and right together.

        send_reply(8'hA1, 1);
        if (LED[2:0] !== 3'b001) $fatal(1, "Doom LED failed");
        expect_controls(8'h04);
        if (LED[2:0] !== 3'b001) $fatal(1, "Switch changes erased progress");
        // Receive completion while sending new control packets.
        fork
            send_reply(8'hA2, 1);
            expect_controls(8'hE4);
        join
        if (LED[2:0] !== 3'b011) $fatal(1, "Full-duplex Geometry Dash completion failed");
        send_reply(8'hA4, 1);
        if (LED[2:0] !== 3'b111) $fatal(1, "LogicTris LED failed");
        send_reply(8'hA1, 1); // Duplicate: keep the same progress.
        send_reply(8'hA3, 1); // Unknown command: ignore it.
        send_reply(8'hFF, 1);
        send_reply(8'hB0, 0); // Bad stop bit: do not clear progress.
        if (LED[2:0] !== 3'b111) $fatal(1, "Invalid reply changed LEDs");
        send_reply(8'hB0, 1);
        if (LED[2:0] !== 3'b000) $fatal(1, "Clear-progress command failed");
        send_reply(8'hA4, 1);
        if (LED[2:0] !== 3'b100) $fatal(1, "Completion failed after clear");
        expect_controls(8'h00);
        if (LED[2:0] !== 3'b100) $fatal(1, "Leaving a game cleared its LED");

        // Geometry Dash automatically enables sound jumps.
        expect_controls(8'h02);
        if (!dut.sound_enabled || LED[4] !== 0 || LED[3] !== 0)
            $fatal(1, "Sound enable or LED idle state is wrong");
        sound_jump_pulse();
        expect_controls_now(8'h0A, "sound jump did not press UP");
        if (LED[4] !== 1'b1) $fatal(1, "Sound LED did not light");
        clocks(HOLD + 2 * FRAME);
        expect_controls_now(8'h02, "sound UP did not release");
        if (LED[4] !== 1'b0) $fatal(1, "Sound LED did not turn off");

        SW15 = 1;
        clocks(4);
        if (dut.boost !== 1) $fatal(1, "SW15 did not enable the sensitivity boost");
        expect_controls(8'h03);
        if (dut.sound_enabled || LED[4] !== 0) $fatal(1, "Sound enabled in Doom");
        sound_jump_pulse();
        expect_controls_now(8'h03, "sound jump leaked into Doom");
        clocks(HOLD + 2 * FRAME);
        SW15 = 0;

        // Check physical tilt directions after reversing both axes.
        expect_controls(8'h04);
        expect_motion(8'h04, "neutral");
        if (dut.tilt_status[3:0] !== 4'b1111) $fatal(1, "Tetris motion did not enable and calibrate");

        sensor_y = 12'sd600;
        expect_motion(8'h24, "left");
        if (dut.tilt_status[4] !== 1) $fatal(1, "Left status LED did not light");
        sensor_y = -12'sd600;
        expect_motion(8'h44, "right");
        if (dut.tilt_status[5] !== 1) $fatal(1, "Right status LED did not light");
        BTNU = 1;
        expect_controls_now(8'h4C, "tilt with a physical button");
        if (LED[15:5] !== 0 || LED[4:3] !== 0)
            $fatal(1, "Tilt or physical inputs lit spare LEDs");
        BTNU = 0;

        sensor_y = 0;
        sensor_x = -12'sd650;
        expect_motion(8'h0C, "rotate");
        sensor_x = 0;
        expect_motion(8'h04, "rotate rearm");
        sensor_x = 12'sd650;
        expect_motion(8'h84, "hard drop");
        sound_jump_pulse();
        expect_controls_now(8'h84, "sound blocked in Tetris");
        sensor_x = 0;
        expect_motion(8'h04, "drop rearm");

        sensor_y = -12'sd600;
        expect_motion(8'h44, "right before switching games");
        expect_controls(8'h06);          // SW1 wins even when SW2 remains on.
        sound_jump_pulse();
        expect_controls_now(8'h0E, "Geometry Dash sound with SW2 on");
        expect_controls(8'h07);          // SW0 wins over both game switches.
        expect_controls(8'h06);          // Stale sound pulse must be cleared.
        expect_controls(8'h00);
        if (LED[2:0] !== 3'b100) $fatal(1, "Integration tests changed completion LEDs");
        // Drive scoreboard bytes through the real UART receiver.
        expect_controls(8'h01);
        send_reply(8'hC1, 1);
        send_reply(8'h00, 1);
        send_reply(8'h00, 1);
        send_reply(8'h01, 1);
        send_reply(8'h00, 1);
        if (!dut.scoreboard_visible || dut.scoreboard_digits !== 32'h00000100)
            $fatal(1, "Scoreboard update did not get through UART");
        if (LED[2:0] !== 3'b100) $fatal(1, "Scoreboard changed completion LEDs");
        expect_controls(8'h02);
        if (dut.scoreboard_visible) $fatal(1, "Old game is still displayed");
        $display("PASS: physical buttons, UART, completion and sound LEDs, sound routing, ADXL362 SPI, four tilt gestures and game priority");
        $finish;
    end

    initial begin
        #10000000;
        $fatal(1, "Arcade test timed out");
    end
endmodule
