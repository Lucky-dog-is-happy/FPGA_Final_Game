#!/usr/bin/env python3
"""
Generate a clean, copyright-free NROM-256 (32KB PRG + 8KB CHR, Vertical Mirroring)
NES test ROM (rom/demo_test.nes) that exercises:
  - 6502 reset vector ($FFFC/$FFFD) and main loop
  - PPU initialization ($2000/$2001), palette ($3F00), nametable tiles ($2000)
  - OAM Sprite DMA ($4014) and VBlank NMI ($FFFA/$FFFB) animation
Displays a Mario-themed sky/bricks/question-blocks scene with a moving character sprite.
"""

import os


def encode_tile(rows):
    """Convert 8x8 list of strings using '.', '1', '2', '3' into 16-byte NES 2bpp CHR tile."""
    plane0 = bytearray(8)
    plane1 = bytearray(8)
    char_map = {'.': 0, '1': 1, '2': 2, '3': 3}
    for y in range(8):
        row = rows[y]
        b0 = 0
        b1 = 0
        for x in range(8):
            val = char_map[row[x]]
            bit = 7 - x
            if val & 1:
                b0 |= (1 << bit)
            if val & 2:
                b1 |= (1 << bit)
        plane0[y] = b0
        plane1[y] = b1
    return bytes(plane0 + plane1)


