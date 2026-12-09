`timescale 1ns / 1ps

module tb_noise_jump_detector;
    reg clk = 0;
    always #5 clk = ~clk;

    reg enabled = 0, boost = 0, sample_valid = 0;
    reg signed [19:0] sample = 0;
    wire jump, active;
    wire [25:0] level;
    integer jump_count = 0;

    noise_jump_detector #(
        .WARMUP_SAMPLES(32), .QUIET_SAMPLES(8), .COOLDOWN_SAMPLES(16)
    ) dut (
        .clk(clk), .enabled(enabled), .boost(boost),
        .sample_valid(sample_valid), .sample(sample),
        .jump(jump), .active(active), .level(level)
    );

    task send_samples;
        input signed [19:0] amplitude;
        input integer count;
        begin
            repeat (count) begin
                @(negedge clk);
                sample = amplitude;
                sample_valid = 1;
                @(posedge clk);
                #1;
                if (jump) jump_count = jump_count + 1;
            end
        end
    endtask

    initial begin
        send_samples(0, 300);
        send_samples(20'sd3000, 128);
        if (jump_count != 0) $fatal(1, "Unselected game received a jump");

        send_samples(0, 3200);
        enabled = 1;
        send_samples(20'sd18, 200);
        if (jump_count != 0) $fatal(1, "Quiet sound triggered at normal sensitivity");
        boost = 1;
        send_samples(20'sd18, 500);
        if (jump_count != 1 || !active) $fatal(1, "Boost did not trigger exactly once");

        send_samples(0, 600);
        if (active) $fatal(1, "Detector did not rearm in quiet");
        boost = 0;
        send_samples(-20'sd3000, 300);
        if (jump_count != 2) $fatal(1, "Loud sound did not trigger exactly once");
        send_samples(0, 600);
        send_samples(20'sd3000, 30);
        if (jump_count != 3) $fatal(1, "Next sound did not trigger");
        $display("PASS: game gating, SW15 sensitivity, quiet rearm and one jump per sound");
        $finish;
    end
endmodule

