`timescale 1ns / 1ps

// Retro arcade: debounced buttons, Geometry Dash sound jumps, and Tetris tilt.
// Each input source contributes its button bits to the same UART byte.

module arcade_switches #(
    parameter CLOCKS_PER_BIT = 10417,     // 100 MHz / 9600 baud
    parameter FRAME_CLOCKS = 500000,      // Send controls every 5 ms
    parameter DEBOUNCE_CLOCKS = 500000,   // Ignore input bounce for 5 ms
    parameter SOUND_HOLD_CLOCKS = 10000000, // Hold UP for 100 ms per sound jump
    parameter MIC_CLK_DIV = 40,           // 100 MHz / 40 = 2.5 MHz microphone clock
    parameter LEFT_RIGHT_INVERT = 1,
    parameter PITCH_INVERT = 1,
    parameter ACCEL_HALF_PERIOD = 50,
    parameter ACCEL_INTERVAL = 1000000,
    parameter TILT_CALIBRATION_SAMPLES = 32
) (
    input wire CLK100MHZ,
    input wire [2:0] SW,
    input wire SW15,
    input wire BTNU, BTND, BTNL, BTNR, BTNC,
    input wire uart_rx,
    output wire uart_tx,
    output wire M_CLK,
    input wire M_DATA,
    output wire M_LRSEL,
    input wire ACL_MISO,
    output wire ACL_MOSI, ACL_SCLK, ACL_CSN,
    output wire [15:0] LED,
    output wire CA, CB, CC, CD, CE, CF, CG, DP,
    output wire [7:0] AN
);
    (* MARK_DEBUG = "TRUE" *) wire [7:0] filtered;
    (* MARK_DEBUG = "TRUE" *) wire [7:0] controls;
    wire [7:0] received_byte;
    wire received_valid;
    reg [2:0] completed = 3'b000;

    // Bits 7..0: center, right, left, down, up, SW2, SW1, SW0.
    input_filter #(.DEBOUNCE_CLOCKS(DEBOUNCE_CLOCKS)) controls_filter (
        .clk(CLK100MHZ),
        .raw({BTNC, BTNR, BTNL, BTND, BTNU, SW}),
        .clean(filtered)
    );

    // Synchronize the sensitivity boost switch.
    (* ASYNC_REG = "TRUE" *) reg boost_sync = 0;
    (* ASYNC_REG = "TRUE" *) reg boost = 0;
    always @(posedge CLK100MHZ) begin
        boost_sync <= SW15;
        boost <= boost_sync;
    end

    // Match the selection priority in the existing Python arcade.
    wire dash_selected = !filtered[0] && filtered[1];
    wire tetris_selected = filtered[2:0] == 3'b100;
    (* MARK_DEBUG = "TRUE" *) wire sound_enabled = dash_selected;

    // ---- Microphone and sound detector ---------------------------------
    wire signed [19:0] mic_sample;
    wire mic_sample_valid;
    (* MARK_DEBUG = "TRUE" *) wire sound_pulse, hearing;
    (* MARK_DEBUG = "TRUE" *) wire [25:0] mic_level;

    pdm_microphone #(.CLK_DIV(MIC_CLK_DIV)) microphone (
        .clk(CLK100MHZ), .m_data(M_DATA), .m_clk(M_CLK), .m_lrsel(M_LRSEL),
        .sample(mic_sample), .sample_valid(mic_sample_valid)
    );

    noise_jump_detector sound_detector (
        .clk(CLK100MHZ), .enabled(sound_enabled), .boost(boost),
        .sample_valid(mic_sample_valid), .sample(mic_sample),
        .jump(sound_pulse), .active(hearing), .level(mic_level)
    );

    // Stretch the one-clock pulse so several 5 ms UART packets carry it.
    integer sound_hold = 0;
    always @(posedge CLK100MHZ) begin
        if (!sound_enabled) sound_hold <= 0;
        else if (sound_pulse) sound_hold <= SOUND_HOLD_CLOCKS;
        else if (sound_hold != 0) sound_hold <= sound_hold - 1;
    end
    (* MARK_DEBUG = "TRUE" *) wire sound_jump = sound_hold != 0;

    // Tilt maps to directional buttons in Tetris without an extra enable switch.
    (* MARK_DEBUG = "TRUE" *) wire [7:0] tilt_buttons;
    (* MARK_DEBUG = "TRUE" *) wire [7:0] tilt_status;
    tetris_motion_input #(
        .LEFT_RIGHT_INVERT(LEFT_RIGHT_INVERT), .PITCH_INVERT(PITCH_INVERT),
        .ACCEL_HALF_PERIOD(ACCEL_HALF_PERIOD), .ACCEL_INTERVAL(ACCEL_INTERVAL),
        .CALIBRATION_SAMPLES(TILT_CALIBRATION_SAMPLES)
    ) motion_input (
        .clk(CLK100MHZ), .tetris_selected(tetris_selected),
        .accel_miso(ACL_MISO), .accel_mosi(ACL_MOSI),
        .accel_sclk(ACL_SCLK), .accel_cs_n(ACL_CSN),
        .buttons(tilt_buttons), .diagnostic_leds(tilt_status)
    );

    (* MARK_DEBUG = "TRUE" *) wire [7:0] sound_buttons =
        {4'b0000, sound_jump && sound_enabled, 3'b000};
    assign controls = filtered | sound_buttons | tilt_buttons;

    // ---- UART ---------------------------------------------------------
    uart_transmitter #(
        .CLOCKS_PER_BIT(CLOCKS_PER_BIT), .FRAME_CLOCKS(FRAME_CLOCKS)
    ) transmitter (
        .clk(CLK100MHZ), .data(controls), .tx(uart_tx)
    );

    uart_receiver #(.CLOCKS_PER_BIT(CLOCKS_PER_BIT)) receiver (
        .clk(CLK100MHZ), .rx(uart_rx),
        .data(received_byte), .valid(received_valid)
    );

    // The PC publishes numbers; the same UART receiver still handles LEDs.
    wire [2:0] scoreboard_game = filtered[0] ? 3'b001 :
        dash_selected ? 3'b010 : tetris_selected ? 3'b100 : 3'b000;
    wire [31:0] scoreboard_digits;
    wire scoreboard_visible;
    scoreboard_receiver scoreboard (
        .clk(CLK100MHZ), .selected_game(scoreboard_game),
        .rx_valid(received_valid), .rx_byte(received_byte),
        .digits(scoreboard_digits), .visible(scoreboard_visible)
    );
    seven_segment_score scoreboard_display (
        .clk(CLK100MHZ), .visible(scoreboard_visible), .digits(scoreboard_digits),
        .anodes(AN), .segments({CA, CB, CC, CD, CE, CF, CG})
    );
    assign DP = 1'b1;

    // Keep each completion LED on until the PC sends the clear command.
    always @(posedge CLK100MHZ) begin
        if (received_valid) begin
            case (received_byte)
                8'hA1: completed[0] <= 1'b1; // Doom finished
                8'hA2: completed[1] <= 1'b1; // Geometry Dash finished
                8'hA4: completed[2] <= 1'b1; // Tetris score reached
                8'hB0: completed <= 3'b000;  // F6: clear all progress
                default: ;                  // Ignore other bytes
            endcase
        end
    end

    assign LED[2:0] = completed;
    assign LED[3] = 1'b0;                // Gap between completion and sound.
    assign LED[4] = sound_jump && sound_enabled;
    assign LED[15:5] = 11'b0;
endmodule
