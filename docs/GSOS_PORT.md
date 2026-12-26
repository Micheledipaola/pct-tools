# GS Transporter: the PC Transporter under GS/OS

Status: **phases 1-6 done, phase 7 under way** (3 Dec 2026). A ready
32 MB boot volume is made by [`gsos/disk/mkhd.sh`](../gsos/disk/). Under GS/OS, GS Transporter boots
MS-DOS from `MSDOSVOL`. It takes the IIgs keyboard and draws the PC's text
screen on Super Hi-Res, so DOS is usable on the IIgs's own monitor with no
Color Switch. The date and time come from the IIgs clock.

Keys of GS Transporter itself:

| Keys | What they do |
|---|---|
| Open Apple-Esc | the settings panel (also AE's own hotkey: Shift held down while Caps Lock goes on and off twice) |
| Open Apple-1 … Open Apple-0 | F1 … F10 |
| Option + key | Alt + key |
| Open Apple-Control-Q | quit GS Transporter |

The **settings panel** stops the PC while it is open. It is laid out like
a PC's BIOS setup: blue bars, the settings on the left (hard disks C: and
D:, floppies A: and B:, EMS, speaker, composite colours, printer, COM1,
the Ether slot) with their values in brackets, help for the selected one
and the keys on the right. Up/down arrows pick a line, Return (or space,
`+`, `-`) changes it or asks for a path, left/right arrows go to the
About screen. `S` saves in `GST.CONFIG`, `R` restarts the PC
(Control-Alt-Delete), `Q` quits, `Esc` goes back to the PC. The disks,
EMS and the network change at the next start of GS Transporter, the
rest at once.

Settings come from `GST.CONFIG`, a text file next to GS Transporter (in `SYSTEM`
when GS Transporter is `START`), one per line, `#` for comments:

    DISK /PRODOS32MB/MSDOSVOL    # the PC's hard disk image
    ETHER 4                      # the network card's slot (none: no line)
    SPEAKER OFF                  # no clicks from the PC speaker
    PRINTER /GS.TRANSPORTER/LPT1.TXT     # LPT1 to a file; PORT1 9600 = printer port; OFF
    COM1 PORT2                   # COM1 on the modem port; PORT1; OFF
    FLOPPYA /GS.TRANSPORTER/DOS.IMG      # floppy images for A: and B: (empty: none)
    FLOPPYB

**Floppy drives (3F2-3F7)**: an NEC 765 emulation on image files (160K,
180K, 320K, 360K, 720K, 1.2M, 1.44M; the size gives the format). Seek,
recalibrate, sense and read ID are answered in the port trap; read, write
and format run in the main loop with GS/OS, data through DMA channel 2,
IRQ 6 at the end. As on the real 765 a transfer stops at the DMA count
(the XT BIOS often leaves EOT at 9 on 18-sector disks), and a read in DMA
verify mode moves nothing (FORMAT verifies each track). After a reset the
XT BIOS reads one sense interrupt, so the reset statuses are dropped at the
next command. The 8255 switches (port 062) give two floppy drives and a
CGA, as AEPC does. The settings panel swaps the images while the PC runs
(keys 6 and 7). Tested in EmuBuddy: `DIR`, `TYPE`, `COPY` on 720K and
1.44M images, `FORMAT` of a 360K image, a disk
swapped from the panel, the files then read with mtools.

Drive types: AE's BIOS answers INT 13h function 08h from a table in its
own RAM (F000:FFA7-FFAE: each drive's size in sectors, low bytes then high
bytes) that the host fills. GS Transporter fills it from the images (a drive
with no image counts as 720K). AE's routine (F000:EEA6) knows 360K and 720K
only, so `biosflop` in `fdc.s` replaces it, in memory before `AEPCBIOS` goes
to the card, with one that also gives types 2 (1.2M, 15 sectors) and 4
(1.44M, 18 sectors); the file itself is not changed, and a BIOS whose
routine has another checksum is left alone. DOS's FORMAT then makes the
size of the image. DOS reads the types when it starts: after changing an
image to another size, restart the PC (R in the panel) before `FORMAT`;
reading and writing need no restart (a transfer goes on to the end of the
image's track even if DOS's EOT still says 9). 1.2M and 1.44M are for image
files only. Tested in EmuBuddy with MS-DOS 5 and FreeDOS: `FORMAT /S` of
blank 1.2M and 1.44M images, files compared, the PC started from both,
images changed while it runs; 360K and 720K as before.

![The settings panel](pctgs-panel.png)

**Printer (LPT1, 3BC-3BE)**: a byte goes out on the strobe. It goes to a
file on any GS/OS volume (CR LF becomes CR, as IIgs text; the file is
closed after 5 idle seconds) or to the printer port at the given speed.
The status reads busy while GS Transporter's buffer is nearly full, so the BIOS
waits. AE's INT 17h does not mask the status's low bits, so they read 0.

