# FPGA_Final_Game (`A7 V1.1` / `XC7A35T-1FTG256I`)

基于 Xilinx Artix-7 (`XC7A35T-1FTG256I`, `A7 V1.1` 开发板) 的 FPGA 复古游戏主机与蓝牙手柄控制系统工程。

## 工程结构
- `src/`：
  - `a7_nes_top.v` + `src/nes/`：NES 硬件内核（基于 BSD 开源 `brianbennett/fpga_nes` 移植），支持 100MHz MMCM、片内 BRAM 4 槽位合卡切换（`$5000` 寄存器）、12-bit RGB444 VGA 输出、以及板载 `4×4` 矩阵键盘手柄模拟（[keypad_4x4_nes.v](src/nes/input/keypad_4x4_nes.v)）
  - `vga_colorbar_top.v` / `vga_timing.v` / `vga_pattern.v`：Stage 0 VGA 640×480@60Hz 彩条基准工程
- `scripts/`：
  - `nes2mem.py`：将单个 NROM (Mapper 0) `.nes` 转换为 `rom/prg_rom.mem`、`rom/chr_rom.mem` 和 `src/nes/cart/rom_cfg.vh`
  - `make_demo_rom.py`：生成无版权开源 6502 演示测试 ROM（`rom/demo_test.nes`）
  - `make_menu_rom.py`：生成交互式开机选游戏菜单 ROM（`rom/menu_rom.nes`，Slot 0）
  - `pack_3in1.py`：打包 Slot 0（菜单）+ Slot 1~3（本地 NROM 游戏）为 128KB PRG + 32KB CHR 统一 BRAM 初始化文件
  - `build_mario_bit.sh`：一键转换单款 `.nes` 并用 Vivado 2023.2 编译归档
- `xdc/`：[a7_vga.xdc](xdc/a7_vga.xdc) 管脚与时序约束
- `sim/`：`tb_vga_colorbar.v`、`tb_a7_nes.v`、`tb_a7_3in1.v`
- `vivado_proj/`：Vivado 2023.2 工程文件
- `bitstreams/`：开源基准与演示比特流（`01_vga_colorbar.*`、`02_nes_stage1_demo.*`）；商业 ROM 及其衍生 `.mem`/`.bit` 已通过 `.gitignore` 忽略。

## 从零本地复现构建
1. **单款无版权演示版**（生成 `demo_test.nes` 并导出 `.mem`）：
   ```bash
   python3 scripts/make_demo_rom.py
   python3 scripts/nes2mem.py rom/demo_test.nes
   /opt/Xilinx/Vivado/2023.2/bin/vivado -mode batch -nojournal -nolog -source build.tcl
   ```
2. **3 合 1 开机选单版**（需自行在 `rom/` 放入合法 NROM 游戏 ROM，随后打包并编译）：
   ```bash
   python3 scripts/make_menu_rom.py
   python3 scripts/pack_3in1.py
   /opt/Xilinx/Vivado/2023.2/bin/vivado -mode batch -nojournal -nolog -source build.tcl
   ```
