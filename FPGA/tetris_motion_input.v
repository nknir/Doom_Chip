`timescale 1ns / 1ps

// Translate the accelerometer into the existing Tetris UART button bits.
module tetris_motion_input #(
    parameter LEFT_RIGHT_INVERT = 0,
    parameter PITCH_INVERT = 0,
    parameter ACCEL_HALF_PERIOD = 50,
    parameter ACCEL_INTERVAL = 1000000,
    parameter CALIBRATION_SAMPLES = 32
) (
    input wire clk,
    input wire tetris_selected,
    input wire accel_miso,
    output wire accel_mosi,
    output wire accel_sclk,
    output wire accel_cs_n,
    output wire [7:0] buttons,
    output wire [7:0] diagnostic_leds
);
    wire signed [11:0] sample_x, sample_y;
    wire sample_valid, sensor_present, gravity_seen, calibrated;
    adxl362_spi #(
        .HALF_PERIOD_CLOCKS(ACCEL_HALF_PERIOD),
        .SAMPLE_INTERVAL_CLOCKS(ACCEL_INTERVAL)
    ) accelerometer (
        .clk(clk), .miso(accel_miso), .mosi(accel_mosi), .sclk(accel_sclk),
        .cs_n(accel_cs_n), .sample_x(sample_x), .sample_y(sample_y),
        .sample_valid(sample_valid), .sensor_present(sensor_present),
        .gravity_seen(gravity_seen)
    );

    wire left, right, rotate, drop;
    tilt_controls #(
        .CALIBRATION_SAMPLES(CALIBRATION_SAMPLES),
        .LEFT_RIGHT_INVERT(LEFT_RIGHT_INVERT), .PITCH_INVERT(PITCH_INVERT)
    ) gestures (
        .clk(clk), .enable(tetris_selected && gravity_seen), .sample_valid(sample_valid),
        .sample_x(sample_x), .sample_y(sample_y),
        .left(left), .right(right), .rotate(rotate), .drop(drop), .calibrated(calibrated)
    );

    // Center = hard drop, Up = rotate. Leave Down and game selection to the top.
    assign buttons = tetris_selected ? {drop, right, left, 1'b0, rotate, 3'b000} : 8'b0;
    // LED10..3: drop, rotate, right, left, calibrated, gravity, ID, enable.
    assign diagnostic_leds = {
        drop, rotate, right, left, calibrated, gravity_seen, sensor_present, tetris_selected
    };
endmodule
