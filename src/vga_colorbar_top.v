`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module: vga_colorbar_top
// Target: Xilinx Artix-7 XC7A35T-1FTG256I (A7 V1.1 Board)
// Description: Top-level module driving VGA color bars (640x480@60Hz) from the
//              onboard 50MHz oscillator (D4). Uses MMCME2_BASE to generate
//              25.157MHz pixel clock (0.07% from VESA 25.175MHz).
//              SW1/SW2 select test pattern mode; LED1 indicates MMCM lock;
//              LED2 blinks as a ~1Hz pixel-clock heartbeat.
//////////////////////////////////////////////////////////////////////////////////
module vga_colorbar_top #(
    parameter integer SIM_BYPASS_MMCM = 0
)(
    input  wire       clk_50m,
    input  wire [1:0] sw,
    output wire       vga_hs,
    output wire       vga_vs,
    output wire [3:0] vga_r,
    output wire [3:0] vga_g,
    output wire [3:0] vga_b,
    output wire [1:0] led
);

    wire clk_pix;
    wire mmcm_locked;

    // -------------------------------------------------------------------------
    // Pixel Clock Generation: 50.000 MHz -> 25.157 MHz (VCO = 1000 MHz / 39.75)
    // -------------------------------------------------------------------------
    generate
        if (SIM_BYPASS_MMCM == 0) begin : gen_mmcm
            wire clk_fb_out;
            wire clk_fb_buf;
            wire clk_pix_unbuf;

            MMCME2_BASE #(
                .BANDWIDTH          ("OPTIMIZED"),
                .CLKFBOUT_MULT_F    (20.000),  // 50MHz * 20 = 1000MHz VCO
                .CLKFBOUT_PHASE     (0.000),
                .CLKIN1_PERIOD      (20.000),  // 50MHz input clock period (ns)
                .CLKOUT0_DIVIDE_F   (39.750),  // 1000 / 39.75 = 25.157MHz
                .CLKOUT0_DUTY_CYCLE (0.500),
                .CLKOUT0_PHASE      (0.000),
                .DIVCLK_DIVIDE      (1),
                .REF_JITTER1        (0.010),
                .STARTUP_WAIT       ("FALSE")
            ) u_mmcm (
                .CLKOUT0   (clk_pix_unbuf),
                .CLKOUT0B  (),
                .CLKOUT1   (),
                .CLKOUT1B  (),
                .CLKOUT2   (),
                .CLKOUT2B  (),
                .CLKOUT3   (),
                .CLKOUT3B  (),
                .CLKOUT4   (),
                .CLKOUT5   (),
                .CLKOUT6   (),
                .CLKFBOUT  (clk_fb_out),
                .CLKFBOUTB (),
                .LOCKED    (mmcm_locked),
                .CLKIN1    (clk_50m),
                .PWRDWN    (1'b0),
                .RST       (1'b0),
                .CLKFBIN   (clk_fb_buf)
            );

            BUFG u_bufg_fb  (.I(clk_fb_out),    .O(clk_fb_buf));
            BUFG u_bufg_pix (.I(clk_pix_unbuf), .O(clk_pix));
        end else begin : gen_sim_div2
            reg clk_div2 = 1'b0;
            always @(posedge clk_50m) clk_div2 <= ~clk_div2;
            assign clk_pix     = clk_div2;
            assign mmcm_locked = 1'b1;
        end
    endgenerate

    // -------------------------------------------------------------------------
    // Power-On Reset & 2-FF Switch Synchronizer in clk_pix domain
    // -------------------------------------------------------------------------
    reg [7:0] por_cnt = 8'd0;
    reg       rst_n   = 1'b0;

    always @(posedge clk_pix) begin
        if (!mmcm_locked) begin
            por_cnt <= 8'd0;
            rst_n   <= 1'b0;
        end else if (por_cnt != 8'hFF) begin
            por_cnt <= por_cnt + 8'd1;
            rst_n   <= 1'b0;
        end else begin
            rst_n   <= 1'b1;
        end
    end

    reg [1:0] sw_sync0 = 2'b00;
    reg [1:0] sw_sync1 = 2'b00;
    always @(posedge clk_pix) begin
        sw_sync0 <= sw;
        sw_sync1 <= sw_sync0;
    end

    // -------------------------------------------------------------------------
    // VGA Timing & Color Bar Pattern Generator
    // -------------------------------------------------------------------------
    wire       t_hsync;
    wire       t_vsync;
    wire       t_de;
    wire [9:0] pix_x;
    wire [9:0] pix_y;

    vga_timing u_vga_timing (
        .clk_pix (clk_pix),
        .rst_n   (rst_n),
        .hsync   (t_hsync),
        .vsync   (t_vsync),
        .de      (t_de),
        .pix_x   (pix_x),
        .pix_y   (pix_y)
    );

    vga_pattern u_vga_pattern (
        .clk_pix  (clk_pix),
        .rst_n    (rst_n),
        .mode     (sw_sync1),
        .hsync_in (t_hsync),
        .vsync_in (t_vsync),
        .de_in    (t_de),
        .pix_x    (pix_x),
        .pix_y    (pix_y),
        .vga_hs   (vga_hs),
        .vga_vs   (vga_vs),
        .vga_r    (vga_r),
        .vga_g    (vga_g),
        .vga_b    (vga_b)
    );

    // -------------------------------------------------------------------------
    // Status LEDs (Active-High on A7 V1.1 Matrix LED)
    // -------------------------------------------------------------------------
    reg [24:0] hb_cnt = 25'd0;
    always @(posedge clk_pix) begin
        if (!rst_n)
            hb_cnt <= 25'd0;
        else
            hb_cnt <= hb_cnt + 25'd1;
    end

    assign led[0] = mmcm_locked;
    assign led[1] = hb_cnt[24];

endmodule