**COM1 (3F8-3FF)**: an 8250 on an IIgs serial port. The PC's divisor sets
the speed (115200 / divisor, as on a PC), data goes both ways through
buffers, IRQ 4 for received data and a free transmitter (with OUT2). The
Z8530 SCC is driven directly and polled, so nothing else (AppleTalk) may
use that port meanwhile; receiving is reliable at the usual modem speeds.
Tested in EmuBuddy: `COPY` to `PRN` (file and printer port), `ECHO` to
`COM1` and `COPY COM1` from the modem port.

![MS-DOS under GS Transporter](pctgs-dos.png)

- **Keyboard**: `$C000` + `$C025` → XT scancodes (US layout; Open Apple +
  1..0 = F1..F10, Option + key = Alt). One code at a time through port
  064 and IRQ 1 (the AE BIOS's INT 9 reads port 064, not 060).
- **8259**: ports 020/021 (ICW1-4, mask, OCW3, EOI); an interrupt is
  handed to the V30 with its vector at `BFFFE` and `$CF31` bit 6, one at a
  time.
- **Timer**: the card's PIT tick (`$CF32` bit 5) → IRQ 0. DOS's clock runs.
- **Screen**: all the CGA's modes, drawn on Super Hi-Res from card RAM
  `B0000` (the CGA's own 16 KB, the PC's `B8000`), ten times a second,
  only what changed:
  - 80×25 text in 640 mode with 8×8 cells, 40×25 text with doubled cells.
    The font is CP437 from font8x8 (public domain), with the missing
    symbols drawn by hand. The cursor comes from the BIOS data area.
  - Text in the CGA's 16 colours (7.6). A 640-mode pixel has 4 colours,
    but each scan line picks one of 16 palettes, so each text row gets a
    palette with the colours it uses: up to 4, the ones most cells use
    (blank cells count only their background). Rows with the same colours
    share a palette, and a palette with room takes another row's colours
    too; a row with more than 4, or a seventeenth set, takes the nearest
    colours. A cell is drawn as font bits in its foreground index, the
    rest in its background index. Attribute bit 7 blinks (3D8 bit 5) or
    lights the background; the cursor is underlined in its cell's colour.
    Typical DOS screens (a blue editor, a cyan bar, a red status line)
    come out exact.
  - CGA composite colours (7.6): 640×200 with the colour burst on (3D8
    bit 2 clear, as games written for composite monitors set it) is shown
    as 160×200 in the 16 artifact colours, in 320 mode. `COMPOSITE AUTO`
    (the default) does that; `ON` also shows 320×200 that way (BIOS mode
    4 always has the burst on, so AUTO leaves it alone); `OFF` never.
    Key 9 in the settings. Windows 3.0 sets mode 6 (burst off) and stays
    black and white. The colours are the IBM CGA's as measured by
    x128.speccy.cz (compcga), with black and white made pure.

  ![Coloured text and the composite colours under GS Transporter](pctgs-colour.png)
  - 320×200, 4 colours: 320 mode with the CGA's exact palettes (port 3D9).
  - 640×200, 2 colours: 640 mode, in the foreground colour.

  The two copies of the CGA memory (32 KB) come from the Memory Manager.
- **CGA ports, as AEPC handles them**: the mode set comes through AE's port
  030 (`$FF` = mode in 032; otherwise 6845 registers from 032-035) and the
  BIOS's 16-bit writes to 3D8/3D9. GS Transporter relays the 6845, the mode and the
  colour to the card (`$CF2C-$CF2F`). On a mode change it waits for the
  vertical sync (`$CF31` bit 3) and sets the card's own horizontal timing
  (6845 registers 0 and 2), so the Color Switch picture keeps working. The
  retrace bits of 3DA are flipped in the dual-ported RAM.

![CGA 320x200 under GS Transporter](pctgs-g4.png)
![CGA 640x200 under GS Transporter, and AEPC with the same test](pctgs-cga.png)

**Shared folders (phase 6)**: GS Transporter answers AE's mailbox (ports
028-02A), so PRODRIVE, TRANSFER and PCTQUIT work as under AEPC. Each
command is a ProDOS MLI number; GS Transporter answers it with GS/OS calls, so the
files can be on any volume GS/OS reads: CREATE, DESTROY, GET_FILE_INFO
(on a volume, total and free blocks from the device's `Volume`), ON_LINE,
SET/GET_PREFIX, OPEN, READ, WRITE, CLOSE, and `$AE` quits GS Transporter. A folder
is opened as ProDOS directory blocks built from `GetDirEntry` (13 entries
of 39 bytes per 512-byte block), so PRODRIVE lists any FST's folders the
same way. A name that is not a valid ProDOS name (longer than 15
characters, spaces, other symbols, as on HFS) is shown as `NAM~hhhh.EXT`
and mapped back to the real name when it comes back in a path. `hhhh` (base
36) is made from the whole name, so a file keeps its DOS name whatever
happens to the others. (Up to 0.8 it was the file's place in the folder,
which on HFS changes with every new file.) If two names ever get the same
`hhhh`, neither can be opened, rather than the wrong one. Replacing such a
file from DOS keeps its long name. A volume of more than 32 MB shows as
32 MB, with at most that much free: PRODRIVE's block has 16 bits for it.
Tested in EmuBuddy on ProDOS and HFS volumes (10 and 100 MB, with System
6.0.1's `HFS.FST`): `DIR`, `CD`, `TYPE`, `COPY` both ways and over a file,
`DEL` and `REN` with wildcards, `MD`, `RD`, free space, writing in the middle
of a file. Not yet tried on a real card. HFS needs `HFS.FST` in
`System/FSTs`, which the System Disk alone does not have.

**GS Transporter's own mailbox commands (7.4)**: besides AEPC's set, GS Transporter answers

| Command | Block | Does |
|---|---|---|
| `$A1` SHARE | `A1` | the `SHARE` line of `GST.CONFIG` (C string from byte 1, empty: none or `OFF`), for `PRODRIVE /S` |
| `$A0` HELLO | `A0` | byte 1 = version, byte 2 = what is there (bit 0 SET_MARK, 1 SET_EOF, 2 RENAME, 3 folders); AEPC answers `$F2` (unknown) |
| `$CE` SET_MARK | `CE`, position (3 bytes, high first) | the open file's mark (or the folder image's) |
| `$D0` SET_EOF | `D0`, size (3, high first) | the open file's size |
| `$C2` RENAME | `C2`, old path, new path (C strings) | GS/OS `ChangePath` (it may move within a volume) |
| `$C0` CREATE | file type `$0F` | makes a folder (AEPC would make a file of that type) |

PRODRIVE 1.1 asks with `$A0` when it starts and uses them: `REN`, `MD`,
writing anywhere in a binary file, seeking back without reopening, and
cutting a file short. Tested in EmuBuddy with `prodrive/RANDTEST.ASM`;
under AEPC PRODRIVE 1.1 behaves as 1.0.

**EMS in the IIgs's memory (7.5)**: with `EMS n` in `GST.CONFIG` (n in
KB, up to 16 MB, so an AppleSqueezer's 14 MB fit; also the EMS memory line in the settings) GS Transporter takes n KB from the
Memory Manager in 16 KB blocks, and `ems/PCTEMS.SYS` (in `CONFIG.SYS`)
gives the PC LIM EMS 4.0 on them. The card has no memory to spare, so the
page frame is card RAM the V30 already sees: `9000-9FFF`, the top 64 KB of
the 640 KB, four 16 KB windows in a row. Once the BIOS has counted 640 KB,
GS Transporter puts 576 KB in `40:13`, so DOS stays below the frame. (The first
version used `9C00` and `A000-ABFF`; a DEBUG test on a real card showed
that `A0000` is not RAM there: reads give `FF` and writes are lost. `LOW`
in the `EMS` line is still accepted, and changes nothing.)

Mapping a page copies the window's old page back to the IIgs and the new
one in, through `$CF03`: about 0.15 s a page on a 2.8 MHz IIgs (the slot
bus is 1 MHz), less with an accelerator. PCTEMS skips a map that changes
nothing. Good for RAM disks, disk caches and big documents; slow for
programs that switch pages all the time. A page in two windows at once is
copied back from the other window first; after that the two copies are
separate.

The driver talks to GS Transporter through ports 2A8-2AF: 2A9 the command (0-3
map into window n, `$10` INFO, `$11` RESET, `$12` INFO2, `$20-$23` empty window n
without copying back), 2AA/2AB the page, `OUT 2A8` runs it (only 2A8 is
routed; the V30 waits). The copy runs in the main loop in 256-byte blocks
with interrupts on between them; meanwhile the interrupt handler holds the
access, as it does for the clock. INFO answers `P` `G` in 2AA-2AB and the
frame's segment in 2AE-2AF; INFO2 the number of pages in 2AA-2AB. (INFO
also puts the count in 2AC-2AD, but on a real card the V30 reads `FF`
there, so PCTEMS 1.0 since 5 December 2026 asks INFO2.)

