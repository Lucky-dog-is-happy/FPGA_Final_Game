## =============================================================================
## Constraints for A7 V1.1 (XC7A35T-1FTG256I) - VGA + 3-in-1 NES Multicart
## Pinout verified against A7 V1.1.pdf (A7_Bank.SchDoc & IO.SchDoc)
## =============================================================================

## 50 MHz System Clock (X1 -> R30 -> D4, Bank 35 MRCC)
set_property -dict { PACKAGE_PIN D4  IOSTANDARD LVCMOS33 } [get_ports { clk_50m }];
create_clock -period 20.000 -name clk_50m -waveform {0.000 10.000} [get_ports { clk_50m }];

## Switches (SW1 = Return to Menu, SW2 = Restart Game, Bank 14)
set_property -dict { PACKAGE_PIN P9  IOSTANDARD LVCMOS33 } [get_ports { sw[0] }];
set_property -dict { PACKAGE_PIN R7  IOSTANDARD LVCMOS33 } [get_ports { sw[1] }];
set_false_path -from [get_ports { sw[*] }];

## 4x4 Matrix Keypad (Bank 14: ROW1..4 outputs, COL1..4 pulled-up inputs)
set_property -dict { PACKAGE_PIN R13 IOSTANDARD LVCMOS33 } [get_ports { kp_row[0] }];
set_property -dict { PACKAGE_PIN T13 IOSTANDARD LVCMOS33 } [get_ports { kp_row[1] }];
set_property -dict { PACKAGE_PIN P13 IOSTANDARD LVCMOS33 } [get_ports { kp_row[2] }];
set_property -dict { PACKAGE_PIN N12 IOSTANDARD LVCMOS33 } [get_ports { kp_row[3] }];

set_property -dict { PACKAGE_PIN R11 IOSTANDARD LVCMOS33 } [get_ports { kp_col[0] }];
set_property -dict { PACKAGE_PIN P11 IOSTANDARD LVCMOS33 } [get_ports { kp_col[1] }];
set_property -dict { PACKAGE_PIN R12 IOSTANDARD LVCMOS33 } [get_ports { kp_col[2] }];
set_property -dict { PACKAGE_PIN T12 IOSTANDARD LVCMOS33 } [get_ports { kp_col[3] }];
set_false_path -from [get_ports { kp_col[*] }];
set_false_path -to   [get_ports { kp_row[*] }];

## Status LEDs (LED1=MMCM Locked, LED2=NMI Heartbeat, LED3..4=game_sel, Active-High Bank 34)
set_property -dict { PACKAGE_PIN M5  IOSTANDARD LVCMOS33 } [get_ports { led[0] }];
set_property -dict { PACKAGE_PIN M4  IOSTANDARD LVCMOS33 } [get_ports { led[1] }];
set_property -dict { PACKAGE_PIN M1  IOSTANDARD LVCMOS33 } [get_ports { led[2] }];
set_property -dict { PACKAGE_PIN M2  IOSTANDARD LVCMOS33 } [get_ports { led[3] }];
set_false_path -to [get_ports { led[*] }];

## VGA Sync Signals (Bank 14)
set_property -dict { PACKAGE_PIN T14 IOSTANDARD LVCMOS33 } [get_ports { vga_hs }];
set_property -dict { PACKAGE_PIN N13 IOSTANDARD LVCMOS33 } [get_ports { vga_vs }];

## VGA Red 4-bit Resistor DAC (Bank 14: R0=4.02k, R1=2k, R2=1k, R3=510)
set_property -dict { PACKAGE_PIN M15 IOSTANDARD LVCMOS33 } [get_ports { vga_r[0] }];
set_property -dict { PACKAGE_PIN M16 IOSTANDARD LVCMOS33 } [get_ports { vga_r[1] }];
set_property -dict { PACKAGE_PIN M14 IOSTANDARD LVCMOS33 } [get_ports { vga_r[2] }];
set_property -dict { PACKAGE_PIN M12 IOSTANDARD LVCMOS33 } [get_ports { vga_r[3] }];

## VGA Green 4-bit Resistor DAC (Bank 14: G0=4.02k, G1=2k, G2=1k, G3=510)
set_property -dict { PACKAGE_PIN N16 IOSTANDARD LVCMOS33 } [get_ports { vga_g[0] }];
set_property -dict { PACKAGE_PIN P15 IOSTANDARD LVCMOS33 } [get_ports { vga_g[1] }];
set_property -dict { PACKAGE_PIN P16 IOSTANDARD LVCMOS33 } [get_ports { vga_g[2] }];
set_property -dict { PACKAGE_PIN P14 IOSTANDARD LVCMOS33 } [get_ports { vga_g[3] }];

## VGA Blue 4-bit Resistor DAC (Bank 14: B0=4.02k, B1=2k, B2=1k, B3=510)
set_property -dict { PACKAGE_PIN N14 IOSTANDARD LVCMOS33 } [get_ports { vga_b[0] }];
set_property -dict { PACKAGE_PIN R16 IOSTANDARD LVCMOS33 } [get_ports { vga_b[1] }];
set_property -dict { PACKAGE_PIN R15 IOSTANDARD LVCMOS33 } [get_ports { vga_b[2] }];
set_property -dict { PACKAGE_PIN T15 IOSTANDARD LVCMOS33 } [get_ports { vga_b[3] }];

set_false_path -to [get_ports { vga_hs vga_vs vga_r[*] vga_g[*] vga_b[*] }];

## Configuration & W25Q64 SPI Flash Settings (CFGBVS = +3.3V on A7 V1.1)
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
set_property BITSTREAM.CONFIG.CONFIGRATE 50 [current_design]
set_property BITSTREAM.CONFIG.SPI_BUSWIDTH 4 [current_design]
