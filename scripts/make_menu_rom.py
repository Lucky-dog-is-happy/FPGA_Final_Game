#!/usr/bin/env python3
"""
Generate a clean, interactive NES Multicart Boot Menu ROM (rom/menu_rom.nes)
for Slot 0 (16KB PRG + 8KB CHR, Vertical Mirroring).

Controls:
  - UP / DOWN : Move cursor between games 1..3
  - A / START : Write selected game ID (1..3) to $5000 to boot selected game
"""

import os


# Compact 8x8 1bpp bitmap font for ASCII 0x20..0x5F (uppercase + digits + symbols)
FONT_8X8 = {
    ' ': [0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00],
    '-': [0x00,0x00,0x00,0x7E,0x00,0x00,0x00,0x00],
    '.': [0x00,0x00,0x00,0x00,0x00,0x18,0x18,0x00],
    '/': [0x00,0x06,0x0C,0x18,0x30,0x60,0x40,0x00],
    ':': [0x00,0x18,0x18,0x00,0x18,0x18,0x00,0x00],
    '=': [0x00,0x00,0x7E,0x00,0x7E,0x00,0x00,0x00],
    '>': [0x00,0x60,0x30,0x18,0x30,0x60,0x00,0x00],
    '0': [0x3C,0x66,0x6E,0x76,0x66,0x66,0x3C,0x00],
    '1': [0x18,0x38,0x18,0x18,0x18,0x18,0x7E,0x00],
    '2': [0x3C,0x66,0x06,0x1C,0x30,0x60,0x7E,0x00],
    '3': [0x3C,0x66,0x06,0x1C,0x06,0x66,0x3C,0x00],
    '4': [0x0C,0x1C,0x3C,0x6C,0x7E,0x0C,0x0C,0x00],
    '5': [0x7E,0x60,0x7C,0x06,0x06,0x66,0x3C,0x00],
    '6': [0x1C,0x30,0x60,0x7C,0x66,0x66,0x3C,0x00],
    '7': [0x7E,0x66,0x06,0x0C,0x18,0x18,0x18,0x00],
    '8': [0x3C,0x66,0x66,0x3C,0x66,0x66,0x3C,0x00],
    '9': [0x3C,0x66,0x66,0x3E,0x06,0x0C,0x38,0x00],
    'A': [0x18,0x3C,0x66,0x66,0x7E,0x66,0x66,0x00],
    'B': [0x7C,0x66,0x66,0x7C,0x66,0x66,0x7C,0x00],
    'C': [0x3C,0x66,0x60,0x60,0x60,0x66,0x3C,0x00],
    'D': [0x78,0x6C,0x66,0x66,0x66,0x6C,0x78,0x00],
    'E': [0x7E,0x60,0x60,0x7C,0x60,0x60,0x7E,0x00],
    'F': [0x7E,0x60,0x60,0x7C,0x60,0x60,0x60,0x00],
    'G': [0x3C,0x66,0x60,0x6E,0x66,0x66,0x3E,0x00],
    'H': [0x66,0x66,0x66,0x7E,0x66,0x66,0x66,0x00],
    'I': [0x3C,0x18,0x18,0x18,0x18,0x18,0x3C,0x00],
    'J': [0x1E,0x0C,0x0C,0x0C,0x6C,0x6C,0x38,0x00],
    'K': [0x66,0x6C,0x78,0x70,0x78,0x6C,0x66,0x00],
    'L': [0x60,0x60,0x60,0x60,0x60,0x60,0x7E,0x00],
    'M': [0x63,0x77,0x7F,0x6B,0x63,0x63,0x63,0x00],
    'N': [0x66,0x76,0x7E,0x7E,0x6E,0x66,0x66,0x00],
    'O': [0x3C,0x66,0x66,0x66,0x66,0x66,0x3C,0x00],
    'P': [0x7C,0x66,0x66,0x7C,0x60,0x60,0x60,0x00],
    'Q': [0x3C,0x66,0x66,0x66,0x6A,0x6C,0x36,0x00],
    'R': [0x7C,0x66,0x66,0x7C,0x6C,0x66,0x66,0x00],
    'S': [0x3C,0x66,0x60,0x3C,0x06,0x66,0x3C,0x00],
    'T': [0x7E,0x18,0x18,0x18,0x18,0x18,0x18,0x00],
    'U': [0x66,0x66,0x66,0x66,0x66,0x66,0x3C,0x00],
    'V': [0x66,0x66,0x66,0x66,0x66,0x3C,0x18,0x00],
    'W': [0x63,0x63,0x63,0x6B,0x7F,0x77,0x63,0x00],
    'X': [0x66,0x66,0x3C,0x18,0x3C,0x66,0x66,0x00],
    'Y': [0x66,0x66,0x66,0x3C,0x18,0x18,0x18,0x00],
    'Z': [0x7E,0x06,0x0C,0x18,0x30,0x60,0x7E,0x00],
}