PCTEMS takes up to 1024 pages (16 MB); its resident part is about 4.6 KB
plus 2 bytes a page. It has functions 40h-54h, 57h (move and exchange), 58h, 59h/01, 5Ah
and 5Ch. Not there: 55h/56h (84h), and the operating-system functions
59h/00, 5Bh and 5Dh (A4h). It reports version 4.0, which DOS 5's `MEM`
needs before it shows EMS. Tested in EmuBuddy with MS-DOS 5: `MEM` (512 KB
of EMS, 624 KB conventional), `RAMDRIVE.SYS 256 /A` (files copied to the
RAM disk and back, the same bytes), `ems/EMSTEST.COM` (every page through
every window) and `ems/EMS4TEST.COM` (the 4.0 functions). Under AEPC,
PCTEMS says GS Transporter is not running and installs nothing.

**This IIgs: speed and memory (7.7)**: at start-up GS Transporter measures the
CPU: a loop of known length is counted over 4 frames of vertical blanking
(`$C019` bit 7 changes twice a frame), interrupts off. That works the same
on a stock IIgs, a ZipGS, a TransWarp GS or an AppleSqueezer, at whatever
speed they are set (EmuBuddy: 2.8 MHz reads 2.8, its 16 MHz ZipGS mode
15.9). The Memory Manager gives the total and free memory. The start-up
screen and the About page show it ("This IIgs: CPU about 2.8 MHz, 8320K of
RAM (7962K free)"). What changes with it:

- the PC's screen is redrawn every 6 ticks below 4 MHz, every 3 (text) or
  4 (graphics) up to 10 MHz, every 2 or 3 above;
- `EMS AUTO` (also in the settings, EMS memory line) takes, with 4 MB free or more,
  all the free memory but 2 MB (left to GS/OS), otherwise half of what is
  beyond 1 MB; at most 16 MB, in 64 KB steps. In EmuBuddy with 13.5 MB:
  11968K of EMS, `MEM` shows 12 MB, `EMSTEST` checks all 732 free pages.

**RAMAEPC check**: RAMAEPC is AE's RAM disk in the card's memory, for
ProDOS and GS/OS. Starting the PC wipes that memory, so, as Eric
Shepherd's RAMAEPC Savior (1993, freeware) did for AEPC.SYSTEM, GS Transporter
opens `:RAMAEPC` at start-up and, if it holds files, asks "Start anyway
(Y/N)?"; anything but Y goes back to the Finder. (RAMAEPC Savior itself
only asks ProDOS: it does not touch the card.)

