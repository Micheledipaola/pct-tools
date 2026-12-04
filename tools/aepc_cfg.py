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

# ---- more names and notes (Dec 2026, from writing PCT.GS against this code) ----
LABELS.update({
    0x6E92: 'CARD_RESET', 0x6DF5: 'ALLOC_INT', 0x213C: 'MAINLOOP_2',
    0x22A3: 'PANEL_HOTKEY', 0x4A11: 'PIC_SERVICE', 0x550C: 'FDC_IRQ6',
    0x67B3: 'MBOX_DONE', 0x67E1: 'MBOX_BUFFER', 0x6A2B: 'MBOX_PATH',
    0x6AA0: 'MBOX_MLI', 0x6AA7: 'MBOX_PTR_BLOCK', 0x6ABA: 'MBOX_PTR_PC',
    0x6994: 'MBOX_RW_CHUNK', 0x6A46: 'MBOX_TO_PC', 0x6A62: 'MBOX_FROM_PC',
    0x67EE: 'CMD_OPEN', 0x6829: 'CMD_CLOSE', 0x6841: 'CMD_ON_LINE',
    0x687C: 'CMD_GET_PREFIX', 0x68A2: 'CMD_CREATE', 0x68D3: 'CMD_DESTROY',
    0x68E2: 'CMD_GET_FILE_INFO', 0x6908: 'CMD_READ', 0x690B: 'CMD_WRITE',
})
BLOCKS.update({
    0x2003: 'MEMORY MAP (AEPC.SYSTEM 2.04 as loaded at $2000)\n'
            '  $1400-$1439  small routine copied from $A400\n'
            '  $2000-$6C42  resident: IRQ, port handlers, services, main loop, panel\n'
            '  $6C43-$A3FF  start-up code; from $6C43 the area is reused by the\n'
            '               loaded drivers (AEPC.DRIVERS, relocated by the loader)\n'
            'CARD REGISTERS ($Cn00 touched after CLRROM claims $C800 for the card)\n'
            '  $C800-$CBFF  dual-ported RAM: one byte per PC port 000-3FF\n'
            '  $CF00-$CF02  pointer into card RAM, $CF03 data (auto-increment),\n'
            '               $CF04 data without increment\n'
            '  $CF20-$CF27  ISM: the floppy controller for TransDrive / Apple 3.5\n'
            '  $CF28-$CF2B  the card\'s 8254 (PIT), $CF2C-$CF2F 6845 index/data,\n'
            '               CGA mode, CGA colour\n'
            '  $CF30/$CF31  control: write clears / sets bits; $10 RESET, $20 HALT,\n'
            '               $40 interrupt the V30 (vector at card RAM $BFFFE),\n'
            '               $80 the card may interrupt the Apple, bits 0-1 speaker.\n'
            '               Read $CF31: bit 7 the access was a read, bit 6 16-bit,\n'
            '               bit 5 timer 2 output, bit 3 vertical sync\n'
            '  $CF32        wait/ack: bit 7 a routed port access waits, bit 6 a\n'
            '               keyboard byte is wanted, bit 5 the timer ticked;\n'
            '               write $80 releases the V30, $20 acks the tick\n'
            '  $CF34/$CF35  the port the V30 accessed\n'
            'ROUTING TABLE in card RAM $BF400 + (port AND $3FE): low nibble for the\n'
            'even port, high nibble for the odd one; 0 = dual-ported RAM only,\n'
            'otherwise the V30 stops and the Apple is told.',
    0x6C43: 'INIT: find the card (slots 7..1), reset it, clear the routing table,\n'
            'load AEPC.CONFIG and the BIOS (AEPCBIOS at card $0A0000+$10000-len,\n'
            'seen by the V30 at F000:xxxx), fill the BIOS configuration block\n'
            '(F000:FF99-FFAE: hard disk geometry, floppy sizes in sectors at\n'
            'FFA7-FFAE, low bytes then high bytes), load the drivers, install the\n'
            'IRQ handler, then RUN.',
    0x6E21: 'FIND_CARD: for slots 7 down to 1 touch $Cn00 and look for the card\'s\n'
            'signature in $C800 space; the slot goes to $07F8 (MSLOT) and $2443.',
    0x6E92: 'CARD_RESET: $CB to $CF30 (clear: reset, halt...), $E4 to $CF32, CGA\n'
            'set to a known mode, the 6845 loaded from the table at $37AC.',
    0x6DF5: 'ALLOC_INT: ProDOS ALLOC_INTERRUPT for IRQ (the card interrupts the\n'
            'Apple when the V30 touches a routed port or the timer ticks).',
    0x213C: 'MAINLOOP_2: keyboard and CGA retrace again, then back to MAINLOOP.',
    0x22A3: 'PANEL_HOTKEY: Shift held while Caps Lock goes on and off twice opens\n'
            'the Control Panel (the V30 is halted meanwhile).',
    0x310E: 'Port 062 read (8255 port C): the configuration switches. Port 061\n'
            'bit 3 (last value at $34BD) chooses the nibble: $6AE9 low (floppy\n'
            'drives present, 8087, memory) or $6AEA high (video type, number of\n'
            'floppy drives - 1); bit 5 is timer 2\'s output from $CF31.',
    0x308D: 'Port 061 write (8255 port B): bits 0-1 (timer 2 gate, speaker data)\n'
            'go to $CF31/$CF30; a change of the speaker bit clicks $C030.',
    0x4A11: 'PIC_SERVICE: the emulated 8259 hands the highest pending, unmasked\n'
            'IRQ to the V30: vector into card RAM $BFFFE, then $40 to $CF31.',
    0x388D: 'CGA_RETRACE: toggles the 3DA status bits (bits 0 and 3) in the\n'
            'dual-ported RAM ($CBDA EOR 9) so that programs waiting for the\n'
            'retrace go on.',
    0x670A: 'Port 030 (AE\'s INT 10h): $FF = set the mode in port 032; below $80 =\n'
            '6845 registers X and X+1 from ports 032/033; otherwise registers\n'
            '0C-0F from ports 032-035. PC writes to 6845 R0 and R2 are ignored:\n'
            'the card keeps its own ($7E/$52 at 80 columns, $3E/$29 otherwise).',
    0x50E4: 'FLOPPY: an NEC 765 emulation. 3F2 digital output register (motors,\n'
            'drive select, reset), 3F4 main status, 3F5 data (command bytes in,\n'
            'result bytes out). A complete command is queued ($4EF6) and run by\n'
            'FDC_SERVICE from the main loop through the command table at $4F46\n'
            '(JMP ($4EE1)); data moves with DMA channel 2; the end raises IRQ 6\n'
            '(FDC_IRQ6).',
    0x5522: 'FDC_SERVICE: runs the queued 765 command on the configured drive: an\n'
            'Apple drive (a ProDOS file or disk) or the card\'s own controller.\n'
            'The code from $52E3 to $632E drives the ISM ($CF20-$CF27), a SWIM in\n'
            'ISM mode that reads and writes real MFM PC disks: 360K on a 5.25"\n'
            'TransDrive, 720K on a 3.5" TransDrive or an Apple 3.5 Drive plugged\n'
            'into the card\'s DB19.',
    0x550C: 'FDC_IRQ6: PC IRQ 6 at the end of a floppy command.',
    0x67B3: 'MBOX_DONE: X = status -> byte 0 of the command block, then port 028\n'
            'is cleared: the PC program goes on.',
    0x67E1: 'MBOX_BUFFER: A = pages wanted -> a buffer (Y/X), for file I/O.',
    0x6A2B: 'MBOX_PATH: the zero-ended path from the block -> a ProDOS string at\n'
            '$489A, and its address into the MLI parameters.',
    0x6AA0: 'MBOX_MLI: JSR MLI; the call number byte is patched with the\n'
            'mailbox command, which is the ProDOS MLI call number itself.',
    0x6AA7: 'MBOX_PTR_BLOCK: card pointer := the command block\'s address.',
    0x6ABA: 'MBOX_PTR_PC: card pointer := the PC address of a READ/WRITE ($6AD9).',
    0x6994: 'MBOX_RW_CHUNK: one READ/WRITE piece, no bigger than the buffer.',
    0x6A46: 'MBOX_TO_PC: buffer -> PC memory (READ).',
    0x6A62: 'MBOX_FROM_PC: PC memory -> buffer (WRITE).',
    0x67EE: 'CMD_OPEN ($C8): block = C8, path. One file at a time: the ref number\n'
            'is kept at $6ACD. A directory opened this way is read as raw ProDOS\n'
            'directory blocks (PRODRIVE reads them).',
    0x6829: 'CMD_CLOSE ($CC): closes the ref at $6ACD.',
    0x6841: 'CMD_ON_LINE ($C5): 256 bytes of ON_LINE records from byte 1.',
    0x687C: 'CMD_GET_PREFIX ($C7): the prefix as a zero-ended string from byte 1.',
    0x68A2: 'CMD_CREATE ($C0): block = C0, file type, date (2), time (2), path;\n'
            'access $C3, storage type 1, aux type 0.',
    0x68D3: 'CMD_DESTROY ($C1) and CMD_SET_PREFIX ($C6): block = command, path.',
    0x68E2: 'CMD_GET_FILE_INFO ($C4): bytes 1-5 back: file type, aux type (2),\n'
            'blocks used (2). On a volume: aux = total blocks, so PRODRIVE gets\n'
            'the free space.',
    0x6908: 'CMD_READ ($CA) / CMD_WRITE ($CB): block = command, count (3 bytes,\n'
            'high first), PC address (3, high first); bytes moved back in 7-9.\n'
            'Done in pieces of the buffer\'s size; a short piece ends it (EOF).',
    0x204E: 'CMD_QUIT ($AE, PCTQUIT): leave AEPC for ProDOS.',
})
