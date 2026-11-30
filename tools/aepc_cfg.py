# dis816 configuration for AEPC.SYSTEM 2.04 (Applied Engineering, 1991)
NAME = 'AEPC.SYSTEM'
LOAD = ('AEPC.SYSTEM', 0x2000)          # your own copy, in the current directory
MOVES = [(0xA400, 0xA43A, 0x1400)]
INLINE = {0xBF00: 'mli', 0x4835: 'mli'}
# mailbox commands: table at $67BF, RTS dispatch (address - 1)
CMDS = {0xC0: 0x68A1, 0xC8: 0x67ED, 0xC1: 0x68D2, 0xC6: 0x68D2, 0xCA: 0x6907,
        0xC7: 0x687B, 0xCB: 0x690A, 0xC5: 0x6840, 0xCC: 0x6828, 0xC4: 0x68E1,
        0xAE: 0x204D}
ENTRIES = [0x2000, 0x215B, 0x20F0] + sorted(set(a + 1 for a in CMDS.values()))
WORDTAB = [(0x2EB2, 95, 'code', False), (0x2F70, 95, 'code', False)]
DATA = [(0x2003, 0x204E), (0x20E7, 0x20F0), (0x26C0, 0x302E), (0x67BF, 0x67E1)]
LABELS = {}
HW = {}

# Optional: addresses seen executing in EmuBuddy (EMUBUDDY_PCLOG=pclog.bin),
# with their flags, plus a dump of banks 0/1 taken while AEPC ran
# (EMUBUDDY_PCXPORT_DUMP65=mem65.bin). Only addresses where the dump still
# holds AEPC's own bytes are used: other programs share those addresses.
import os as _os
ENTRIES_STATE = []
if _os.path.exists('pclog.bin') and _os.path.exists('mem65.bin'):
    _log = open('pclog.bin', 'rb').read()
    _mem = open('mem65.bin', 'rb').read()
    _img = open(LOAD[0], 'rb').read()
    def _same(a):
        if 0x1400 <= a < 0x143A:
            return _mem[a] == _img[a - 0x1400 + 0xA400 - 0x2000]
        return 0x2000 <= a < 0x6C43 and all(_mem[a + k] == _img[a + k - 0x2000] for k in range(3))
    for _a in range(0x1400, 0x6C43):
        _f = _log[_a]
        if _f & 1 and _same(_a):
            ENTRIES_STATE.append((_a, (bool(_f & 8), bool(_f & 2), bool(_f & 4))))
SPECULATE = [(0x2000, 0x6C43), (0x6C43, 0xA43A)]

# ---- names ----
HW = {0xC000: 'KBD', 0xC010: 'KBDSTRB', 0xC025: 'KEYMODREG', 0xBF00: 'MLI',
      0xBF90: 'P8DATE', 0xBF91: 'P8DATE+1', 0xBF92: 'P8TIME', 0xBF93: 'P8TIME+1',
      0xCFFF: 'CLRROM', 0xFDED: 'COUT', 0xFC58: 'HOME', 0xFB6F: 'SETPWRC',
      0xCF00: 'PCX_PTR', 0xCF01: 'PCX_PTR+1', 0xCF02: 'PCX_PTR+2',
      0xCF03: 'PCX_DATA', 0xCF04: 'PCX_DATA_NI', 0xCF05: 'PCX_WIN2_HI',
      0xCF06: 'PCX_WIN2_MID', 0xCF0E: 'PCX_WIN1_HI', 0xCF0F: 'PCX_WIN1_MID',
      0xCF20: 'ISM', 0xCF21: 'ISM+1', 0xCF22: 'ISM+2', 0xCF23: 'ISM+3',
      0xCF24: 'ISM+4', 0xCF25: 'ISM+5', 0xCF26: 'ISM+6', 0xCF27: 'ISM+7',
      0xCF28: 'PCX_PIT0', 0xCF29: 'PCX_PIT1', 0xCF2A: 'PCX_PIT2', 0xCF2B: 'PCX_PIT3',
      0xCF2C: 'CRTC_IDX', 0xCF2D: 'CRTC_DATA', 0xCF2E: 'CGA_MODE', 0xCF2F: 'CGA_COLOR',
      0xCF30: 'PCX_CTL_CLR', 0xCF31: 'PCX_CTL_SET', 0xCF32: 'PCX_WAIT',
      0xCF34: 'PCX_PORT_LO', 0xCF35: 'PCX_PORT_HI', 0xCF36: 'PCX_MODKEYS'}
for _p in range(0x400):
    HW.setdefault(0xC800 + _p, 'PORT%03X' % _p)
HWEQU = {a: n for a, n in HW.items() if '+' not in n}