**AppleSqueezer (7.7)**: GS Transporter recognises one as its Programmer's Guide
(rev. 1.2, November 2026) says: `$E2:000A` reads `$01` and the core
version `$E2:000C` is neither `$00` nor `$FF` (8-bit reads only). Cores
1-9 are the v1, 10-24 the GS, 25 and up the GS Turbo, whose flags
`$E2:000E` bit 3 say the core has the new HDMI screen modes (core 27).
The About page and the start-up screen show it ("AppleSqueezer GS Turbo,
core 27, HDMI screen modes."). No emulator has an AppleSqueezer, so in
EmuBuddy it only shows that nothing is found (and nothing hangs).

**Plan for the AppleSqueezer GS Turbo's screen modes (7.7b)**, from the
guide and the GFXTEST source:

- The modes are HDMI only: the IIgs's own monitor keeps showing `$E1`.
  So it is an option (`HDMI ON` in `GST.CONFIG`, a key in the settings),
  never the default, and only when FLAGS bit 3 is set. `VMODE` goes back
  to `$00` on quit and on Ctrl-Reset.
- Text: `VMODE $02`, 640 × 400 with an SCB per line, in a 64 KB bank from
  the Memory Manager (locked, fixed, attrNoCross, attrNoSpec). 80 × 25
  with an 8 × 16 font (crisp, as on a VGA), palettes per row as in 7.6.
  The picture is drawn into fast memory, not over the 1 MHz bus to `$E1`,
  so the screen keeps up even with a busy PC.
- CGA graphics: 320 × 200 as `VMODE $03` (a byte a pixel, one 256-colour
  palette, no stripes on HDMI); 640 × 200 as `VMODE $01` in 640 mode;
  composite colours as `VMODE $03` too.
- 7.8 (the virtual video card): VGA's 320 × 200 × 256 (mode 13h) is
  `VMODE $03` exactly, and 640 × 480 is `VMODE $06`; 16-colour EGA/VGA
  modes would be `VMODE $03` at 320 or 640 lines in 640 mode (4 colours a
  pixel, with SCB palettes as in 7.6).
- Page flipping by `VBANK` (taken over at the next HDMI frame, `VSTAT`
  bit 7), so a picture never tears; HDMI timing by `VSTAT`, not `$C019`.

**Also from the guide**: the 224 MB behind the window in bank `$E3` could
hold a cache of the PC's hard disk (or EMS beyond 16 MB), but nothing
allocates that memory and the AppleSqueezer RAM disk uses it too: only
with a main bank the user names. `$E5:0000` sets the speed (and cannot be
read back); GS Transporter leaves it alone.

**Disk images flushed after writes (7.5)**: GS Transporter keeps the hard disk
and floppy images open. When a write goes to a part of a sparse image
that was never written, ProDOS adds blocks, and GS/OS keeps the new index
blocks in memory until the file is flushed or closed. GS Transporter now calls
`FlushGS` one second after the last write, so nothing is lost if the IIgs
is turned off without quitting GS Transporter (before, those parts read back as
zeros).

**Ether (phase 6)**: with `ETHER n` in `GST.CONFIG`, ports 300-30F reach
the registers of slot `n` and port 316 runs the block transfers, as the
ETHER driver does under AEPC (ports 310-315 stay in the dual-ported RAM).
PCTPKT runs unchanged: in EmuBuddy with an Uthernet II in slot 4, `DHCP`
gets a lease and `PING` answers.

**Interrupts (phase 5)**: GS Transporter binds a handler with GS/OS `BindInt`
(VRN `$17`, other slot interrupts) and turns on the card's IRQ (`$80` to
`$CF31`). The handler serves the V30's port accesses and the timer tick as
soon as they happen. It keeps the IIgs rules: 8-bit native entry, DBR, D
and the stack kept, `MSLOT` (`$07F8`) put back, carry clear only when the
card asked. The clock port (2C0) needs a toolbox call, so for it the
handler turns the card's IRQ off and leaves the access to the main loop,
which turns it on again. The main loop still polls the card, as a safety
net. MS-DOS also boots in EmuBuddy with the polling taken out, so every
access goes through the handler. Served
today: DMA 8237 (000-00F, 080-083), hard disk (022, data through DMA
channel 3), clock (2C0). The geometry the BIOS needs is written at
`F000:FF99`.