def main():
    script_dir = os.path.dirname(os.path.abspath(__file__))
    root_dir = os.path.dirname(script_dir)
    out_nes = os.path.join(root_dir, "rom", "demo_test.nes")
    os.makedirs(os.path.dirname(out_nes), exist_ok=True)

    # -------------------------------------------------------------------------
    # 1. Build 8KB CHR-ROM with 5 clean 8x8 2bpp tiles
    # -------------------------------------------------------------------------
    chr_rom = bytearray(8192)

    # Tile 0: Sky (solid color 0)
    tile0 = encode_tile(["........"] * 8)

    # Tile 1: Brick ground block
    tile1 = encode_tile([
        "33333333",
        "22212221",
        "22212221",
        "33333333",
        "21222122",
        "21222122",
        "33333333",
        "11111111",
    ])

    # Tile 2: Question block
    tile2 = encode_tile([
        "33333333",
        "32222223",
        "32111123",
        "32221123",
        "32211223",
        "32222223",
        "32211223",
        "33333333",
    ])

    # Tile 3: Cloud / Hill pattern
    tile3 = encode_tile([
        "..3333..",
        ".333333.",
        "33333333",
        "33333333",
        "33333333",
        ".333333.",
        "..3333..",
        "........",
    ])

    # Tile 4: Simple character / mushroom sprite (for OAM)
    tile4 = encode_tile([
        "..2222..",
        ".223322.",
        "22333322",
        "22222222",
        ".111111.",
        ".131131.",
        ".111111.",
        "..1111..",
    ])

    tiles = [tile0, tile1, tile2, tile3, tile4]
    for i, t in enumerate(tiles):
        chr_rom[i * 16 : (i + 1) * 16] = t

    # -------------------------------------------------------------------------
    # 2. Assemble minimal 6502 PRG-ROM (32KB mapped at $8000-$FFFF)
    # -------------------------------------------------------------------------
    prg = bytearray([0xEA] * 32768)  # fill with NOP

    def put(addr, bs):
        off = addr - 0x8000
        prg[off : off + len(bs)] = bs

    # Palette table at $8200 (32 bytes: 16 BG + 16 Sprite)
    palette = bytes([
        0x22, 0x16, 0x27, 0x0F,  # BG0: Sky blue, brick red, gold, black
        0x22, 0x20, 0x21, 0x0F,  # BG1: Sky blue, white cloud, light blue, black
        0x22, 0x1A, 0x2A, 0x0F,  # BG2: Greens
        0x22, 0x28, 0x38, 0x0F,  # BG3: Yellows
        0x22, 0x37, 0x16, 0x20,  # SP0: Skin, red, white
        0x22, 0x16, 0x27, 0x20,
        0x22, 0x1A, 0x2A, 0x20,
        0x22, 0x12, 0x22, 0x20,
    ])
    put(0x8200, palette)

    # Reset code at $8000
    # Zero-page $00 = sprite X, $01 = sprite Y, $02 = dir
    # OAM buffer at $0200..$02FF
    code = bytearray()
    # SEI; CLD; LDX #$FF; TXS
    code += bytes([0x78, 0xD8, 0xA2, 0xFF, 0x9A])
    # LDA #$00; STA $2000; STA $2001 (disable NMI & rendering)
    code += bytes([0xA9, 0x00, 0x8D, 0x00, 0x20, 0x8D, 0x01, 0x20])

    # Wait 2 VBlanks: BIT $2002 (wait high), twice
    for _ in range(2):
        loop_off = len(code)
        code += bytes([0x2C, 0x02, 0x20, 0x10, 0xFB])  # BIT $2002; BPL -5

    # Clear OAM buffer $0200..$02FF to $FE (off-screen)
    code += bytes([0xA2, 0x00, 0xA9, 0xFE])
    clr_oam = len(code)
    code += bytes([0x9D, 0x00, 0x02, 0xE8, 0xD0, 0xFA])  # STA $0200,X; INX; BNE -6

    # Load 32-byte palette to $3F00
    code += bytes([0x2C, 0x02, 0x20])                    # BIT $2002
    code += bytes([0xA9, 0x3F, 0x8D, 0x06, 0x20])        # LDA #$3F; STA $2006
    code += bytes([0xA9, 0x00, 0x8D, 0x06, 0x20])        # LDA #$00; STA $2006
    code += bytes([0xA2, 0x00])                          # LDX #$00
    pal_loop = len(code)
    code += bytes([0xBD, 0x00, 0x82, 0x8D, 0x07, 0x20])  # LDA $8200,X; STA $2007
    code += bytes([0xE8, 0xE0, 0x20, 0xD0, 0xF5])        # INX; CPX #$20; BNE -11

    # Clear Nametable 0 ($2000..$23FF) to tile 0 (sky)
    code += bytes([0x2C, 0x02, 0x20])                    # BIT $2002
    code += bytes([0xA9, 0x20, 0x8D, 0x06, 0x20])        # PPU addr $2000
    code += bytes([0xA9, 0x00, 0x8D, 0x06, 0x20])
    code += bytes([0xA0, 0x04, 0xA2, 0x00, 0xA9, 0x00])  # LDY #$04; LDX #$00; LDA #$00
    nt_clr = len(code)
    code += bytes([0x8D, 0x07, 0x20, 0xE8, 0xD0, 0xFA])  # STA $2007; INX; BNE -6
    code += bytes([0x88, 0xD0, 0xF7])                    # DEY; BNE -9

    # Draw clouds at row 5 ($20A0 + offset): 3 clouds with tile 3
    for addr in (0x20A5, 0x20A6, 0x20B4, 0x20B5, 0x20C6):
        code += bytes([0xA9, (addr >> 8) & 0xFF, 0x8D, 0x06, 0x20])
        code += bytes([0xA9, addr & 0xFF, 0x8D, 0x06, 0x20])
        code += bytes([0xA9, 0x03, 0x8D, 0x07, 0x20])

    # Draw Question blocks row 16 ($2200 + 8..20)
    code += bytes([0xA9, 0x22, 0x8D, 0x06, 0x20, 0xA9, 0x0A, 0x8D, 0x06, 0x20])
    for t in (0x01, 0x02, 0x01, 0x02, 0x01):
        code += bytes([0xA9, t, 0x8D, 0x07, 0x20])

    # Draw brick floor rows 26..27 ($2340..$237F, 64 tiles of tile 1)
    code += bytes([0xA9, 0x23, 0x8D, 0x06, 0x20, 0xA9, 0x40, 0x8D, 0x06, 0x20])
    code += bytes([0xA2, 0x40, 0xA9, 0x01])
    flr_loop = len(code)
    code += bytes([0x8D, 0x07, 0x20, 0xCA, 0xD0, 0xFA])  # STA $2007; DEX; BNE -6

    # Set attributes for clouds (palette 1) in $23C8..$23CF
    code += bytes([0xA9, 0x23, 0x8D, 0x06, 0x20, 0xA9, 0xC8, 0x8D, 0x06, 0x20])
    code += bytes([0xA2, 0x08, 0xA9, 0x55])
    attr_loop = len(code)
    code += bytes([0x8D, 0x07, 0x20, 0xCA, 0xD0, 0xFA])

    # Initialize sprite 0 at ($00=40, $01=199, tile=4, attr=0)
    code += bytes([0xA9, 0x28, 0x85, 0x00])              # LDA #$28; STA $00 (X=40)
    code += bytes([0xA9, 0xC7, 0x85, 0x01])              # LDA #$C7; STA $01 (Y=199, above row 26)
    code += bytes([0xA9, 0x01, 0x85, 0x02])              # LDA #$01; STA $02 (dir=+1)
    code += bytes([0xA5, 0x01, 0x8D, 0x00, 0x02])        # OAM[0].Y
    code += bytes([0xA9, 0x04, 0x8D, 0x01, 0x02])        # OAM[0].Tile = 4
    code += bytes([0xA9, 0x00, 0x8D, 0x02, 0x02])        # OAM[0].Attr = 0
    code += bytes([0xA5, 0x00, 0x8D, 0x03, 0x02])        # OAM[0].X

    # Reset scroll ($2005 = 0, 0)
    code += bytes([0xA9, 0x00, 0x8D, 0x05, 0x20, 0x8D, 0x05, 0x20])
    # Enable NMI + BG + Sprites ($2000 = $80, $2001 = $1E)
    code += bytes([0xA9, 0x80, 0x8D, 0x00, 0x20])
    code += bytes([0xA9, 0x1E, 0x8D, 0x01, 0x20])

    # Forever loop: JMP self
    jmp_addr = 0x8000 + len(code)
    code += bytes([0x4C, jmp_addr & 0xFF, (jmp_addr >> 8) & 0xFF])
    put(0x8000, code)

    # NMI Handler at $8300: DMA OAM ($0200), update X position bouncing between 24..224
    nmi = bytearray()
    nmi += bytes([0xA9, 0x00, 0x8D, 0x03, 0x20])         # STA $2003 (OAM addr 0)
    nmi += bytes([0xA9, 0x02, 0x8D, 0x14, 0x40])         # STA $4014 (OAM DMA from $0200)
    nmi += bytes([0xA9, 0x00, 0x8D, 0x05, 0x20, 0x8D, 0x05, 0x20])  # reset scroll
    # Move X: LDA $00; CLC; ADC $02; STA $00; STA $0203
    nmi += bytes([0xA5, 0x00, 0x18, 0x65, 0x02, 0x85, 0x00, 0x8D, 0x03, 0x02])
    # If X == 224 ($E0), dir = -1 ($FF); if X == 24 ($18), dir = +1 ($01)
    nmi += bytes([0xC9, 0xE0, 0xD0, 0x04, 0xA9, 0xFF, 0x85, 0x02])
    nmi += bytes([0xC9, 0x18, 0xD0, 0x04, 0xA9, 0x01, 0x85, 0x02])
    nmi += bytes([0x40])  # RTI
    put(0x8300, nmi)

    # Vectors at $FFFA-$FFFF
    put(0xFFFA, bytes([0x00, 0x83]))  # NMI -> $8300
    put(0xFFFC, bytes([0x00, 0x80]))  # RESET -> $8000
    put(0xFFFE, bytes([0x00, 0x83]))  # IRQ -> $8300

    # Write iNES file: 16B header (PRG=2x16KB, CHR=1x8KB, Vertical Mirroring=1)
    header = bytes([
        0x4E, 0x45, 0x53, 0x1A,  # "NES\x1a"
        0x02,                    # 2 * 16KB PRG = 32KB
        0x01,                    # 1 * 8KB CHR = 8KB
        0x01,                    # Vertical mirroring, Mapper 0
        0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
    ])
    with open(out_nes, "wb") as f:
        f.write(header + prg + chr_rom)

    print(f"Generated copyright-free NROM-256 test ROM: {out_nes} ({len(header) + len(prg) + len(chr_rom)} bytes)")


if __name__ == "__main__":
    main()
