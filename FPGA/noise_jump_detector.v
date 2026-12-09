`timescale 1ns / 1ps

// Detect a new loud sound in the 15,625 Hz microphone samples.
module noise_jump_detector #(
    parameter WARMUP_SAMPLES = 7812,  // About 500 ms to learn the room noise
    parameter QUIET_SAMPLES = 782,    // About 50 ms of quiet to rearm
    parameter COOLDOWN_SAMPLES = 2344, // About 150 ms between jumps
    parameter ENVELOPE_SHIFT = 4,     // Average over about 1 ms
    parameter NORMAL_MIN_LEVEL = 20,
    parameter BOOST_MIN_LEVEL = 12
) (
    input wire clk,
    input wire enabled,
    input wire boost,
    input wire sample_valid,
    input wire signed [19:0] sample,
    output reg jump = 0,
    output reg active = 0,
    output wire [25:0] level
);
    localparam [39:0] MIN_FLOOR_ACC = 40'd65536; // Floor of 8 in Q13.

    reg [31:0] level_acc = 0;
    reg [39:0] floor_acc = MIN_FLOOR_ACC;
    integer warmup_count = 0;
    integer quiet_count = 0;
    integer cooldown = 0;

    wire [19:0] magnitude = sample[19] ? -sample : sample;
    assign level = level_acc >> ENVELOPE_SHIFT;
    wire [26:0] floor = floor_acc[39:13];
    wire [27:0] onset = {1'b0, floor} + (boost ? (floor >> 1) : floor);
    wire [27:0] min_onset = boost ? BOOST_MIN_LEVEL : NORMAL_MIN_LEVEL;
    wire [27:0] threshold = onset > min_onset ? onset : min_onset;
    // Rearm at a lower threshold so one clap or held noise yields one jump.
    wire [27:0] quiet_threshold = {1'b0, floor} + (floor >> 2);
    wire [39:0] floor_decrease = floor - {1'b0, level};

    always @(posedge clk) begin
        jump <= 0;
        if (sample_valid) begin
            level_acc <= level_acc + magnitude - level;

            // Follow a changing room gradually, with a faster fall in quiet.
            if (level >= floor)
                floor_acc <= floor_acc + {1'b0, level} - floor;
            else if (floor_acc - (floor_decrease << 4) < MIN_FLOOR_ACC)
                floor_acc <= MIN_FLOOR_ACC;
            else
                floor_acc <= floor_acc - (floor_decrease << 4);

            if (warmup_count < WARMUP_SAMPLES)
                warmup_count <= warmup_count + 1;

            if (!enabled || warmup_count < WARMUP_SAMPLES) begin
                active <= 0;
                quiet_count <= 0;
                cooldown <= 0;
            end else begin
                if (cooldown != 0)
                    cooldown <= cooldown - 1;
                if (active) begin
                    if (level <= quiet_threshold) begin
                        if (quiet_count == QUIET_SAMPLES - 1) begin
                            active <= 0;
                            quiet_count <= 0;
                        end else
                            quiet_count <= quiet_count + 1;
                    end else
                        quiet_count <= 0;
                end else if (cooldown == 0 && level >= threshold) begin
                    jump <= 1;
                    active <= 1;
                    cooldown <= COOLDOWN_SAMPLES;
                end
            end
        end
    end
endmodule