Phase 1 (same day): `gsos/GS.TRANSPORTER` finds the card, loads
`AEPCBIOS` through GS/OS and starts the V30. In EmuBuddy under GS/OS (System
Disk, Italian) the BIOS runs its POST: it fills the BIOS data area (COM 3F8
and 2F8, LPT 3BC/378/278, 640 KB), writes "LOADING FROM DISK" on the CGA
screen, then stops at "DISK READ ERROR", because nothing answers its disk
requests yet. That is phase 2's starting point. Phase 0 is in
[AEPC_PROTOCOL.md](AEPC_PROTOCOL.md).

Lessons from phase 1:

- **Interrupts off for every card sequence.** GS/OS keeps interrupt
  sources running (and its disk drivers use slot firmware). An interrupt in
  the middle of a sequence lets another card take the `$C800` space, and
  the rest of the sequence is lost. Every sequence is `PHP / SEI`, then the
  card's `$Cn00` is touched again (`claim`), then `PLP`.
- **Claim `$C800` again after any GS/OS call.** A `ReadGS` from a 3.5"
  disk goes through the SmartPort firmware, which takes `$C800`.
- The BIOS lives at card RAM `$0A0000 + $10000 - length`. The V30 sees it
  at `F0000-FFFFF`.

## Goal

Today the PC Transporter is driven by `AEPC.SYSTEM`, a ProDOS 8 program that
runs on the 6502 side. While the PC runs, the IIgs is a ProDOS 8 machine.
It has no GS/OS, no HFS or AppleShare volumes, and no Marinetti. It cannot
use the memory beyond what ProDOS 8 knows.

GS Transporter replaces `AEPC.SYSTEM` with a native 65816 GS/OS program. The card,
the V30, AE's BIOS and MS-DOS stay as they are. What changes is the Apple
side: the services the V30 asks for are answered with GS/OS and the
toolbox. That gives:

- PC disks (`MSDOSVOL`) on any GS/OS volume: ProDOS, HFS, AppleShare, CoGS
  network disks, SMB through an FST.
- Shared folders (the PRODRIVE protocol) served by GS/OS FSTs, so long HFS
  names and network volumes are reachable from DOS.
- The PC screen drawn on the Super Hi-Res screen, with no Color Switch
  daughterboard.
- The date and time read from the IIgs clock, so APLCLOCK is no longer
  needed.
- Room to grow: the PC in a desktop window, IIgs memory as PC expanded
  memory (EMS), higher-resolution modes (AppleSqueezer), networking through
  the IIgs.

AE's BIOS and the user's DOS are not shipped. GS Transporter loads the user's own
`AEPCBIOS` file, as `AEPC.SYSTEM` does.

## What AEPC.SYSTEM does (to be completed in phase 0)

Known so far, from the EmuBuddy emulation and from PRODRIVE and ETHER:

