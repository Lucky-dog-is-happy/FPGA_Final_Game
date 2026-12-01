`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module: vga_pattern
// Description: RGB444 (12-bit) test pattern & color bar generator for A7 V1.1
//              4-bit resistor DAC (4.02k / 2k / 1k / 510 Ohm).
//              All outputs are registered and aligned with 1-cycle delayed
//              hsync/vsync to eliminate DAC switching glitches.
//////////////////////////////////////////////////////////////////////////////////
module vga_pattern (
    input  wire       clk_pix,
    input  wire       rst_n,
    input  wire [1:0] mode,
    input  wire       hsync_in,
    input  wire       vsync_in,
    input  wire       de_in,
    input  wire [9:0] pix_x,
    input  wire [9:0] pix_y,
    output reg        vga_hs,
    output reg        vga_vs,
    output reg  [3:0] vga_r,
    output reg  [3:0] vga_g,
    output reg  [3:0] vga_b
);

    reg [11:0] rgb_next;

    // 8 standard SMPTE-style color bar palette (RGB444)
    function [11:0] bar_color;
        input [2:0] idx;
        begin
            case (idx)
                3'd0: bar_color = 12'hFFF; // White
                3'd1: bar_color = 12'hFF0; // Yellow
                3'd2: bar_color = 12'h0FF; // Cyan
                3'd3: bar_color = 12'h0F0; // Green
                3'd4: bar_color = 12'hF0F; // Magenta
                3'd5: bar_color = 12'hF00; // Red
                3'd6: bar_color = 12'h00F; // Blue
                3'd7: bar_color = 12'h000; // Black
            endcase
        end
    endfunction

    // Divide 640px into 8 vertical bars (80px each)
    wire [2:0] vbar_idx = (pix_x < 10'd80)  ? 3'd0 :
                          (pix_x < 10'd160) ? 3'd1 :
                          (pix_x < 10'd240) ? 3'd2 :
                          (pix_x < 10'd320) ? 3'd3 :
                          (pix_x < 10'd400) ? 3'd4 :
                          (pix_x < 10'd480) ? 3'd5 :
                          (pix_x < 10'd560) ? 3'd6 : 3'd7;

    // Divide 480px into 8 horizontal bars (60px each)
    wire [2:0] hbar_idx = (pix_y < 10'd60)  ? 3'd0 :
                          (pix_y < 10'd120) ? 3'd1 :
                          (pix_y < 10'd180) ? 3'd2 :
                          (pix_y < 10'd240) ? 3'd3 :
                          (pix_y < 10'd300) ? 3'd4 :
                          (pix_y < 10'd360) ? 3'd5 :
                          (pix_y < 10'd420) ? 3'd6 : 3'd7;

    // 16-step intensity ramp across 640px (40px per step, exercises all 4 DAC bits)
    wire [3:0] ramp16 = (pix_x / 10'd40);
    wire [1:0] band4  = (pix_y < 10'd120) ? 2'd0 :
                        (pix_y < 10'd240) ? 2'd1 :
                        (pix_y < 10'd360) ? 2'd2 : 2'd3;

    wire on_border = (pix_x == 10'd0) || (pix_x == 10'd639) ||
                     (pix_y == 10'd0) || (pix_y == 10'd479);

    always @(*) begin
        if (!de_in) begin
            // VGA specification: RGB must be 0 during blanking intervals
            rgb_next = 12'h000;
        end else begin
            case (mode)
                2'b00: begin
                    // Mode 0: 8 vertical color bars
                    rgb_next = bar_color(vbar_idx);
                end
                2'b01: begin
                    // Mode 1: 8 horizontal color bars
                    rgb_next = bar_color(hbar_idx);
                end
                2'b10: begin
                    // Mode 2: 16-level R / G / B / Grayscale gradient bands (tests 4-bit DAC linearity)
                    case (band4)
                        2'd0: rgb_next = {ramp16, 4'h0, 4'h0};
                        2'd1: rgb_next = {4'h0, ramp16, 4'h0};
                        2'd2: rgb_next = {4'h0, 4'h0, ramp16};
                        2'd3: rgb_next = {ramp16, ramp16, ramp16};
                    endcase
                end
                2'b11: begin
                    // Mode 3: Alignment border + 8-color bars with center crosshair
                    if (on_border || (pix_x == 10'd320) || (pix_y == 10'd240))
                        rgb_next = 12'hFFF;
                    else
                        rgb_next = bar_color(vbar_idx);
                end
            endcase
        end
    end

    // Register all VGA outputs in the pixel clock domain
    always @(posedge clk_pix or negedge rst_n) begin
        if (!rst_n) begin
            vga_hs <= 1'b1;
            vga_vs <= 1'b1;
            vga_r  <= 4'h0;
            vga_g  <= 4'h0;
            vga_b  <= 4'h0;
        end else begin
            vga_hs <= hsync_in;
            vga_vs <= vsync_in;
            vga_r  <= rgb_next[11:8];
            vga_g  <= rgb_next[7:4];
            vga_b  <= rgb_next[3:0];
        end
    end

endmodule
