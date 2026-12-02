# Milestone Bitstreams (`A7 V1.1` / `XC7A35T-1FTG256I`)

本目录用于集中归档各阶段验证通过的可下载比特流（`.bit` 为 JTAG 下载文件，`.bin` 为板载 `W25Q64` SPIx4 固化文件）。

| 文件 | 阶段 | 功能与验收说明 |
| :--- | :--- | :--- |
| `01_vga_colorbar.bit` / `.bin` | Stage 0（基准验证） | 验证 `A7 V1.1` `50MHz` 时钟、`MMCME2_BASE (25.157MHz)` 及 `J1` VGA 640×480@60Hz RGB444 通路；`SW1/SW2` 切换 4 种彩带测试图，`LED1` 锁相常亮、`LED2` 闪烁。 |
| `02_nes_stage1_demo.bit` / `.bin` | Stage 1（演示 ROM） | 基于 `fpga_nes` 移植至 `XC7A35T`（100MHz 系统时钟 + 12-bit RGB444 调色板），内置开源 6502 测试 ROM。 |
| `03_nes_mario_official.bit` / `.bin` | Stage 1（单游戏马里奥） | 单款《超级马里奥兄弟》NROM-256 比特流。 |
| `04_nes_3in1_menu.bit` / `.bin` | **Plan A（3 合 1 开机选单）** | **单比特流内置开机选单 + 3 款游戏（1. 超级马里奥 / 2. 坦克大战 / 3. 炸弹人）+ 板载 4×4 矩阵键盘直接试玩**。`SW1` 拨动返回菜单，`SW2` 重启当前游戏，`LED3..4` 指示当前槽位。 |