class Asm6502:
    """Minimal two-pass 6502 assembler supporting labels and relative branches."""

    def __init__(self, org=0xC000):
        self.org = org
        self.ops = []
        self.labels = {}

    def label(self, name):
        self.ops.append(("LABEL", name))

    def db(self, *vals):
        for v in vals:
            self.ops.append(("BYTES", [v & 0xFF]))

    def text(self, s):
        self.ops.append(("BYTES", [ord(c) for c in s]))

    def emit(self, *bs):
        self.ops.append(("BYTES", list(bs)))

    def _abs(self, opcode, target):
        self.ops.append(("ABS", opcode, target))

    def _rel(self, opcode, target):
        self.ops.append(("REL", opcode, target))

    # Instructions
    def sei(self): self.emit(0x78)
    def cld(self): self.emit(0xD8)
    def rti(self): self.emit(0x40)
    def rts(self): self.emit(0x60)
    def txs(self): self.emit(0x9A)
    def inx(self): self.emit(0xE8)
    def dex(self): self.emit(0xCA)
    def dey(self): self.emit(0x88)
    def lda_imm(self, v): self.emit(0xA9, v & 0xFF)
    def ldx_imm(self, v): self.emit(0xA2, v & 0xFF)
    def ldy_imm(self, v): self.emit(0xA0, v & 0xFF)
    def lda_zp(self, a): self.emit(0xA5, a & 0xFF)
    def sta_zp(self, a): self.emit(0x85, a & 0xFF)
    def cmp_imm(self, v): self.emit(0xC9, v & 0xFF)
    def cpx_imm(self, v): self.emit(0xE0, v & 0xFF)
    def and_imm(self, v): self.emit(0x29, v & 0xFF)
    def eor_zp(self, a): self.emit(0x45, a & 0xFF)
    def and_zp(self, a): self.emit(0x25, a & 0xFF)
    def asl_a(self): self.emit(0x0A)
    def rol_zp(self, a): self.emit(0x26, a & 0xFF)
    def clc(self): self.emit(0x18)
    def adc_imm(self, v): self.emit(0x69, v & 0xFF)
    def lda_abs(self, t): self._abs(0xAD, t)
    def lda_absx(self, t): self._abs(0xBD, t)
    def sta_abs(self, t): self._abs(0x8D, t)
    def sta_absx(self, t): self._abs(0x9D, t)
    def bit_abs(self, t): self._abs(0x2C, t)
    def jmp(self, t): self._abs(0x4C, t)
    def jsr(self, t): self._abs(0x20, t)
    def bpl(self, t): self._rel(0x10, t)
    def beq(self, t): self._rel(0xF0, t)
    def bne(self, t): self._rel(0xD0, t)

    def link(self):
        pc = self.org
        for op in self.ops:
            if op[0] == "LABEL":
                self.labels[op[1]] = pc
            elif op[0] == "BYTES":
                pc += len(op[1])
            elif op[0] == "ABS":
                pc += 3
            elif op[0] == "REL":
                pc += 2

        out = bytearray()
        pc = self.org
        for op in self.ops:
            if op[0] == "LABEL":
                continue
            elif op[0] == "BYTES":
                out.extend(op[1])
                pc += len(op[1])
            elif op[0] == "ABS":
                addr = op[2] if isinstance(op[2], int) else self.labels[op[2]]
                out.extend([op[1], addr & 0xFF, (addr >> 8) & 0xFF])
                pc += 3
            elif op[0] == "REL":
                target = self.labels[op[2]]
                off = target - (pc + 2)
                if off < -128 or off > 127:
                    raise ValueError(f"Branch out of range to {op[2]}: {off}")
                out.extend([op[1], off & 0xFF])
                pc += 2
        return bytes(out)


