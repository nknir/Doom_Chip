`timescale 1ns / 1ps

// Start the ADXL362 from a known state, check its ID, and poll XYZ over SPI.
module adxl362_spi #(
    parameter HALF_PERIOD_CLOCKS = 50,
    parameter SAMPLE_INTERVAL_CLOCKS = 1000000
) (
    input wire clk,
    input wire miso,
    output reg mosi = 0,
    output reg sclk = 0,
    output reg cs_n = 1,
    output reg signed [11:0] sample_x = 0,
    output reg signed [11:0] sample_y = 0,
    output reg sample_valid = 0,
    output reg sensor_present = 0,
    output reg gravity_seen = 0
);
    localparam WAIT = 0, SHIFT = 1, FINISH = 2;
    localparam RESET_SENSOR = 0, READ_ID = 1, FILTER_SETUP = 2,
               ENTER_MEASUREMENT = 3, READ_AXES = 4;

    reg [1:0] state = WAIT;
    reg [2:0] operation = RESET_SENSOR;
    reg [63:0] outgoing = 0;
    reg [47:0] incoming = 0;
    reg [6:0] bits_left = 0;
    integer wait_count = SAMPLE_INTERVAL_CLOCKS;
    integer spi_count = 0;

    wire signed [11:0] received_x = {incoming[35:32], incoming[47:40]};
    wire signed [11:0] received_y = {incoming[19:16], incoming[31:24]};
    wire signed [11:0] received_z = {incoming[3:0], incoming[15:8]};
    wire sees_gravity =
        (received_x > 12'sd400 || received_x < -12'sd400) ||
        (received_y > 12'sd400 || received_y < -12'sd400) ||
        (received_z > 12'sd400 || received_z < -12'sd400);

    (* ASYNC_REG = "TRUE" *) reg miso_meta = 0, miso_sync = 0;
    always @(posedge clk) begin
        miso_meta <= miso;
        miso_sync <= miso_meta;
    end

    always @(posedge clk) begin
        sample_valid <= 0;
        case (state)
            WAIT: begin
                if (wait_count > 1) begin
                    wait_count <= wait_count - 1;
                end else begin
                    case (operation)
                        RESET_SENSOR: begin
                            outgoing <= 64'h0A_1F_52_00_00_00_00_00;
                            bits_left <= 24;
                        end
                        READ_ID: begin
                            // Read DEVID_AD, DEVID_MST, and PARTID.
                            outgoing <= 64'h0B_00_00_00_00_00_00_00;
                            bits_left <= 40;
                        end
                        FILTER_SETUP: begin
                            outgoing <= 64'h0A_2C_13_00_00_00_00_00;
                            bits_left <= 24;
                        end
                        ENTER_MEASUREMENT: begin
                            outgoing <= 64'h0A_2D_02_00_00_00_00_00;
                            bits_left <= 24;
                        end
                        READ_AXES: begin
                            // Read X, Y, and Z, low byte first for each axis.
                            outgoing <= 64'h0B_0E_00_00_00_00_00_00;
                            bits_left <= 64;
                        end
                        default: begin
                            operation <= RESET_SENSOR;
                            outgoing <= 64'h0A_1F_52_00_00_00_00_00;
                            bits_left <= 24;
                        end
                    endcase
                    incoming <= 0;
                    // Every command starts with a zero bit.
                    mosi <= 0;
                    cs_n <= 0;
                    state <= SHIFT;
                end
            end

            SHIFT: begin
                if (spi_count == HALF_PERIOD_CLOCKS - 1) begin
                    spi_count <= 0;
                    if (!sclk) begin
                        sclk <= 1;
                        incoming <= {incoming[46:0], miso_sync};
                    end else begin
                        sclk <= 0;
                        if (bits_left == 1) begin
                            state <= FINISH;
                        end else begin
                            bits_left <= bits_left - 1;
                            mosi <= outgoing[62];
                            outgoing <= {outgoing[62:0], 1'b0};
                        end
                    end
                end else begin
                    spi_count <= spi_count + 1;
                end
            end

            FINISH: begin
                if (spi_count == HALF_PERIOD_CLOCKS - 1) begin
                    spi_count <= 0;
                    cs_n <= 1;
                    wait_count <= SAMPLE_INTERVAL_CLOCKS;
                    case (operation)
                        RESET_SENSOR: operation <= READ_ID;
                        READ_ID: begin
                            sensor_present <= incoming[23:0] == 24'hAD_1D_F2;
                            if (incoming[23:0] == 24'hAD_1D_F2)
                                operation <= FILTER_SETUP;
                            else
                                operation <= RESET_SENSOR;
                        end
                        FILTER_SETUP: operation <= ENTER_MEASUREMENT;
                        ENTER_MEASUREMENT: begin
                            operation <= READ_AXES;
                            wait_count <= 4 * SAMPLE_INTERVAL_CLOCKS;
                        end
                        READ_AXES: begin
                            sample_x <= received_x;
                            sample_y <= received_y;
                            sample_valid <= 1;
                            gravity_seen <= gravity_seen || sees_gravity;
                        end
                        default: operation <= RESET_SENSOR;
                    endcase
                    state <= WAIT;
                end else begin
                    spi_count <= spi_count + 1;
                end
            end
            default: state <= WAIT;
        endcase
    end
endmodule
