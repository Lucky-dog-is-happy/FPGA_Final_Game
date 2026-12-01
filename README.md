# EDA_TECH Final Project - A7 V1.1 FPGA Super Mario + BLE Controller

目标开发板：`A7 V1.1`（Xilinx Artix-7 `XC7A35T-1FTG256I`，50MHz 时钟，无外置 DDR，板载 225KB BRAM / 8MB `W25Q64` / RGB444 VGA / 4×4 矩阵键盘 / `TLC7528` 8-bit DAC）。

## 当前结构
- `src/`：
  - `a7_nes_top.v` + `src/nes/`：Stage 1 NES 核心（移植自 BSD 开源 `brianbennett/fpga_nes`，已适配 100MHz MMCM、片内 BRAM ROM 初始化、VESA 负极性同步及 12-bit RGB444 调色板）
  - `vga_colorbar_top.v` / `vga_timing.v` / `vga_pattern.v`：Stage 0 VGA 彩条基准源码
- `scripts/`：
  - `nes2mem.py`：将 NROM (Mapper 0) `.nes` 文件转换为 `rom/prg_rom.mem`、`rom/chr_rom.mem` 和 `src/nes/cart/rom_cfg.vh`
  - `make_demo_rom.py`：生成无版权测试 ROM（`rom/demo_test.nes`）
- `rom/`：`prg_rom.mem`、`chr_rom.mem`（默认内置测试 ROM；原始 `.nes` 文件已被 `.gitignore` 忽略）
- `xdc/`：[a7_vga.xdc](xdc/a7_vga.xdc) 管脚与时钟约束
- `sim/`：`tb_vga_colorbar.v`（Stage 0）、`tb_a7_nes.v`（Stage 1）
- `vivado_proj/`：Vivado 2023.2 工程（`A7_NES_Mario.xpr` / `A7_VGA_ColorBar.xpr`）
- `bitstreams/`：各阶段里程碑 bit 流归档（见 `bitstreams/README.md`）

## 烧录原版《超级马里奥兄弟》ROM 步骤
1. 将合法获取的 NROM 版 `.nes` 文件（如 `mario.nes`，32KB PRG + 8KB CHR）转换并写入 BRAM 初始化文件：
   ```bash
   python3 scripts/nes2mem.py /path/to/mario.nes
   ```
2. 重新综合生成比特流：
   ```bash
   /opt/Xilinx/Vivado/2023.2/bin/vivado -mode batch -nojournal -nolog -source build.tcl
   ```
3. 将生成的 `output/a7_nes_top.bit` 下载到 `A7 V1.1`，并归档至 `bitstreams/`。