def main():
    script_dir = os.path.dirname(os.path.abspath(__file__))
    root_dir = os.path.dirname(script_dir)
    out_nes = os.path.join(root_dir, "rom", "menu_rom.nes")
    os.makedirs(os.path.dirname(out_nes), exist_ok=True)

    # 1. Build 8KB CHR-ROM: ASCII tiles placed directly at tile index == ASCII code (0x20..0x5F)
    chr_rom = bytearray(8192)
    for ch, rows in FONT_8X8.items():
        tile_idx = ord(ch)
        off = tile_idx * 16
        # 2bpp: plane 0 = bitmap, plane 1 = 0 -> color index 1 (white/bright);
        # we also fill plane 1 for '>' (0x3E) so cursor uses highlight color 3.
        for y in range(8):
            chr_rom[off + y] = rows[y]
            chr_rom[off + 8 + y] = rows[y] if ch in ('>', '=') else 0x00

    # 2. Assemble 16KB PRG-ROM mapped at $C000-$FFFF
    a = Asm6502(org=0xC000)

    # Zero page variables:
    # $00 = cursor index (0, 1, 2)
    # $01 = current joypad byte {A, B, Sel, Start, Up, Down, Left, Right}
    # $02 = previous joypad byte
    # $03 = newly pressed buttons
    # $04 = nmi_ready flag
    ZP_CUR   = 0x00
    ZP_PAD   = 0x01
    ZP_PREV  = 0x02
    ZP_NEW   = 0x03
    ZP_NMI   = 0x04

    a.label("RESET")
    a.sei()
    a.cld()
    a.ldx_imm(0xFF)
    a.txs()
    a.lda_imm(0x00)
    a.sta_abs(0x2000)
    a.sta_abs(0x2001)

    a.label("WAIT_VB1")
    a.bit_abs(0x2002)
    a.bpl("WAIT_VB1")

    a.label("WAIT_VB2")
    a.bit_abs(0x2002)
    a.bpl("WAIT_VB2")

    # Clear OAM shadow $0200..$02FF to $FE
    a.ldx_imm(0x00)
    a.lda_imm(0xFE)
    a.label("CLR_OAM")
    a.sta_absx(0x0200)
    a.inx()
    a.bne("CLR_OAM")

    # Init vars
    a.lda_imm(0x00)
    a.sta_zp(ZP_CUR)
    a.sta_zp(ZP_PAD)
    a.sta_zp(ZP_PREV)
    a.sta_zp(ZP_NMI)

    # Load Palette ($3F00..$3F1F)
    a.bit_abs(0x2002)
    a.lda_imm(0x3F)
    a.sta_abs(0x2006)
    a.lda_imm(0x00)
    a.sta_abs(0x2006)
    a.ldx_imm(0x00)
    a.label("PAL_LOOP")
    a.lda_absx("PALETTE")
    a.sta_abs(0x2007)
    a.inx()
    a.cpx_imm(32)
    a.bne("PAL_LOOP")

    # Clear Nametable 0 ($2000..$23FF) with space (0x20)
    a.bit_abs(0x2002)
    a.lda_imm(0x20)
    a.sta_abs(0x2006)
    a.lda_imm(0x00)
    a.sta_abs(0x2006)
    a.ldy_imm(0x04)
    a.ldx_imm(0x00)
    a.lda_imm(0x20)
    a.label("NT_CLR")
    a.sta_abs(0x2007)
    a.inx()
    a.bne("NT_CLR")
    a.dey()
    a.bne("NT_CLR")

    # Clear attributes ($23C0..$23FF) to 0
    a.bit_abs(0x2002)
    a.lda_imm(0x23)
    a.sta_abs(0x2006)
    a.lda_imm(0xC0)
    a.sta_abs(0x2006)
    a.ldx_imm(64)
    a.lda_imm(0x00)
    a.label("ATTR_CLR")
    a.sta_abs(0x2007)
    a.dex()
    a.bne("ATTR_CLR")

    # Draw static menu lines
    def draw_str(row, col, text_label, length):
        ppu_addr = 0x2000 + row * 32 + col
        a.bit_abs(0x2002)
        a.lda_imm((ppu_addr >> 8) & 0xFF)
        a.sta_abs(0x2006)
        a.lda_imm(ppu_addr & 0xFF)
        a.sta_abs(0x2006)
        a.ldx_imm(0x00)
        lbl = f"STR_{text_label}"
        a.label(lbl)
        a.lda_absx(text_label)
        a.sta_abs(0x2007)
        a.inx()
        a.cpx_imm(length)
        a.bne(lbl)

    draw_str(4,  3, "TXT_BAR",   26)
    draw_str(5,  3, "TXT_TITLE", 26)
    draw_str(6,  3, "TXT_BAR",   26)
    draw_str(10, 6, "TXT_G1",    19)
    draw_str(12, 6, "TXT_G2",    19)
    draw_str(14, 6, "TXT_G3",    19)
    draw_str(19, 5, "TXT_H1",    22)
    draw_str(21, 5, "TXT_H2",    22)
    draw_str(23, 5, "TXT_H3",    22)

    # Set sprite 0 cursor '>' in OAM shadow ($0200..$0203)
    a.lda_imm(10 * 8 - 1)   # Y = row 10
    a.sta_abs(0x0200)
    a.lda_imm(ord('>'))     # Tile '>'
    a.sta_abs(0x0201)
    a.lda_imm(0x00)         # Palette 0
    a.sta_abs(0x0202)
    a.lda_imm(4 * 8)        # X = col 4
    a.sta_abs(0x0203)

    # Reset scroll and enable NMI + BG + Sprites
    a.lda_imm(0x00)
    a.sta_abs(0x2005)
    a.sta_abs(0x2005)
    a.lda_imm(0x80)
    a.sta_abs(0x2000)
    a.lda_imm(0x1E)
    a.sta_abs(0x2001)

    # Main Loop: wait NMI -> read joypad -> update cursor or launch game
    a.label("MAIN_LOOP")
    a.lda_imm(0x00)
    a.sta_zp(ZP_NMI)
    a.label("WAIT_NMI")
    a.lda_zp(ZP_NMI)
    a.beq("WAIT_NMI")

    a.jsr("READ_PAD")

    # Newly pressed = (prev ^ curr) & curr
    a.lda_zp(ZP_PREV)
    a.eor_zp(ZP_PAD)
    a.and_zp(ZP_PAD)
    a.sta_zp(ZP_NEW)

    # Check UP (bit 3 = $08 in big-endian shift: A=80, B=40, Sel=20, Start=10, Up=08, Down=04, L=02, R=01)
    a.lda_zp(ZP_NEW)
    a.and_imm(0x08)
    a.beq("CHK_DOWN")
    a.lda_zp(ZP_CUR)
    a.bne("DEC_CUR")
    a.lda_imm(0x02)
    a.sta_zp(ZP_CUR)
    a.jmp("CHK_LAUNCH")
    a.label("DEC_CUR")
    a.clc()
    a.adc_imm(0xFF)
    a.sta_zp(ZP_CUR)

    a.label("CHK_DOWN")
    a.lda_zp(ZP_NEW)
    a.and_imm(0x04)
    a.beq("CHK_LAUNCH")
    a.lda_zp(ZP_CUR)
    a.cmp_imm(0x02)
    a.bne("INC_CUR")
    a.lda_imm(0x00)
    a.sta_zp(ZP_CUR)
    a.jmp("CHK_LAUNCH")
    a.label("INC_CUR")
    a.clc()
    a.adc_imm(0x01)
    a.sta_zp(ZP_CUR)

    # Check A ($80) or START ($10)
    a.label("CHK_LAUNCH")
    a.lda_zp(ZP_NEW)
    a.and_imm(0x90)
    a.beq("UPD_SPR")
    # Write game_id = cursor + 1 (1, 2, or 3) to $5000 hardware switcher!
    a.lda_zp(ZP_CUR)
    a.clc()
    a.adc_imm(0x01)
    a.sta_abs(0x5000)

    a.label("UPD_SPR")
    a.ldx_zp_val = None
    # Y = (10 + cur * 2) * 8 - 1
    a.lda_zp(ZP_CUR)
    a.asl_a()
    a.clc()
    a.adc_imm(10)
    a.asl_a()
    a.asl_a()
    a.asl_a()
    a.clc()
    a.adc_imm(0xFF)
    a.sta_abs(0x0200)

    # prev = curr
    a.lda_zp(ZP_PAD)
    a.sta_zp(ZP_PREV)
    a.jmp("MAIN_LOOP")

    # Subroutine: Read Joypad 1 into ZP_PAD ($80=A, $40=B, $20=Sel, $10=Start, $08=Up, $04=Down, $02=L, $01=R)
    a.label("READ_PAD")
    a.lda_imm(0x01)
    a.sta_abs(0x4016)
    a.sta_zp(ZP_PAD)    # sentinel bit: stops after 8 shifts!
    a.lda_imm(0x00)
    a.sta_abs(0x4016)
    a.label("PAD_LOOP")
    a.lda_abs(0x4016)
    a.lsr_dummy = None
    a.emit(0x4A)        # LSR A (bit 0 -> Carry)
    a.rol_zp(ZP_PAD)    # Carry -> bit 0, bit 7 -> Carry
    a.bcc_ok = None
    a._rel(0x90, "PAD_LOOP")  # BCC PAD_LOOP
    a.rts()

    # NMI Handler: DMA OAM ($0200) and set ZP_NMI=1
    a.label("NMI")
    a.lda_imm(0x00)
    a.sta_abs(0x2003)
    a.lda_imm(0x02)
    a.sta_abs(0x4014)
    a.lda_imm(0x00)
    a.sta_abs(0x2005)
    a.sta_abs(0x2005)
    a.lda_imm(0x01)
    a.sta_zp(ZP_NMI)
    a.rti()

    # Data tables
    a.label("PALETTE")
    a.db(
        0x02, 0x20, 0x27, 0x28,  # BG0: Deep blue bg, white text, orange/yellow accents
        0x02, 0x20, 0x27, 0x28,
        0x02, 0x20, 0x27, 0x28,
        0x02, 0x20, 0x27, 0x28,
        0x02, 0x28, 0x27, 0x28,  # SP0: Yellow '>' cursor
        0x02, 0x20, 0x27, 0x28,
        0x02, 0x20, 0x27, 0x28,
        0x02, 0x20, 0x27, 0x28,
    )

    a.label("TXT_BAR");   a.text("==========================")
    a.label("TXT_TITLE"); a.text("  FPGA A7 MULTICART 3IN1  ")
    a.label("TXT_G1");    a.text("1. SUPER MARIO BROS")
    a.label("TXT_G2");    a.text("2. BATTLE CITY     ")
    a.label("TXT_G3");    a.text("3. BOMBERMAN       ")
    a.label("TXT_H1");    a.text("UP/DOWN : SELECT GAME ")
    a.label("TXT_H2");    a.text("A/START : LAUNCH      ")
    a.label("TXT_H3");    a.text("SW1     : BACK TO MENU")

    code_bytes = a.link()
    prg = bytearray([0xEA] * 16384)
    prg[:len(code_bytes)] = code_bytes

    nmi_addr = a.labels["NMI"]
    rst_addr = a.labels["RESET"]
    prg[0x3FFA:0x3FFC] = bytes([nmi_addr & 0xFF, (nmi_addr >> 8) & 0xFF])
    prg[0x3FFC:0x3FFE] = bytes([rst_addr & 0xFF, (rst_addr >> 8) & 0xFF])
    prg[0x3FFE:0x4000] = bytes([nmi_addr & 0xFF, (nmi_addr >> 8) & 0xFF])

    header = bytes([
        0x4E, 0x45, 0x53, 0x1A,
        0x01,  # 16KB PRG
        0x01,  # 8KB CHR
        0x01,  # Vertical mirroring, Mapper 0
        0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
    ])
    with open(out_nes, "wb") as f:
        f.write(header + prg + chr_rom)

    print(f"Generated interactive menu ROM: {out_nes} (code={len(code_bytes)}B, RESET=${rst_addr:04X}, NMI=${nmi_addr:04X})")


if __name__ == "__main__":
    main()