| Part | What it does |
|---|---|
| Start | Finds the card (pointer walk through `$CF03`), loads `AEPCBIOS` to card RAM `A0000`, writes the port routing table at `BF400`, releases the V30 (`$CF30/$CF31`) |
| IRQ | `$215B` → port dispatcher `$21FC`: for each trapped port (`$CF34/35`, direction in `$CF31`) one read and one write handler (tables `$2AB2`, `$2EB2`, `$2F70`), then `$CF32` bit 7 lets the V30 go on |
| PC interrupts | Vector at `BFFFE`, `$CF31` bit 6. IRQ0 (timer) comes from the 6502 side; the AE IRQ handler acknowledges with `$CF32 = $20` |
| Main loop | `$210C`: keyboard, then the mailbox dispatcher `$678A` (ProDOS MLI commands `$C0`–`$CC`, quit `$AE`) |
| Drivers | Relocatable 6502 modules in `AEPC.DRIVERS` (LPT, COM, mouse, ImageWriter; ETHER from this repo uses the same format), each with its ports, read/write handlers, init and poll |
| Configuration | `AEPC.CONFIG`: loaded drivers and their slots, drives, memory |
| Control Panel | Its own text-mode UI, opened with Shift + Caps Lock ×2 |

Still to be mapped from the disassembly:

- Every routed port, its handler, and which side computes the answer.
- The disk path: how the BIOS asks for sectors of `MSDOSVOL` and of Apple
  drives used as PC floppies.
- The video path on a IIgs without the Color Switch, if there is one.
- The keyboard map (`AEPCKEY.GS`) and the scancode protocol.
- The start-up sequence in detail: memory size, the routing table's initial
  contents, the BIOS parameters.
- The format of `AEPC.CONFIG`.

The result goes in `docs/AEPC_PROTOCOL.md`. It is the specification GS Transporter
is written against.

## Shape of the program

**First form: a full-screen S16 application.** It is launched from the
Finder and quits back to it. The PC owns the screen while it runs, like
`AEPC.SYSTEM` today, but GS/OS stays alive underneath. This is the shortest
path to a working system. It also keeps the GS/OS calls in one place, the
main loop.

The code is split so that later forms reuse it:

- **core**: card access, IRQ, port dispatch, the service modules (disk,
  keyboard, timer, clock, mailbox). No screen code.
- **front-end**: screen and input. Full screen first. Later, a desktop
  window (PC in a window, next to NDAs). After that, perhaps a background
  form (Init + CDA/NDA) where the PC keeps running while the Finder is in
  front.

### Interrupts

The card's IRQ is bound with `BindInt` on VRN `$17` (IRQ.OTHER). The handler
claims the interrupt only when `$CF32` bit 7 says the card is waiting. It
follows the rules in Apple's GS/OS Technical Note #9 for sharing `$17` with
the SCSI Manager.

GS/OS calls are not allowed at interrupt time. So the handler splits the work:

- **fast ports** are answered in the handler: PIC, PIT, keyboard data,
  status reads, CGA registers.
- **slow requests** (a disk sector, a file through the mailbox) are queued.
  The V30 stays stopped, because it waits for `$CF32` anyway. The main loop
  does the GS/OS call, fills the answer and releases the V30.

### Services

| Service | Under GS/OS |
|---|---|
| Hard disk | `MSDOSVOL` (or any image file) opened with GS/OS `Open`; sectors read and written with `SetMark` + `Read`/`Write`. On HFS a volume can exceed ProDOS's 16 MB file limit |
| Shared folders | The mailbox commands PRODRIVE uses (`$C0`–`$CC`), answered by GS/OS calls on any FST. Later, new commands for long names, `SET_MARK` and rename, which lift PRODRIVE's limits |
| Timer | 18.2 Hz from a Heartbeat task (60 Hz) or the scan-line interrupt, delivered as PC IRQ0 |
| Keyboard | Event Manager key events → PC scancodes (map from `AEPCKEY.GS`) |
| Mouse | The ADB mouse, read from the hardware, as a Mouse Systems serial mouse (COM2, AE's MOUSECOM: two readings per packet) and a Microsoft InPort bus mouse (23C-23F, IRQ 2, AE's MOUSE); the PC's driver picks one |
| Clock | `ReadTimeHex`, given to the BIOS/DOS at start |
| Speaker | Sound Manager / Ensoniq square wave |
| Printer, serial | Reimplemented: AE's 6502 drivers cannot run under GS/OS. Serial through the SCC, printing through the Print Manager or the serial port |
| Network | First, the ETHER port pass-through, so PCTPKT works unchanged. Later, a host-side NIC that shares the network with Marinetti |
| Settings | A dialog (later a CDev) instead of AE's Control Panel; same contents as `AEPC.CONFIG` |

### Screen

Without the Color Switch the PC's CGA memory (`B8000`) is copied from card RAM to
Super Hi-Res. The modes match well:

| CGA | SHR |
|---|---|
| text 80×25, 8×8 font | 640×200 mode, exact |
| text 40×25 | 320×200 or 640×200 with doubled glyphs |
| 320×200, 4 colours | 320 mode with a 4-entry palette, exact |
| 640×200, 2 colours | 640 mode, exact |

