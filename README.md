# EDA_TECH Final Project - A7 V1.1 FPGA Super Mario + BLE Controller

目标开发板：`A7 V1.1`（Xilinx Artix-7 `XC7A35T-1FTG256I`，50MHz 时钟，无外置 DDR，板载 225KB BRAM / 8MB `W25Q64` / RGB444 VGA / 4×4 矩阵键盘 / `TLC7528` 8-bit DAC）。

## 当前结构
- `src/`：RTL 源码（当前已完成 Stage 0 VGA 彩条验证工程）
- `xdc/`：[a7_vga.xdc](xdc/a7_vga.xdc) 管脚与时钟约束
- `sim/`：Verilog 仿真测试平台
- `vivado_proj/`：Vivado 2023.2 工程（可通过 `build.tcl` 一键重建编译）
- `bitstreams/`：各阶段里程碑 bit 流归档（见 `bitstreams/README.md`）

## 快速编译
```bash
/opt/Xilinx/Vivado/2023.2/bin/vivado -mode batch -nojournal -nolog -source build.tcl
```
