`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module: vga_timing
// Description: VESA 640x480 @ 60Hz VGA timing generator (25.175MHz nominal).
//              Produces active pixel coordinates (pix_x, pix_y) and 1-cycle
//              pre-blanking control signals for clean registered RGB output.
//////////////////////////////////////////////////////////////////////////////////
module vga_timing #(
    parameter H_ACTIVE = 10'd640,
    parameter H_FP     = 10'd16,
    parameter H_SYNC   = 10'd96,
    parameter H_BP     = 10'd48,
    parameter H_TOTAL  = 10'd800,

    parameter V_ACTIVE = 10'd480,
    parameter V_FP     = 10'd10,
    parameter V_SYNC   = 10'd2,
    parameter V_BP     = 10'd33,
    parameter V_TOTAL  = 10'd525
)(
    input  wire       clk_pix,
    input  wire       rst_n,
    output reg        hsync,
    output reg        vsync,
    output reg        de,
    output reg  [9:0] pix_x,
    output reg  [9:0] pix_y
);

    reg [9:0] h_cnt;
    reg [9:0] v_cnt;

    // Horizontal and vertical counters
    always @(posedge clk_pix or negedge rst_n) begin
        if (!rst_n) begin
            h_cnt <= 10'd0;
            v_cnt <= 10'd0;
        end else begin
            if (h_cnt == H_TOTAL - 10'd1) begin
                h_cnt <= 10'd0;
                if (v_cnt == V_TOTAL - 10'd1)
                    v_cnt <= 10'd0;
                else
                    v_cnt <= v_cnt + 10'd1;
            end else begin
                h_cnt <= h_cnt + 10'd1;
            end
        end
    end

    // Registered sync, display enable, and active pixel coordinates
    // Sync pulses are active-low per VESA 640x480@60Hz specification.
    wire h_active = (h_cnt < H_ACTIVE);
    wire v_active = (v_cnt < V_ACTIVE);

    always @(posedge clk_pix or negedge rst_n) begin
        if (!rst_n) begin
            hsync <= 1'b1;
            vsync <= 1'b1;
            de    <= 1'b0;
            pix_x <= 10'd0;
            pix_y <= 10'd0;
        end else begin
            hsync <= !((h_cnt >= H_ACTIVE + H_FP) && (h_cnt < H_ACTIVE + H_FP + H_SYNC));
            vsync <= !((v_cnt >= V_ACTIVE + V_FP) && (v_cnt < V_ACTIVE + V_FP + V_SYNC));
            de    <= h_active && v_active;
            pix_x <= h_active ? h_cnt : 10'd0;
            pix_y <= v_active ? v_cnt : 10'd0;
        end
    end

endmodule