The limit is the card window. Each byte comes through `$CF03`, a 1 MHz slot
access. Text (4 KB) costs about 8 ms a frame. A full graphics page (16 KB)
costs about 30 ms. So text refreshes at full rate, while graphics use row
checksums and a lower rate. This must be measured on real hardware early
(phase 4).

**Graphics, band by band** (24 December 2026, `gfxscan.s`). The first
version read the 16 KB, compared them and drew the changes in three passes:
at 2.8 MHz the Windows pointer was drawn again every 34 frames, up to 76
(1.3 s) while the mouse moved. Now the screen is 25 bands of 8 lines, one
for each pass of the main loop; each byte is read and compared in one step
(unrolled code, the old copy's address patched in) and drawn at once if it
changed. A band that changed and its two neighbours are looked at again on
every other pass, so the pointer is followed. Same test, EmuBuddy at 2.8 MHz:
the pointer moves every 2 to 6 frames. Since the second version of the
same day a hot band is read only in the columns around the last change, all
the hot ones once a tick: the pointer is as smooth as on the card's own
video (every 2.1 frames with the Mouse Systems mouse, 1.5 with the InPort).

**The Color Switch** shows the card's picture while the CGA's video is on
(`$CF2E` bit 3). GS Transporter keeps it on only with `VIDEO SWITCH`, and
turns it off while the settings are open and when it quits, as AEPC does;
before, the settings and then the Finder stayed hidden behind the PC's
picture. With `VIDEO SHR` it is always off.

**Taking turns on the network card** (0.7, `ether.s`, `pctgs.s`). A CoGS can
serve GS/OS's network disks and the PC's network at once. The PC's packet
driver polls the card from the timer tick, also while the PC waits for a disk
read, and the interrupt handler served those port accesses in the middle of
GS/OS's own exchange with the card: each took the other's bytes, and
everything stopped. Now:

- PCTPKT 1.2 writes 1 to port 317 before an exchange with the card and 0
  after it. Meanwhile the main loop makes no GS/OS call (`ethgate`); after
  two seconds the exchange is taken as lost.
- During the GS/OS calls (disk, floppy images, printer file, shared folders,
  settings) `gs_busy` is on, and the PC's accesses to ports 300-317 wait: the
  handler turns the card's interrupt off and the main loop serves them later,
  as it does for the clock.

**Two mice, one movement** (0.7). The serial mouse and the InPort mouse read
the same ADB mouse. While a driver has the InPort's interrupts on (`ip_use`),
the serial one leaves the movement alone, even if a DOS driver has COM2 on.

**The FreeDOS disk** (0.7, `gsos/disk/freedos`). The volume's C: is FreeDOS
(kernel 2044 for the 8086, FreeCOM) with OpenGEM and PC/GEOS. PC/GEOS
Ensemble's kernel is built with `SUPPORT_32BIT_DATA_REGS`: its thread switch
saves the 386's 32-bit registers, FS and GS. On the V30 it crashed there,
leaving the PC in graphics mode (the next program could crash too).
`mkgeos.py` changes those places to 16-bit instructions of the same
length, the saved frame keeping its shape, and leaves out the modules with
386 code. `tools/v30check` finds such code in the emulator.

**Sound** (`adlib.s`). An AdLib card is a YM3812 at two ports: 388 takes the
register number and gives the status, 389 takes the data. Programs read 388 6
and 35 times between two writes, to wait; stopping the V30 at each would take
milliseconds. So 388 is not routed: the number stays in the dual-ported RAM
until the data comes to 389, the only stop, and the handler then puts the
status there. The timers end at once, which is what programs look for to
find the card.

The Ensoniq has no FM. Each of the nine channels is one oscillator playing
one period of what its two operators give (waveforms, MULT, feedback, both
connections), worked out for the modulator's level in 3 dB steps and kept in
the Ensoniq's RAM, 237 waves at most. The envelopes run 60 times a second:
the carrier's is the volume, the modulator's picks the wave. With 16
oscillators on, the Ensoniq runs at 49716 Hz, the YM3812's own rate, so the
pitches are exact. The five drums are three noise oscillators, a sine and
channel 6. Not there: vibrato, tremolo. Against a model of the chip the
first eight harmonics of three test instruments are within a few dB.

The speaker sounds as a square wave while the timer drives it (port 61, bits
0 and 1); programs that move the bit themselves still click it.

With `VIDEO SWITCH` the program's clock stood still (it was read with the
screen), so disk writes were flushed only on quitting; it now always runs.

## Phases

