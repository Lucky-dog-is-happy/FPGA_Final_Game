`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module: keypad_4x4_nes
// Target: A7 V1.1 4x4 Matrix Keyboard (R13,T13,P13,N12 rows; R11,P11,R12,T12 cols)
// Description:
//   Scans the 4x4 active-low matrix keypad (columns pulled up via 4.7kOhm) and
//   emulates an NES 4021 serial joypad controller connected to jp.v.
//
//   Physical Key Layout on A7 V1.1:
//     Row0 (R13): [KEY15]   [KEY14:UP]   [KEY13]      [KEY12:B]
//     Row1 (T13): [KEY11:L] [KEY10:DOWN] [KEY9:RIGHT] [KEY8:A]
//     Row2 (P13): [KEY7]    [KEY6:SEL]   [KEY5:START] [KEY4:B]
//     Row3 (N12): [KEY3]    [KEY2]       [KEY1]       [KEY0:A]
//
//   NES bit order in btn_state[7:0]:
//     [0]=A, [1]=B, [2]=Select, [3]=Start, [4]=Up, [5]=Down, [6]=Left, [7]=Right
//////////////////////////////////////////////////////////////////////////////////
module keypad_4x4_nes #(
    parameter integer SCAN_DIV = 25000 // ~250us per row at 100MHz -> 1ms full scan
)(
    input  wire       clk_100m,
    input  wire       rst,
    output reg  [3:0] kp_row,
    input  wire [3:0] kp_col,
    input  wire       jp_latch,
    input  wire       jp_clk,
    output wire       jp_data1,
    output wire [7:0] btn_state_out
);

    // Synchronize active-low column inputs
    reg [3:0] col_s0 = 4'hF;
    reg [3:0] col_s1 = 4'hF;
    always @(posedge clk_100m) begin
        col_s0 <= kp_col;
        col_s1 <= col_s0;
    end

    // Scan rows one-hot active-low
    reg [15:0] scan_cnt = 16'd0;
    reg [1:0]  row_idx  = 2'd0;
    reg [15:0] keys_raw = 16'd0; // 1 = pressed

    always @(posedge clk_100m) begin
        if (rst) begin
            scan_cnt <= 16'd0;
            row_idx  <= 2'd0;
            kp_row   <= 4'b1110;
            keys_raw <= 16'd0;
        end else begin
            case (row_idx)
                2'd0: kp_row <= 4'b1110; // ROW1 active
                2'd1: kp_row <= 4'b1101; // ROW2 active
                2'd2: kp_row <= 4'b1011; // ROW3 active
                2'd3: kp_row <= 4'b0111; // ROW4 active
            endcase

            if (scan_cnt == SCAN_DIV - 1) begin
                scan_cnt <= 16'd0;
                // Sample inverted columns right before advancing to next row
                case (row_idx)
                    2'd0: keys_raw[3:0]   <= ~col_s1; // {KEY12, KEY13, KEY14, KEY15}
                    2'd1: keys_raw[7:4]   <= ~col_s1; // {KEY8,  KEY9,  KEY10, KEY11}
                    2'd2: keys_raw[11:8]  <= ~col_s1; // {KEY4,  KEY5,  KEY6,  KEY7}
                    2'd3: keys_raw[15:12] <= ~col_s1; // {KEY0,  KEY1,  KEY2,  KEY3}
                endcase
                row_idx <= row_idx + 2'd1;
            end else begin
                scan_cnt <= scan_cnt + 16'd1;
            end
        end
    end

    // Map 4x4 physical keys to 8 NES buttons (active-high)
    wire btn_a      = keys_raw[7]  | keys_raw[15]; // KEY8  or KEY0
    wire btn_b      = keys_raw[3]  | keys_raw[11]; // KEY12 or KEY4
    wire btn_select = keys_raw[9];                 // KEY6
    wire btn_start  = keys_raw[10];                // KEY5
    wire btn_up     = keys_raw[1];                 // KEY14
    wire btn_down   = keys_raw[5];                 // KEY10
    wire btn_left   = keys_raw[4];                 // KEY11
    wire btn_right  = keys_raw[6];                 // KEY9

    wire [7:0] btn_state = {
        btn_right, btn_left, btn_down, btn_up,
        btn_start, btn_select, btn_b, btn_a
    };
    assign btn_state_out = btn_state;

    // 4021-compatible serial shift register for jp.v (active-low output)
    reg [7:0] shift_reg = 8'hFF;
    reg       prev_clk  = 1'b0;

    always @(posedge clk_100m) begin
        if (rst) begin
            shift_reg <= 8'hFF;
            prev_clk  <= 1'b0;
        end else begin
            prev_clk <= jp_clk;
            if (jp_latch) begin
                shift_reg <= ~btn_state;
            end else if (!prev_clk && jp_clk) begin
                shift_reg <= {1'b1, shift_reg[7:1]};
            end
        end
    end

    assign jp_data1 = shift_reg[0];

endmodule
