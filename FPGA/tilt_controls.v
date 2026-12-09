`timescale 1ns / 1ps

// Convert tilt from the neutral pose into ordinary arcade button bits.
module tilt_controls #(
    parameter CALIBRATION_SAMPLES = 32,
    parameter LEFT_RIGHT_INVERT = 0,
    parameter PITCH_INVERT = 0,
    parameter signed [14:0] MOVE_ON = 260,
    parameter signed [14:0] MOVE_OFF = 130,
    parameter signed [14:0] PITCH_ON = 350,
    parameter signed [14:0] PITCH_OFF = 150
) (
    input wire clk,
    input wire enable,
    input wire sample_valid,
    input wire signed [11:0] sample_x,
    input wire signed [11:0] sample_y,
    output reg left = 0,
    output reg right = 0,
    output reg rotate = 0,
    output reg drop = 0,
    output wire calibrated
);
    // Digilent mounts the sensor with X along board depth and Y across it.
    wire signed [14:0] x = sample_x;
    wire signed [14:0] y = sample_y;
    wire signed [14:0] horizontal = LEFT_RIGHT_INVERT ? -y : y;
    wire signed [14:0] pitch = PITCH_INVERT ? -x : x;

    reg signed [14:0] filtered_horizontal = 0, filtered_pitch = 0;
    reg signed [14:0] neutral_horizontal = 0, neutral_pitch = 0;
    integer calibration_count = 0;
    assign calibrated = enable && calibration_count >= CALIBRATION_SAMPLES;

    wire signed [14:0] next_horizontal =
        filtered_horizontal + ((horizontal - filtered_horizontal) >>> 2);
    wire signed [14:0] next_pitch =
        filtered_pitch + ((pitch - filtered_pitch) >>> 2);
    wire signed [14:0] side = next_horizontal - neutral_horizontal;
    wire signed [14:0] angle = next_pitch - neutral_pitch;

    always @(posedge clk) begin
        if (!enable) begin
            calibration_count <= 0;
            left <= 0;
            right <= 0;
            rotate <= 0;
            drop <= 0;
        end else if (sample_valid) begin
            filtered_horizontal <= next_horizontal;
            filtered_pitch <= next_pitch;
            if (calibration_count == 0) begin
                filtered_horizontal <= horizontal;
                filtered_pitch <= pitch;
                neutral_horizontal <= horizontal;
                neutral_pitch <= pitch;
                calibration_count <= 1;
            end else if (calibration_count < CALIBRATION_SAMPLES) begin
                neutral_horizontal <= next_horizontal;
                neutral_pitch <= next_pitch;
                calibration_count <= calibration_count + 1;
            end else begin
                // Separate engage and release thresholds keep the controls stable.
                left <= side <= -MOVE_ON || (left && side < -MOVE_OFF);
                right <= side >= MOVE_ON || (right && side > MOVE_OFF);

                // Python acts on the rising edge. Hold the bit until neutral.
                if (!rotate && !drop) begin
                    rotate <= angle >= PITCH_ON;
                    drop <= angle <= -PITCH_ON;
                end else if (angle > -PITCH_OFF && angle < PITCH_OFF) begin
                    rotate <= 0;
                    drop <= 0;
                end
            end
        end
    end
endmodule
