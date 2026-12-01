# Milestone Bitstreams (`A7 V1.1` / `XC7A35T-1FTG256I`)

本目录用于集中归档各阶段验证通过的可下载比特流（`.bit` 为 JTAG 下载文件，`.bin` 为板载 `W25Q64` SPIx4 固化文件）。

| 文件 | 阶段 | 功能与验收说明 |
| :--- | :--- | :--- |
| `01_vga_colorbar.bit` / `.bin` | Stage 0（基准验证） | 验证 `A7 V1.1` `50MHz` 时钟、`MMCME2_BASE (25.157MHz)` 及 `J1` VGA 640×480@60Hz RGB444 通路；`SW1/SW2` 切换 4 种彩带测试图，`LED1` 锁相常亮、`LED2` 闪烁。 |
| `02_nes_stage1_demo.bit` / `.bin` | Stage 1（NES 画面验证） | 基于 `fpga_nes` 移植至 `XC7A35T`（100MHz 系统时钟 + 12-bit RGB444 调色板），内置开源 6502 测试 ROM（天空/云朵/砖块/问号块及 VBlank NMI 动态精灵）。`LED1` 常亮=MMCM 锁定，`LED2` 闪烁=PPU NMI 活跃，`SW1` 拨动触发主机复位。 |