LABELS.update({
    0x2000: 'START', 0x204E: 'CMD_QUIT', 0x20F0: 'RUN', 0x210C: 'MAINLOOP',
    0x215B: 'IRQ', 0x21D5: 'IRQ_NOTOURS', 0x21FC: 'PORT_DISPATCH',
    0x2253: 'PORT_RD_NONE', 0x2255: 'PORT_WR_NONE',
    0x2AB2: 'PORT_INDEX', 0x2EB2: 'PORT_RD_TAB', 0x2F70: 'PORT_WR_TAB',
    0x3074: 'KBD_WR60', 0x3077: 'KBD_WR64', 0x3089: 'KBD_RD60', 0x308D: 'KBD_WR61',
    0x310A: 'KBD_RD61', 0x310E: 'KBD_RD62', 0x3124: 'KBD_RD64',
    0x313E: 'KBD_FEED', 0x3160: 'KBD_POLL',
    0x380F: 'CRTC_WR_IDX', 0x3816: 'CRTC_WR_DATA', 0x3826: 'CRTC_RD_DATA',
    0x382A: 'CGA_WR_MODE', 0x3889: 'CGA_WR_COLOR', 0x388D: 'CGA_RETRACE', 0x38AC: 'CGA_RD_STATUS',
    0x4028: 'HD_WR22', 0x402B: 'HD_RD22', 0x4061: 'HD_SERVICE',
    0x40B8: 'HD_SEEK', 0x4112: 'HD_MAP', 0x4187: 'HD_READ', 0x41B3: 'HD_WRITE',
    0x424A: 'TIMER_TICK', 0x4254: 'PIT_WR40', 0x4258: 'PIT_RD40', 0x425C: 'PIT_RD41',
    0x427F: 'PIT_WR42', 0x42CD: 'PIT_RD42', 0x42D1: 'PIT_WR43',
    0x4835: 'MLI_CALL', 0x49F4: 'PC_IRQ',
    0x4A8B: 'PIC_WR20', 0x4B09: 'PIC_RD20', 0x4B1E: 'PIC_WR21', 0x4B3E: 'PIC_RD21',
    0x4B5E: 'NMI_RDA0', 0x4B62: 'NMI_WRA0',
    0x4C09: 'DMA_WR_ADDR', 0x4C2C: 'DMA_RD_ADDR', 0x4C3E: 'DMA_WR_COUNT', 0x4C70: 'DMA_RD_COUNT',
    0x4CA1: 'DMA_WR08', 0x4CEE: 'DMA_RD08', 0x4D0B: 'DMA_WR_PAGE',
    0x50E4: 'FDC_WR3F2', 0x51F2: 'FDC_RD3F4', 0x51F6: 'FDC_WR3F4', 0x51FD: 'FDC_WR3F5',
    0x54E0: 'FDC_RD3F5', 0x5522: 'FDC_SERVICE',
    0x66D0: 'CLOCK_RD2C0', 0x670A: 'CGA_WR30', 0x678A: 'MBOX_POLL', 0x67BF: 'MBOX_TAB',
    0x6C43: 'INIT', 0x6E21: 'FIND_CARD',
})
BLOCKS = {
    0x2000: 'Entry: JMP to the start-up code at INIT ($6C43, overwritten later\nby the loaded drivers).',
    0x20F0: 'RUN: set up the subsystems, then the main loop.',
    0x210C: 'MAINLOOP: keyboard, CGA retrace, hard disk, mailbox, floppy, ...',
    0x215B: 'IRQ: the card stopped the V30 on a routed port access ($CF32 bit 7),\n'
            'or the card timer ticked ($CF32 bit 5). Returns C clear if ours.',
    0x21FC: 'PORT_DISPATCH: $74/$75 = $C800+port (dual-ported RAM of the port).\n'
            'PORT_INDEX (+$100 per port page) gives an even index; read handlers\n'
            'in PORT_RD_TAB (result in A, stored into the port), write handlers in\n'
            'PORT_WR_TAB (A = value written). 16-bit accesses ($CF31 bit 6) run\n'
            'twice, on port and port+1. Writing $80 to $CF32 lets the V30 go on.',
    0x4028: 'Port 022: hard disk command (2 read, 3 write); parameters in the\n'
            'ports 023-027 (status back in 023, drive 024, sector 025/026, count\n'
            '027), data through the DMA controller. Done by HD_SERVICE.',
    0x424A: 'Card timer tick: acknowledge ($20 to $CF32), raise PC IRQ 0.',
    0x49F4: 'PC_IRQ: A = IRQ line (0-7) to raise through the emulated 8259.',
    0x66D0: 'Port 2C0 read: returns the year low byte ($76C + ProDOS year), and\n'
            'puts year high, month, day, hour, minute into ports 2C1-2C5.\n'
            'The protocol APLCLOCK uses.',
    0x678A: 'MBOX_POLL: mailbox at ports 028-02A (block address, bit 7 of 028 =\n'
            'go). Command byte from the block, dispatched by MBOX_TAB (RTS trick).',
}
