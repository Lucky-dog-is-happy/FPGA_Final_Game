`timescale 1ns / 1ps

module tb_a7_nes;

    // Drive clk_50m at 100 MHz (10 ns period) since SIM_BYPASS_MMCM=1
    reg        clk_100m = 1'b0;
    reg  [1:0] sw       = 2'b00;
    wire       vga_hs;
    wire       vga_vs;
    wire [3:0] vga_r;
    wire [3:0] vga_g;
    wire [3:0] vga_b;
    wire [1:0] led;

    always #5 clk_100m = ~clk_100m;

    a7_nes_top #(
        .SIM_BYPASS_MMCM(1)
    ) dut (
        .clk_50m (clk_100m),
        .sw      (sw),
        .vga_hs  (vga_hs),
        .vga_vs  (vga_vs),
        .vga_r   (vga_r),
        .vga_g   (vga_g),
        .vga_b   (vga_b),
        .led     (led)
    );

    integer err_cnt        = 0;
    integer saw_reset_vec  = 0;
    integer nmi_pulses     = 0;
    integer vsync_edges    = 0;
    integer nonzero_pixels = 0;

    reg prev_vs   = 1'b1;
    reg prev_nvbl = 1'b1;

    always @(posedge clk_100m) begin
        // Verify CPU fetches reset vector ($FFFC) after nres_in releases
        if (!dut.nes_rst && dut.cpumc_a == 16'hFFFC)
            saw_reset_vec = 1;

        if (prev_nvbl && !dut.rp2a03_nnmi)
            nmi_pulses = nmi_pulses + 1;
        prev_nvbl <= dut.rp2a03_nnmi;

        if (prev_vs && !vga_vs)
            vsync_edges = vsync_edges + 1;
        prev_vs <= vga_vs;

        if (vsync_edges >= 3 && ({vga_r, vga_g, vga_b} != 12'h000))
            nonzero_pixels = nonzero_pixels + 1;
    end

    initial begin
        // Run ~55 ms (over 3 full 60Hz NES frames: allows 2-VBlank wait + init + rendering)
        #55_000_000;

        if (saw_reset_vec == 0) begin
            $display("FAIL: 6502 CPU never fetched reset vector 0xFFFC");
            err_cnt = err_cnt + 1;
        end
        if (vsync_edges < 3) begin
            $display("FAIL: Expected >= 3 VSYNC frames, got %0d", vsync_edges);
            err_cnt = err_cnt + 1;
        end
        if (nmi_pulses == 0) begin
            $display("FAIL: PPU VBlank NMI never fired (game did not enable $2000.7)");
            err_cnt = err_cnt + 1;
        end
        if (nonzero_pixels == 0) begin
            $display("FAIL: No non-zero VGA pixels rendered after initialization");
            err_cnt = err_cnt + 1;
        end

        if (err_cnt == 0) begin
            $display("PASS: NES Stage 1 verified! reset_vec=%0d, vsync_frames=%0d, nmi_pulses=%0d, active_colored_ticks=%0d",
                     saw_reset_vec, vsync_edges, nmi_pulses, nonzero_pixels);
        end else begin
            $display("FAIL: %0d errors detected", err_cnt);
        end
        $finish;
    end

endmodule
