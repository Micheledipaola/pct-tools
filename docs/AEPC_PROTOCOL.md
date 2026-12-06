# AEPC protocol: what the Apple side does for the V30

Status: **first version**. It comes from a disassembly of `AEPC.SYSTEM` 2.04
(05-JAN-91) made with `tools/dis816.py` and checked by reassembling it to the
same bytes. It is also checked against runs in EmuBuddy. The disassembly
itself is not published (it is Applied Engineering's code); anyone with the
file can rebuild it (see the end of this document).

This document is the specification GS Transporter is written against
([GSOS_PORT.md](GSOS_PORT.md)). Addresses like `$21FC` are in
`AEPC.SYSTEM` 2.04 as loaded at `$2000`.

## 1. Memory layout of AEPC.SYSTEM

| Range | What |
|---|---|
| `$1400-$1439` | small routine copied from the end of the file (`$A400`) |
| `$2000-$6C42` | resident: IRQ, port handlers, services, main loop, Control Panel |
| `$6C43-$A3FF` | start-up code and the Control Panel's driver loader; the area from `$6C43` is reused for loaded drivers |
| `$9700-$97FF` | resident page |
| zero page `$6C-$7A` | `$74/$75` = address of the current port in the dual-ported RAM; `$76` = `$CF31` copy; `$77/$78` = IRQ loop counters |

## 2. Start-up (`INIT`, `$6C43`)

1. ProDOS prefix from the start-up path; text screen cleared.
2. IRQ vector set (`$03F2-$03F4`), interrupts off.
3. **Find the card** (`$6E21`): for slots 7 down to 1, touch `$Cn00`, then
   check that the 24-bit pointer `$CF00-$CF02` counts up when `$CF03` is read
   (and carries into `$CF01`), and that the window at `$CC00` keeps a written
   byte (`$A5`, `$52`) for window selections 3 and 1 (`$CF37`). The slot
   goes in `$07F8` and `$2443`.
4. **Card reset** (`$6E92`): `$CB` to `$CF30` (clear), `$E4` to `$CF32`,
   `$0C` to `$CF31`. The card's PIT gets control word `$74` and counter 1 =
   `$0012` (`$CF2B`, `$CF29`). The PC screen memory is filled with
   `$20 $0F` (space, attribute) through `$CF03`, the CGA is set to mode
   `$28`, and the 6845 is loaded from the table at `$37AC`.
5. **BIOS**: `AEPCBIOS` is opened, its length read (`GET_EOF`), and the file
   read into card RAM so that it **ends at `$0FFFFF`**: the pointer starts at
   `$0F0000 - EOF` (8 KB → `$0FE000`).
6. **Keyboard table**: `AEPCKEY.GS` (IIgs) or `AEPCKEY.2E`.
7. **Configuration**: `AEPC.CONFIG` (drivers, disks, memory), then the
   drivers from `AEPC.DRIVERS`, relocated into `$6C43` and up.
8. **IRQ handler** installed with ProDOS `ALLOC_INTERRUPT` (`$6DF5`).
9. `RUN` (`$20F0`): every subsystem is initialized, then the main loop.

## 3. The interrupt (`IRQ`, `$215B`)

The card raises the Apple IRQ in two cases:

- **A routed port access.** `$CF32` bit 7 is set: the V30 touched a port
  whose routing nibble (table at `BF400` in card RAM) asks for the Apple. The
  port is in `$CF34/$CF35`. The direction is in `$CF31` bit 7 (1 = the V30
  reads) and the width in `$CF31` bit 6 (1 = 16-bit).
- **The card timer.** `$CF32` bit 5 is set: `TIMER_TICK` (`$424A`) writes
  `$20` to `$CF32` and raises PC IRQ 0.

`$CF32` bit 6 means a keyboard byte is wanted (`KBD_FEED`, `$313E`).
Port `061` (speaker and keyboard control) has a fast path in the handler.

`PORT_DISPATCH` (`$21FC`):

```
$74/$75 := $C800 + port        (the port's byte in the dual-ported RAM)
index   := PORT_INDEX[port]    ($2AB2 + $100 * (port >> 8), even, 0..188)
if V30 reads:   A := PORT_RD_TAB[index]();  store A at ($74)
else:           PORT_WR_TAB[index](A = byte at ($74))
if 16-bit: repeat for port + 1
$80 -> $CF32                   (the V30 goes on)
```

The handler loops while `$CF32 & $E0` stays set (more accesses queued), up
to a limit, then writes `$80` to `$CF30`. It returns C clear when the
interrupt was the card's. **Slow work is not done here**: handlers set flags,
and the main loop does the ProDOS calls.

## 4. The PC ports

### Routing table (card RAM `BF400`)

The card decides from this table whether the 6502 must hear about a port
access. Port `p` uses the byte at `BF400 + (p & $3FE)`: the low nibble for
an even port, the high nibble for an odd one. 0 = the dual-ported RAM only;
even = the 6502 is told and the V30 continues with the value already there;
odd on a read = the 6502 computes the value and the V30 runs the `IN`
again. `AEPC.SYSTEM` computes the table at start-up (it is not stored in
the file). The table spans 1 KB (`BF400`-`BF7FF`, even bytes used), and a
host must write all of it: a real card's RAM starts with junk, so any entry
left alone routes its ports at random (GS Transporter cleared only 512 bytes until
6 December 2026: on a real card ports 200-3FF misbehaved, such as EMS's
2AC-2AD and Ether's 310-315; EmuBuddy's RAM starts at zero and hid it.
`EMUBUDDY_PCXRAND=1` now starts it with junk). What it writes, for ports 000-1FF:

| Ports | Nibble |
|---|---|
| 000-00F (DMA), 022 (hard disk), 040-043 (PIT), 065, 080-083 (DMA pages) | F |
| 020-021 (PIC) | E |
| 060 | 6 |
| 030-031, 061 | 2 |
| 032-035 | 1 |
| 064 | A |
| 0A0 | 3 |
| all other ports from 010 to 1FF | C |

For ports 200-3FF: 2F8-2FE (the mouse driver's COM2) and 300-316 (ETHER)
are F; 3BC/3BE (LPT1) 2; 3D0, 3D2, 3D4, 3D6, 3D8, 3D9 are 2 and 3D1, 3D3,
3D5, 3D7 are E; 3DD and 3F2-3F7 (floppy) are F. 3DA is 0: the V30 reads
it from the dual-ported RAM. All the others are C.

### Handlers

Index tables at `$2AB2` (1024 bytes), handlers at `$2EB2` (read) and `$2F70`
(write), 95 each. Ports not listed use only the dual-ported RAM (no Apple
work), or the handler pair `PORT_RD_NONE`/`PORT_WR_NONE` (read `$FF`,
ignore writes).

| Port | Device | Read | Write |
|---|---|---|---|
| 000-007 | 8237 DMA, channel address and count | `$4C2C`.. | `$4C09`.. |
| 008-00F | 8237 DMA, status/command, request, mask, mode, flip-flop, clear | `$4CEE` | `$4CA1`-`$4CEA` |
| 020-021 | 8259 interrupt controller | `$4B09`, `$4B3E` | `$4A8B`, `$4B1E` |
| **022** | **hard disk command** (§6) | `$402B` | `$4028` |
| 023-02B | hard disk parameters (023-027), mailbox (028-02A) | ram | ram |
| 030 | CGA set-up for INT 10h (AE): `$FF` = mode in 032; `< $80` = 6845 registers X, X+1 from 032/033; other = registers `0C-0F` from 032-035 | — | `$670A` |
| 040-043 | 8253 timer; counter 0 on the card (`$CF28`/`$CF29`), the rest emulated | `$4258`, `$425C`, `$42CD` | `$4254`, `$427F`, `$42D1` |
| 060-064 | keyboard 8255: data, port B (speaker), port C, status | `$3089`, `$310A`, `$310E`, `$3124` | `$3074`, `$308D`, `$3077` |
| 080-083 | DMA page registers | — | `$4D0B`-`$4D1D` |
| 0A0 | NMI mask | `$4B5E` | `$4B62` |
| **2C0** | **clock**: a read returns the year and fills 2C1-2C5 (§7) | `$66D0` | — |
| 3D0-3D7 | 6845 CRTC index/data, copied to the card's CGA (`$CF2C/$CF2D`); registers 0 and 2 are the card's own (set at a mode change: `$7E/$52` at 80 columns, `$3E/$29` otherwise) | `$3826` | `$380F`, `$3816` |
| 3D8, 3D9 | CGA mode, colour (`$CF2E`, `$CF2F`). The BIOS writes both with one 16-bit `OUT`. A mode change waits for the vertical sync (`$CF31` bit 3); video stays on | — | `$382A`, `$3889` |
| 3DA | CGA status: the retrace bits are toggled by the main loop | `$38AC` | — |
| 3F2, 3F4, 3F5 | NEC 765 floppy controller (§8) | `$51F2`, `$54E0` | `$50E4`, `$51F6`, `$51FD` |

The loaded drivers (LPT, COM, mouse, ETHER) add their ports at run time.
Each driver table entry is 7 bytes: port, read handler, write handler, and a
routing nibble.

## 5. The main loop (`MAINLOOP`, `$210C`)

```
KBD_POLL ($3160)      ADB / keyboard -> scancodes for port 060, IRQ 1
CGA_RETRACE ($388D)   toggles the 3DA status bits (bits 0 and 3)
$4A11                 interrupt controller service (pending IRQs to the V30)
HD_SERVICE ($4061)    hard disk requests (§6)
MBOX_POLL ($678A)     mailbox commands (§9)
FDC_SERVICE ($5522)   floppy commands (§8)
$22A3                 Control Panel hot key
$213C                 keyboard and retrace again
```

## 6. Hard disk (port 022)

The BIOS side (INT 13h for DL ≥ 80h, `F000:F926`) does this for function
2 (read), 3 (write) and 4 (verify):

1. **DMA channel 3**: mode `$07` (read: write to memory), `$0B` (write) or
   `$03` (verify) to port 00B; flip-flop cleared (00C); count
   `sectors × 512 − 1` to port 007 and address `ES × 16 + BX` to port 006
   (low, high); the 64 KB page to port 082.
2. **Parameters** in the dual-ported RAM: 027 = sector count, 024 = drive
   (DL & 7Fh), 025-026 (one 16-bit `OUT`) = sector number
   `(cylinder × heads + head) × 17 + sector − 1`.
3. 023 := 0, then **the function number to port 022**.
4. **Polls port 023** until it is non-zero: the status is its value − 1
   (0 = ok). There is no interrupt.

The geometry comes from the BIOS's own bytes at `F000:FF99-FFAE`, which
the Apple side writes after loading the BIOS (card RAM `AFF99`). For a 16 MB
`MSDOSVOL`, AEPC writes `15 01 04 11 40 D5 00 00 00 00 03 00 80 80 A0 D0 D0
D0 05 02 02 02`:

| Address | Value |
|---|---|
| FF9A | number of hard disks |
| FF9B | heads (4) |
| FF9C | sectors per track (17, `$11`) |
| FF9D, FF9E | drive 0 last cylinder in INT 13 format: bits 8-9 in bits 6-7 of FF9D, bits 0-7 in FF9E. The BIOS refuses sectors beyond it |
| FFA1, FFA2 | the same for drive 1 |
| FF99, FFA3-FFAE | other settings (from `AEPC.CONFIG`; to be documented) |

The cylinder count is the file's size / (4 × 17 × 512). The volume's path
is in `AEPC.CONFIG` (`/PRODOS32MB/MSDOSVOL` in the test set-up).

On the Apple side, `HD_SERVICE` turns the sector into a byte mark
(`sector × 512`), does `SET_MARK` and `READ`/`WRITE` through a buffer, and
moves the data to or from PC memory at the DMA channel 3 address. Then it
writes the status + 1 into port 023.

## 7. Clock (port 2C0)

A read of port 2C0 calls ProDOS `GET_TIME`. The year is `$076C + ProDOS
year` (1900 + year), returned as a word:

| Port | Value |
|---|---|
| 2C0 | the value of the read itself: year, low byte |
| 2C1 | year, high byte |
| 2C2 | month |
| 2C3 | day |
| 2C4 | hour |
| 2C5 | minute |

APLCLOCK reads this port. The ProDOS year has no century, so APLCLOCK needs
its Y2K patch. GS Transporter returns the real year from `ReadTimeHex`, and the
original APLCLOCK 1.3 then sets the right date.

## 8. Floppy (ports 3F2-3F5)

A NEC 765 emulation. Port 3F2 is the digital output register (motors,
drive select, reset), 3F4 the main status register, and 3F5 the data
register (command bytes in, result bytes out). A complete command is queued
(`$4EF6`). `FDC_SERVICE` runs it from the main loop through a command table
(`$4F46`, `JMP ($4EE1)`) on Apple drives or on the TransDrive (ISM,
`$CF20-$CF27`; the code at `$52E3-$632E` drives it). At the end it raises
PC IRQ 6 (`$550C`).

## 9. Mailbox (ports 028-02A)

A program on the PC writes the 24-bit linear address of a command block to
ports 02A (low), 029 (middle) and 028 (high, with bit 7 set as the go flag).
`MBOX_POLL` (`$678A`, main loop) reads the command byte through the card
pointer and dispatches through `MBOX_TAB` (`$67BF`: command, address − 1):

| Command | ProDOS call | Routine |
|---|---|---|
| `$C0` | CREATE (storage type forced to 1) | `$68A2` |
| `$C1` | DESTROY | `$68D3` |
| `$C4` | GET_FILE_INFO | `$68E2` |
| `$C5` | ON_LINE | `$6841` |
| `$C6` | SET_PREFIX | `$68D3` |
| `$C7` | GET_PREFIX | `$687C` |
| `$C8` | OPEN (one file at a time) | `$67EE` |
| `$CA` | READ | `$6908` |
| `$CB` | WRITE | `$690B` |
| `$CC` | CLOSE | `$6829` |
| `$AE` | quit to ProDOS (PCTQUIT) | `$204E` |

The status goes back into byte 0 of the block, and port 028 is cleared.
TRANSFER.EXE, PCTQUIT.COM and PRODRIVE.COM use this mailbox.

## 10. Raising a PC interrupt (`PC_IRQ`, `$49F4`)

A = the IRQ line (0 timer, 1 keyboard, 6 floppy, and others for the
drivers). The emulated 8259 (`$4A8B`-`$4B3E`) keeps the mask and the
in-service state. When the line is unmasked, the vector (base from ICW2 +
line) goes to `BFFFE` in card RAM and `$CF31` bit 6 interrupts the V30.

## 11. Not yet covered

- The keyboard path in detail (ADB → scancode, the `AEPCKEY` table format).
- `AEPC.CONFIG` byte by byte.
- The video modes on the Apple screen (the IIe/IIgs text mirror without
  Color Switch, if any), and port 030's mode tables.
- The hard disk commands other than read and write; the volume table.
- The driver loader (`$7000-$9700`) and the services it gives drivers
  (`$45A7-$45E3`).
- The Control Panel.

## Rebuilding the disassembly

With your own `AEPC.SYSTEM` 2.04 (from the PC Transporter system disk):

    python3 tools/dis816.py tools/aepc_cfg.py AEPC.S     # AEPC.SYSTEM next to it
    merlin32 . AEPC.S                                    # reassembles to the same bytes

`dis816.py` follows the code from its entry points and tables, decodes
ProDOS MLI calls (including AE's own `MLI_CALL` wrapper at `$4835`), and
names the card registers and ports. It can optionally use a log of
addresses seen running in EmuBuddy (`EMUBUDDY_PCLOG`). Code it finds only by
decoding is marked "not seen running".
