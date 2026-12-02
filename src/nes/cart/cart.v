/***************************************************************************************************
** fpga_nes/hw/src/cart/cart.v (adapted for A7 V1.1 4-slot on-chip BRAM multicart)
*
*  Copyright (c) 2012, Brian Bennett
*  All rights reserved.
*
*  Redistribution and use in source and binary forms, with or without modification, are permitted
*  provided that the following conditions are met:
*
*  1. Redistributions of source code must retain the above copyright notice, this list of conditions
*     and the following disclaimer.
*  2. Redistributions in binary form must reproduce the above copyright notice, this list of
*     conditions and the following disclaimer in the documentation and/or other materials provided
*     with the distribution.
*
*  THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND ANY EXPRESS OR
*  IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND
*  FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT OWNER OR
*  CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
*  DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
*  DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY,
*  WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY
*  WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
***************************************************************************************************/

`include "rom_cfg.vh"

`ifndef ROM_PRG_FILE
  `define ROM_PRG_FILE "prg_rom.mem"
`endif
`ifndef ROM_CHR_FILE
  `define ROM_CHR_FILE "chr_rom.mem"
`endif

module cart
(
  input  wire        clk_in,           // system clock signal

  // Multi-game slot selector (0 = menu, 1..3 = games)
  input  wire [ 1:0] game_sel_in,

  // Mapper config data (kept for interface compatibility)
  input  wire [39:0] cfg_in,
  input  wire        cfg_upd_in,

  // PRG-ROM interface.
  input  wire        prg_nce_in,       // prg-rom chip enable (active low)
  input  wire [14:0] prg_a_in,         // prg-rom address
  input  wire        prg_r_nw_in,      // prg-rom read/write select
  input  wire [ 7:0] prg_d_in,         // prg-rom data in
  output wire [ 7:0] prg_d_out,        // prg-rom data out

  // CHR-ROM interface.
  input  wire [13:0] chr_a_in,         // chr-rom address
  input  wire        chr_r_nw_in,      // chr-rom read/write select
  input  wire [ 7:0] chr_d_in,         // chr-rom data in
  output wire [ 7:0] chr_d_out,        // chr-rom data out
  output wire        ciram_nce_out,    // vram chip enable (active low)
  output wire        ciram_a10_out     // vram a10 value (controls mirroring)
);

`ifdef NES_MULTI_GAME
  localparam [3:0] MIRROR_MASK = `NES_MIRROR_MASK;
  localparam [3:0] PRG32K_MASK = `NES_PRG32K_MASK;

  wire [16:0] prgrom_bram_a = { game_sel_in, (PRG32K_MASK[game_sel_in] ? prg_a_in[14] : 1'b0), prg_a_in[13:0] };
  wire [ 7:0] prgrom_bram_dout;

  single_port_ram_sync #(.ADDR_WIDTH(17),
                         .DATA_WIDTH(8),
                         .INIT_FILE(`ROM_PRG_FILE)) prgrom_bram(
    .clk(clk_in),
    .we(1'b0),
    .addr_a(prgrom_bram_a),
    .din_a(prg_d_in),
    .dout_a(prgrom_bram_dout)
  );

  assign prg_d_out = (~prg_nce_in) ? prgrom_bram_dout : 8'h00;

  wire [14:0] chrrom_bram_a = { game_sel_in, chr_a_in[12:0] };
  wire [ 7:0] chrrom_pat_bram_dout;

  single_port_ram_sync #(.ADDR_WIDTH(15),
                         .DATA_WIDTH(8),
                         .INIT_FILE(`ROM_CHR_FILE)) chrrom_pat_bram(
    .clk(clk_in),
    .we(1'b0),
    .addr_a(chrrom_bram_a),
    .din_a(chr_d_in),
    .dout_a(chrrom_pat_bram_dout)
  );

  assign ciram_nce_out = ~chr_a_in[13];
  assign ciram_a10_out = (MIRROR_MASK[game_sel_in]) ? chr_a_in[10] : chr_a_in[11];
  assign chr_d_out     = (ciram_nce_out) ? chrrom_pat_bram_dout : 8'h00;
`else
  wire [14:0] prgrom_bram_a = (`NES_PRG_32K) ? prg_a_in[14:0] : { 1'b0, prg_a_in[13:0] };
  wire [ 7:0] prgrom_bram_dout;

  single_port_ram_sync #(.ADDR_WIDTH(15),
                         .DATA_WIDTH(8),
                         .INIT_FILE(`ROM_PRG_FILE)) prgrom_bram(
    .clk(clk_in),
    .we(1'b0),
    .addr_a(prgrom_bram_a),
    .din_a(prg_d_in),
    .dout_a(prgrom_bram_dout)
  );

  assign prg_d_out = (~prg_nce_in) ? prgrom_bram_dout : 8'h00;

  wire        chrrom_pat_bram_we;
  wire [ 7:0] chrrom_pat_bram_dout;

  single_port_ram_sync #(.ADDR_WIDTH(13),
                         .DATA_WIDTH(8),
                         .INIT_FILE(`ROM_CHR_FILE)) chrrom_pat_bram(
    .clk(clk_in),
    .we(chrrom_pat_bram_we),
    .addr_a(chr_a_in[12:0]),
    .din_a(chr_d_in),
    .dout_a(chrrom_pat_bram_dout)
  );

  assign ciram_nce_out      = ~chr_a_in[13];
  assign ciram_a10_out      = (`NES_MIRROR_VERT) ? chr_a_in[10] : chr_a_in[11];
  assign chrrom_pat_bram_we = (`NES_CHR_RAM && ciram_nce_out) ? ~chr_r_nw_in : 1'b0;
  assign chr_d_out          = (ciram_nce_out) ? chrrom_pat_bram_dout : 8'h00;
`endif

endmodule
