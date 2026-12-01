`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module: a7_nes_top
// Target: Xilinx Artix-7 XC7A35T-1FTG256I (A7 V1.1 Board)
// Description: Stage 1 NES top-level wrapper using Brian Bennett's fpga_nes core.
//              - Generates 100.000 MHz system clock from onboard 50 MHz (D4)
//              - Performs proper Power-On Reset + nres_in falling edge pulse
//                so the 6502 CPU boots via $FFFC/$FFFD reset vector
//              - SW1 (P9) toggle triggers console /RES reset
//              - LED1 (M5) = MMCM locked; LED2 (M4) = PPU VBlank NMI heartbeat
//////////////////////////////////////////////////////////////////////////////////
module a7_nes_top #(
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

    // -------------------------------------------------------------------------
    // 100 MHz Clock Generation (50MHz * 20 / 10 = 100.000 MHz)
    // -------------------------------------------------------------------------
    wire clk_100m;
    wire mmcm_locked;

    generate
        if (SIM_BYPASS_MMCM == 0) begin : gen_mmcm
            wire clk_fb_out;
            wire clk_fb_buf;
            wire clk_100m_unbuf;

            MMCME2_BASE #(
                .BANDWIDTH          ("OPTIMIZED"),
                .CLKFBOUT_MULT_F    (20.000), // 50MHz * 20 = 1000MHz VCO
                .CLKFBOUT_PHASE     (0.000),
                .CLKIN1_PERIOD      (20.000), // 50MHz input period
                .CLKOUT0_DIVIDE_F   (10.000), // 1000 / 10 = 100.000MHz
                .CLKOUT0_DUTY_CYCLE (0.500),
                .CLKOUT0_PHASE      (0.000),
                .DIVCLK_DIVIDE      (1),
                .REF_JITTER1        (0.010),
                .STARTUP_WAIT       ("FALSE")
            ) u_mmcm (
                .CLKOUT0   (clk_100m_unbuf),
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

            BUFG u_bufg_fb   (.I(clk_fb_out),     .O(clk_fb_buf));
            BUFG u_bufg_100m (.I(clk_100m_unbuf), .O(clk_100m));
        end else begin : gen_sim_clk
            // In simulation, tb drives clk_50m at 100MHz or bypasses directly
            assign clk_100m    = clk_50m;
            assign mmcm_locked = 1'b1;
        end
    endgenerate

    // -------------------------------------------------------------------------
    // Power-On Reset & Edge-Triggered SW1 Console Reset Sequence
    //
    // cpu.v triggers 6502 $FFFC/$FFFD reset sequence ONLY on a falling edge
    // of nres_in while rst_in == 0 and q_clk_phase == 6'h00 (every 64 clks).
    // Sequence:
    //   1) Hold rst_in=1, nres_in=1 for 256 clks
    //   2) Release rst_in=0, keep nres_in=1 for 256 clks (q_nres latches 1)
    //   3) Drive nres_in=0 for 256 clks (cpu detects falling edge -> RESET!)
    //   4) Release nres_in=1 -> normal execution
    // -------------------------------------------------------------------------
    reg [1:0] sw0_sync = 2'b00;
    reg       sw0_prev = 1'b0;
    reg [15:0] sw_debounce = 16'd0;
    reg       sw0_stable = 1'b0;
    reg       sw0_stable_d = 1'b0;

    always @(posedge clk_100m) begin
        sw0_sync <= {sw0_sync[0], sw[0]};
        if (sw0_sync[1] != sw0_stable) begin
            sw_debounce <= sw_debounce + 16'd1;
            if (sw_debounce == 16'hFFFF) begin
                sw0_stable  <= sw0_sync[1];
                sw_debounce <= 16'd0;
            end
        end else begin
            sw_debounce <= 16'd0;
        end
        sw0_stable_d <= sw0_stable;
    end

    wire sw0_toggled = (sw0_stable != sw0_stable_d);

    reg [10:0] rst_cnt   = 11'd0;
    reg        nes_rst   = 1'b1;
    reg        nes_nres  = 1'b1;

    always @(posedge clk_100m) begin
        if (!mmcm_locked || sw0_toggled) begin
            rst_cnt  <= 11'd0;
            nes_rst  <= 1'b1;
            nes_nres <= 1'b1;
        end else if (rst_cnt < 11'd1024) begin
            rst_cnt <= rst_cnt + 11'd1;
            if (rst_cnt < 11'd256) begin
                nes_rst  <= 1'b1;
                nes_nres <= 1'b1;
            end else if (rst_cnt < 11'd512) begin
                nes_rst  <= 1'b0;
                nes_nres <= 1'b1;
            end else if (rst_cnt < 11'd768) begin
                nes_rst  <= 1'b0;
                nes_nres <= 1'b0;
            end else begin
                nes_rst  <= 1'b0;
                nes_nres <= 1'b1;
            end
        end else begin
            nes_rst  <= 1'b0;
            nes_nres <= 1'b1;
        end
    end

    // -------------------------------------------------------------------------
    // NES System Buses & Modules (from fpga_nes, without HCI/UART loader)
    // -------------------------------------------------------------------------
    wire [ 7:0] cpumc_din;
    wire [15:0] cpumc_a;
    wire        cpumc_r_nw;

    wire [ 7:0] ppumc_din;
    wire [13:0] ppumc_a;
    wire        ppumc_wr;

    wire [ 7:0] rp2a03_din;
    wire        rp2a03_nnmi;
    wire [ 7:0] rp2a03_dout;
    wire [15:0] rp2a03_a;
    wire        rp2a03_r_nw;
    wire        rp2a03_brk;
    wire [ 7:0] rp2a03_dbgreg_dout;
    wire        nes_audio_pwm;
    wire        jp_clk_unused;
    wire        jp_latch_unused;

    rp2a03 u_rp2a03 (
        .clk_in        (clk_100m),
        .rst_in        (nes_rst),
        .rdy_in        (1'b1),
        .d_in          (rp2a03_din),
        .nnmi_in       (rp2a03_nnmi),
        .nres_in       (nes_nres),
        .d_out         (rp2a03_dout),
        .a_out         (rp2a03_a),
        .r_nw_out      (rp2a03_r_nw),
        .brk_out       (rp2a03_brk),
        .jp_data1_in   (1'b1), // Stage 1: active-low joypad idle (no buttons pressed)
        .jp_data2_in   (1'b1),
        .jp_clk        (jp_clk_unused),
        .jp_latch      (jp_latch_unused),
        .mute_in       (4'b1111),
        .audio_out     (nes_audio_pwm),
        .dbgreg_sel_in (4'h0),
        .dbgreg_d_in   (8'h00),
        .dbgreg_wr_in  (1'b0),
        .dbgreg_d_out  (rp2a03_dbgreg_dout)
    );

    assign cpumc_a    = rp2a03_a;
    assign cpumc_r_nw = rp2a03_r_nw;
    assign cpumc_din  = rp2a03_dout;

    // Cartridge (BRAM initialized from rom/prg_rom.mem & rom/chr_rom.mem)
    wire        cart_prg_nce = ~cpumc_a[15];
    wire [ 7:0] cart_prg_dout;
    wire [ 7:0] cart_chr_dout;
    wire        cart_ciram_nce;
    wire        cart_ciram_a10;

    cart u_cart (
        .clk_in        (clk_100m),
        .cfg_in        (40'd0),
        .cfg_upd_in    (1'b0),
        .prg_nce_in    (cart_prg_nce),
        .prg_a_in      (cpumc_a[14:0]),
        .prg_r_nw_in   (cpumc_r_nw),
        .prg_d_in      (cpumc_din),
        .prg_d_out     (cart_prg_dout),
        .chr_a_in      (ppumc_a),
        .chr_r_nw_in   (~ppumc_wr),
        .chr_d_in      (ppumc_din),
        .chr_d_out     (cart_chr_dout),
        .ciram_nce_out (cart_ciram_nce),
        .ciram_a10_out (cart_ciram_a10)
    );

    // 2KB Work RAM ($0000 - $1FFF mirrored)
    wire       wram_en = (cpumc_a[15:13] == 3'b000);
    wire [7:0] wram_dout;

    wram u_wram (
        .clk_in  (clk_100m),
        .en_in   (wram_en),
        .r_nw_in (cpumc_r_nw),
        .a_in    (cpumc_a[10:0]),
        .d_in    (cpumc_din),
        .d_out   (wram_dout)
    );

    // 2KB Name Table Video RAM
    wire [10:0] vram_a = { cart_ciram_a10, ppumc_a[9:0] };
    wire [ 7:0] vram_dout;

    vram u_vram (
        .clk_in  (clk_100m),
        .en_in   (~cart_ciram_nce),
        .r_nw_in (~ppumc_wr),
        .a_in    (vram_a),
        .d_in    (ppumc_din),
        .d_out   (vram_dout)
    );

    // PPU ($2000 - $3FFF mirrored)
    wire [ 2:0] ppu_ri_sel  = cpumc_a[2:0];
    wire        ppu_ri_ncs  = (cpumc_a[15:13] == 3'b001) ? 1'b0 : 1'b1;
    wire        ppu_ri_r_nw = cpumc_r_nw;
    wire [ 7:0] ppu_ri_din  = cpumc_din;
    wire [ 7:0] ppu_ri_dout;

    wire [13:0] ppu_vram_a;
    wire        ppu_vram_wr;
    wire [ 7:0] ppu_vram_din = cart_chr_dout | vram_dout;
    wire [ 7:0] ppu_vram_dout;
    wire        ppu_nvbl;

    ppu u_ppu (
        .clk_in      (clk_100m),
        .rst_in      (nes_rst),
        .ri_sel_in   (ppu_ri_sel),
        .ri_ncs_in   (ppu_ri_ncs),
        .ri_r_nw_in  (ppu_ri_r_nw),
        .ri_d_in     (ppu_ri_din),
        .vram_d_in   (ppu_vram_din),
        .hsync_out   (vga_hs),
        .vsync_out   (vga_vs),
        .r_out       (vga_r),
        .g_out       (vga_g),
        .b_out       (vga_b),
        .ri_d_out    (ppu_ri_dout),
        .nvbl_out    (ppu_nvbl),
        .vram_a_out  (ppu_vram_a),
        .vram_d_out  (ppu_vram_dout),
        .vram_wr_out (ppu_vram_wr)
    );

    assign ppumc_a     = ppu_vram_a;
    assign ppumc_wr    = ppu_vram_wr;
    assign ppumc_din   = ppu_vram_dout;
    assign rp2a03_din  = cart_prg_dout | wram_dout | ppu_ri_dout;
    assign rp2a03_nnmi = ppu_nvbl;

    // -------------------------------------------------------------------------
    // Status LEDs: LED1 = MMCM locked, LED2 = ~1Hz VBlank NMI activity heartbeat
    // -------------------------------------------------------------------------
    reg       prev_nvbl = 1'b1;
    reg [5:0] nmi_div   = 6'd0;
    always @(posedge clk_100m) begin
        if (nes_rst) begin
            prev_nvbl <= 1'b1;
            nmi_div   <= 6'd0;
        end else begin
            prev_nvbl <= ppu_nvbl;
            if (prev_nvbl && !ppu_nvbl)
                nmi_div <= nmi_div + 6'd1;
        end
    end

    assign led[0] = mmcm_locked;
    assign led[1] = nmi_div[5];

endmodule
