`timescale 1ns / 1ps

module tb_vga_colorbar;

    reg        clk_50m = 1'b0;
    reg  [1:0] sw      = 2'b00;
    wire       vga_hs;
    wire       vga_vs;
    wire [3:0] vga_r;
    wire [3:0] vga_g;
    wire [3:0] vga_b;
    wire [1:0] led;

    // 50 MHz clock (20 ns period)
    always #10 clk_50m = ~clk_50m;

    vga_colorbar_top #(
        .SIM_BYPASS_MMCM(1)
    ) dut (
        .clk_50m (clk_50m),
        .sw      (sw),
        .vga_hs  (vga_hs),
        .vga_vs  (vga_vs),
        .vga_r   (vga_r),
        .vga_g   (vga_g),
        .vga_b   (vga_b),
        .led     (led)
    );

    integer err_cnt = 0;
    integer line_cnt = 0;
    integer active_px_in_line = 0;
    reg     prev_hs = 1'b1;
    reg     prev_vs = 1'b1;
    reg     prev_de_in = 1'b0;

    // Track VGA frame and check blanking + color bar transitions
    always @(posedge dut.clk_pix) begin
        if (dut.rst_n) begin
            prev_de_in <= dut.u_vga_pattern.de_in;
            // Strict blanking check: 1 cycle after de_in==0, RGB output must be 0
            if (!prev_de_in && ({vga_r, vga_g, vga_b} !== 12'h000)) begin
                $display("ERROR: Non-zero RGB (%03X) during blanking at time=%0t", {vga_r, vga_g, vga_b}, $time);
                err_cnt = err_cnt + 1;
            end

            if (prev_hs && !vga_hs) begin
                line_cnt = line_cnt + 1;
                if (line_cnt > 1 && line_cnt <= 480 && active_px_in_line != 640) begin
                    $display("ERROR: line %0d active pixels = %0d (expected 640)", line_cnt, active_px_in_line);
                    err_cnt = err_cnt + 1;
                end
                active_px_in_line = 0;
            end
            prev_hs <= vga_hs;

            if (prev_vs && !vga_vs) begin
                $display("INFO: VSYNC falling edge at line_cnt=%0d (time=%0t)", line_cnt, $time);
                if (line_cnt < 490) begin
                    $display("ERROR: VSYNC occurred too early at line %0d", line_cnt);
                    err_cnt = err_cnt + 1;
                end
            end
            prev_vs <= vga_vs;

            if (dut.u_vga_timing.de) begin
                active_px_in_line = active_px_in_line + 1;
            end
        end
    end

    // Verify exact color values on one active line (line 10, after 1-cycle pattern register)
    task check_vertical_bars_at_line10;
        begin
            wait(dut.rst_n == 1'b1);
            wait(dut.u_vga_timing.pix_y == 10'd10 && dut.u_vga_timing.pix_x == 10'd10 && dut.u_vga_timing.de);
            @(posedge dut.clk_pix); #1;
            if ({vga_r, vga_g, vga_b} !== 12'hFFF) begin
                $display("ERROR: Bar 0 expected FFF, got %03X", {vga_r, vga_g, vga_b});
                err_cnt = err_cnt + 1;
            end
            wait(dut.u_vga_timing.pix_y == 10'd10 && dut.u_vga_timing.pix_x == 10'd100 && dut.u_vga_timing.de);
            @(posedge dut.clk_pix); #1;
            if ({vga_r, vga_g, vga_b} !== 12'hFF0) begin
                $display("ERROR: Bar 1 expected FF0, got %03X", {vga_r, vga_g, vga_b});
                err_cnt = err_cnt + 1;
            end
            wait(dut.u_vga_timing.pix_y == 10'd10 && dut.u_vga_timing.pix_x == 10'd420 && dut.u_vga_timing.de);
            @(posedge dut.clk_pix); #1;
            if ({vga_r, vga_g, vga_b} !== 12'hF00) begin
                $display("ERROR: Bar 5 expected F00, got %03X", {vga_r, vga_g, vga_b});
                err_cnt = err_cnt + 1;
            end
            wait(dut.u_vga_timing.pix_y == 10'd10 && dut.u_vga_timing.pix_x == 10'd500 && dut.u_vga_timing.de);
            @(posedge dut.clk_pix); #1;
            if ({vga_r, vga_g, vga_b} !== 12'h00F) begin
                $display("ERROR: Bar 6 expected 00F, got %03X", {vga_r, vga_g, vga_b});
                err_cnt = err_cnt + 1;
            end
        end
    endtask

    initial begin
        check_vertical_bars_at_line10();
        // Run past 1 full frame (525 lines * 800 px * 40ns = 16.8ms)
        #18_000_000;
        if (err_cnt == 0)
            $display("PASS: VGA 640x480@60Hz timing and color bar verification passed (lines=%0d)", line_cnt);
        else
            $display("FAIL: %0d errors detected", err_cnt);
        $finish;
    end

endmodule
