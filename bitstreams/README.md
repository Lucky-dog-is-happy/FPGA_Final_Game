# Milestone Bitstreams (`A7 V1.1` / `XC7A35T-1FTG256I`)

本目录用于集中归档各阶段验证通过的可下载比特流（`.bit` 为 JTAG 下载文件，`.bin` 为板载 `W25Q64` SPIx4 固化文件）。

| 文件 | 阶段 | 功能与验收说明 |
| :--- | :--- | :--- |
| `01_vga_colorbar.bit` / `.bin` | Stage 0（基准验证） | 验证 `A7 V1.1` `50MHz` 时钟、`MMCME2_BASE (25.157MHz)` 及 `J1` VGA 640×480@60Hz RGB444 通路；`SW1/SW2` 切换 4 种彩带测试图，`LED1` 锁相常亮、`LED2` 闪烁。 |