| # | What | Done when |
|---|---|---|
| 0 | Protocol inventory from the AEPC disassembly → `AEPC_PROTOCOL.md` | every routed port and every service has its description |
| 1 | Toolchain and skeleton: Merlin 32, an S16 app that finds the card, loads `AEPCBIOS`, writes the routing table and releases the V30 | the V30 runs the BIOS in EmuBuddy under GS/OS 6.0.x |
| 2 | Port dispatch (polled first; `BindInt` with the timer) | the BIOS POST gets as far as its first disk request — **done** |
| 3 | Disk service through GS/OS | MS-DOS boots from `MSDOSVOL` — **done** (stops at the first key press) |
| 4 | Screen (SHR) and keyboard | DOS is usable on the IIgs screen alone, no Color Switch — **done** (all CGA modes) |
| 5 | Timer, clock, speaker, mouse; `BindInt` | Windows 3.0 runs with the mouse; `DATE` is right — **done** |
| 6 | Shared folders served by GS/OS FSTs; Ether pass-through for networking | PRODRIVE on any GS/OS volume; mTCP works — **done** |
| 7 | Beyond AEPC, one step at a time (below) | each step tested on its own |

### Phase 7 steps

| # | Step | Status |
|---|---|---|
| 7.1 | Settings panel (Open Apple-Esc, AE's hotkey too), About page, credits | **done** |
| 7.2 | Printer and serial: LPT1 to a file or the printer port, COM1 on an SCC port; a 32 MB boot volume (`gsos/disk`) | **done** |
| 7.3 | Floppy drives A: and B: on image files, swapped from the panel (Apple drives and AE's TransDrive: not planned, they need AE's own disk format or the card's ISM) | **done** |
| 7.3b | Floppy drive types from the images (360K / 720K), so FORMAT makes 720K | **done** |
| 7.4 | Shared folders without PRODRIVE's limits: `SET_MARK`, `SET_EOF`, `RENAME`, folders (DOS names stay 8.3) | **done** |
| 7.5 | EMS in IIgs memory: `PCTEMS.SYS` (LIM 4.0), the page frame in card RAM 90000-9FFFF, pages copied in and out by GS Transporter | **done** |
| 7.6 | Second-level video: coloured 80-column text (a palette per text row), blinking, CGA composite 16 colours | **done** |
| 7.7 | Speed and memory: CPU speed measured, memory from the Memory Manager; screen refresh by speed, `EMS AUTO` | **done** |
| 7.7b | AppleSqueezer recognised (board, core, HDMI modes); GS Turbo HDMI modes for the PC's screen (plan above) | recognition **done**; modes need a Turbo to test |
| 7.8 | A video card of its own for the PC: EGA/VGA is not possible (the card traps ports, not memory writes; VGA needs 64 KB at `A000`, where the BIOS and EMS's frame are). Hercules (720 × 348 mono, 32 KB at `B000`) and MDA text are, if the V30 has RAM at `B0000-B7FFF`: MAME's notes say the 768 KB span `0-BFFFF`, but its code treats the `B` segment as the CGA's 16 KB mirrored. Waiting for the DEBUG test in the README on a real card | waiting |
| 7.9 | Sound on the Ensoniq: the PC speaker as a real tone (PIT channel 2), an AdLib card | **done** in EmuBuddy, not yet tried on a real card |
| 7.10 | The PC in a desktop window (NDA), next to the Finder | |
| 7.11 | HFS test of the shared folders (with HFS.FST) | **done** in EmuBuddy, not yet tried on a real card |
| 7.12 | Physical floppy drives on the card's own MFM controller (a SWIM in ISM mode, `$CF20-$CF27`; AEPC drives it at `$52E3-$632E`): TransDrive 5.25" (360K), TransDrive 3.5" and the Apple 3.5 Drive (720K), plugged into the card's DB19. First an ISM with a drive in EmuBuddy (MAME's swim1 as the reference), then tests on real hardware | |
| 7.13 | 1.2M and 1.44M floppy types for images: AE's BIOS routine replaced in memory (AEPCBIOS itself is not changed or shipped). Not for physical drives: the card's controller is double density only | **done** in EmuBuddy, not yet tried on a real card |

Every phase is tested headless in EmuBuddy (its card emulation runs any host
software). Real hardware is checked at the end of phases 1, 3 and 4.

## Tools

- **Merlin 32** (Brutal Deluxe, cross-assembler for Linux/macOS/Windows) builds
  OMF executables: S16, NDA, CDA, Init, CDev.
- EmuBuddy with a GS/OS 6.0.x boot disk for the headless tests.
- The AEPC disassembly as the reference for phase 0.

## Risks

- **Interrupt latency.** Under GS/OS other interrupt sources (AppleTalk,
  serial, VBL tasks) delay the answer to the V30. Each port trap stops the
  V30 until it is served, so the PC may be slower than under ProDOS 8.
  Measure in phase 2.
- **The screen cost** through the 1 MHz window (see above).
- **Bank 0 and 1 memory.** GS/OS needs bank 0. The handler and its data must
  live in a fixed bank, allocated with the Memory Manager as fixed and
  locked.
- **Unknowns in AE's BIOS**, until phase 0 is done.
