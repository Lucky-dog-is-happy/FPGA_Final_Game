`timescale 1ns / 1ps

module tb_a7_3in1;

    reg        clk_100m = 1'b0;
    reg  [1:0] sw       = 2'b00;
    wire [3:0] kp_row;
    reg  [3:0] kp_col;
    wire       vga_hs, vga_vs;
    wire [3:0] vga_r, vga_g, vga_b;
    wire [3:0] led;

    always #5 clk_100m = ~clk_100m;

    a7_nes_top #(
        .SIM_BYPASS_MMCM(1),
        .KP_SCAN_DIV(200)
    ) dut (
        .clk_50m (clk_100m),
        .sw      (sw),
        .kp_row  (kp_row),
        .kp_col  (kp_col),
        .vga_hs  (vga_hs),
        .vga_vs  (vga_vs),
        .vga_r   (vga_r),
        .vga_g   (vga_g),
        .vga_b   (vga_b),
        .led     (led)
    );

    reg press_down = 1'b0;
    reg press_a    = 1'b0;

    // Emulate 4x4 pull-up matrix switches:
    //   KEY10 (DOWN) = row1 (kp_row[1]==0), col1 (kp_col[1]=0)
    //   KEY8  (A)    = row1 (kp_row[1]==0), col3 (kp_col[3]=0)
    always @(*) begin
        kp_col = 4'b1111;
        if (!kp_row[1]) begin
            if (press_down) kp_col[1] = 1'b0;
            if (press_a)    kp_col[3] = 1'b0;
        end
    end

    integer menu_nmi_cnt = 0;
    integer menu_colored_px = 0;
    reg prev_nvbl = 1'b1;

    always @(posedge clk_100m) begin
        if (dut.game_sel == 2'd0 && prev_nvbl && !dut.rp2a03_nnmi)
            menu_nmi_cnt = menu_nmi_cnt + 1;
        prev_nvbl <= dut.rp2a03_nnmi;

        if (dut.game_sel == 2'd0 && menu_nmi_cnt >= 2 && ({vga_r, vga_g, vga_b} != 12'h000))
            menu_colored_px = menu_colored_px + 1;
    end

    integer err_cnt = 0;

    initial begin
        // Wait until menu boots and renders >= 2 NMI frames
        wait(menu_nmi_cnt >= 2);
        #2_000_000;
        $display("INFO: Menu active! menu_nmi_cnt=%0d, menu_colored_px=%0d, game_sel=%0d",
                 menu_nmi_cnt, menu_colored_px, dut.game_sel);

        if (menu_colored_px == 0) begin
            $display("FAIL: Menu rendered no pixels");
            err_cnt = err_cnt + 1;
        end

        // Press DOWN for 1 frame (~18ms) so menu cursor moves from 0 -> 1 (Battle City)
        press_down = 1'b1;
        #20_000_000;
        press_down = 1'b0;
        #20_000_000;

        // Press A for 1 frame (~18ms) to write 2 to $5000 and launch Slot 2!
        press_a = 1'b1;
        #20_000_000;
        press_a = 1'b0;

        if (dut.game_sel !== 2'd2) begin
            $display("FAIL: Expected game_sel==2 (Battle City) after DOWN+A, got %0d", dut.game_sel);
            err_cnt = err_cnt + 1;
        end else begin
            $display("INFO: Menu launched game_sel=%0d (Battle City)!", dut.game_sel);
        end

        // Toggle SW1 (sw[0]) -> should return to Menu (game_sel==0)
        sw[0] = 1'b1;
        #2_000_000;
        if (dut.game_sel !== 2'd0) begin
            $display("FAIL: Expected game_sel==0 after SW1 toggle, got %0d", dut.game_sel);
            err_cnt = err_cnt + 1;
        end else begin
            $display("INFO: SW1 returned cleanly to Menu (game_sel=0)!");
        end

        if (err_cnt == 0)
            $display("PASS: 3-in-1 Menu + Keypad + Hardware Switcher verification passed!");
        else
            $display("FAIL: %0d errors detected", err_cnt);
        $finish;
    end

endmodule
