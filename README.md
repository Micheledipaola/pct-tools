# PCT Tools

By **Michele Di Paola** — MIT License.

Tools for the **Applied Engineering PC Transporter**, the 8086/V30 card for
the Apple II and Apple IIGS. The main one is **GS Transporter**, a native GS/OS
program that replaces AE's own `AEPC.SYSTEM` on the IIgs. The DOS tools run
under MS-DOS on the card, with GS Transporter or with `AEPC.SYSTEM`. They are meant
for real hardware and were developed and tested in the
[EmuBuddy](https://github.com/Micheledipaola/EmuBuddy) emulator.

| Tool | What it does |
|---|---|
| [`prodrive/`](prodrive/) | **PRODRIVE.COM**: a ProDOS directory as a DOS drive (`DIR`, `COPY`, `TYPE`, `DEL`...), with ProDOS text files read and written as DOS text. Under GS Transporter also `REN`, `MD`, `RD` and writing anywhere in a file |
| [`gsos/`](gsos/), [`docs/GSOS_PORT.md`](docs/GSOS_PORT.md) | **GS Transporter** (version 0.8, in progress; called PCT.GS until 0.5): runs MS-DOS on the PC Transporter under GS/OS in place of `AEPC.SYSTEM`. See [GS Transporter](#gs-transporter) below. [`gsos/disk/`](gsos/disk/) builds a 32 MB boot volume |
| [`docs/AEPC_PROTOCOL.md`](docs/AEPC_PROTOCOL.md) | What `AEPC.SYSTEM` does for the V30: start-up, IRQ, every PC port, hard disk, clock, floppy, mailbox |
| [`tools/dis816.py`](tools/) | 6502/65816 flow-tracing disassembler (Merlin 32 output); with `aepc_cfg.py` it rebuilds a byte-identical source of your own `AEPC.SYSTEM` |
| [`tools/v30check/`](tools/v30check/) | makes EmuBuddy log the instructions the card's V30 does not have, for programs that work in the emulator and crash on the card |
| [`mouse/`](mouse/) | **PCTMOUSE.COM**: an INT 33h mouse driver for DOS programs, on the IIgs mouse under GS Transporter |
| [`dos/`](dos/) | small programs: **PCTQUIT** (back to the IIgs), **APLCLOCK** (DOS date and time from the IIgs), **PCTANSI** (ANSI colours for FreeDOS), **TEXT80** (back to text after a program that stopped in graphics) |
| [`gsos/disk/freedos/`](gsos/disk/freedos/) | builds the C: disk of the 32 MB volume: FreeDOS with the OpenGEM desktop and PC/GEOS |
| [`ems/`](ems/) | **PCTEMS.SYS**: expanded memory (LIM EMS 4.0, up to 16 MB) for the PC in the IIgs's RAM, under GS Transporter (`EMS n` in `GST.CONFIG`) |
| [`net/`](net/) | **ETHER** + **PCTPKT.COM**: networking. ETHER is an AE device driver that exposes the registers of another slot as PC I/O ports. PCTPKT is a packet driver for an Uthernet II (W5100) or a CoGS card. mTCP, WATTCP and other packet driver programs run on top |

## GS Transporter

(Called PCT.GS until version 0.5. It still reads an old `PCT.CONFIG` when
there is no `GST.CONFIG`, and the settings panel then saves `GST.CONFIG`.)

GS Transporter starts the card's V30 with AE's BIOS (your own `AEPCBIOS`, not
included) and serves everything the PC asks for through GS/OS:

- **Hard disks C: and D:**: `MSDOSVOL` files (AE's format) on any GS/OS
  volume (`DISK` and `DISK2` in `GST.CONFIG`). Writes are flushed a second
  later, so nothing is lost if the IIgs is turned off.
- **Floppy drives A: and B:** on image files (360K to 1.44M), swapped while
  the PC runs; `FORMAT` makes any of these sizes. 1.2M and 1.44M are for
  image files only: the card's own drives are double density.
- **Screen** on the IIgs's own Super Hi-Res, no Color Switch needed: every
  CGA mode, text in the CGA's 16 colours (a palette per text row),
  blinking, and the 16 composite colours of games written for composite
  monitors. Or, with AE's Color Switch, on the card's own monitor output
  (`VIDEO SWITCH`): the IIgs then gives all its time to the PC, much
  quicker at 2.8 MHz. `VIDEO AUTO` picks Super Hi-Res with an
  accelerator (7 MHz or more), the Color Switch without one.
- **Keyboard and mouse**, the IIgs clock for DOS, card interrupts through
  GS/OS. The IIgs mouse (read straight from the ADB hardware) is two mice
  at once, as AE's two drivers make it: a Mouse Systems serial mouse on
  COM2 (each packet carries two readings, as AE's MOUSECOM sends them)
  and a Microsoft InPort bus mouse at 23C, IRQ 2 (AE's MOUSE), which the
  PC reads whenever it wants: quicker and smoother in Windows (its driver
  "Microsoft, or IBM PS/2"). Open Apple + click = the right button. Open Apple + 1 ... 0 = F1 ... F10; Open Apple or Option + another
  key = Alt + key; Open Apple or Option pressed and let go alone = Alt
  (Windows: the menu bar).
- **Shared folders**: PRODRIVE on any GS/OS volume, including names that
  are not valid in ProDOS. GS Transporter Tools chooses a folder to connect
  at every start (Exchange menu).
- **Network**: Ether + PCTPKT with an Uthernet II or a CoGS card.
- **Sound**: an AdLib card (YM3812, ports 388-389) and the PC speaker,
  played by the IIgs's Ensoniq. `ADLTEST` tries them.
- **Printer** (to a file or the printer port) and **COM1** on an IIgs
  serial port.
- **EMS**: up to 16 MB of expanded memory in the IIgs's RAM with
  `PCTEMS.SYS` (an AppleSqueezer's 14 MB fit; `EMS AUTO` takes all the
  free memory but 2 MB).
- **Accelerators**: the CPU's speed is measured at start-up (stock,
  ZipGS, TransWarp GS, AppleSqueezer); a faster IIgs redraws the PC's
  screen more often. An AppleSqueezer is recognised (board and core).
- **Settings panel** (Open Apple-Esc), laid out like a PC's BIOS setup:
  hard disks C: and D:, floppies, EMS, speaker, composite colours,
  printer, COM1, network, PC screen; save, restart the PC, quit. Up/down arrows
  pick a line, Return changes it (or asks for a path), left/right
  arrows go to the About screen; help for each line on the right.

Not yet: physical floppy drives, digitised sound (Sound Blaster), a
window on the Finder's desktop, EGA/VGA (the card cannot trap memory
writes, and there is no room for VGA's 64 KB at `A000`). The roadmap is in
[`docs/GSOS_PORT.md`](docs/GSOS_PORT.md). Real hardware reports are
welcome: see [Help wanted](#help-wanted-tests-on-a-real-pc-transporter).

**New in 0.8**, tried in EmuBuddy only, **not yet on a real card**:

- an AdLib card on the Ensoniq (`ADLTEST`);
- floppy images of 1.2M and 1.44M with the right drive type: `FORMAT`, and
  starting the PC from them; *1.2 and 1.44 MB Images* in the Tools;
- a shared folder connected at start-up (`SHARE`, `PRODRIVE /S`, *Shared
  Folder* in the Tools);
- *Convert Files* in the Tools (now 0.8 too): texts, spreadsheets and data
  bases between DOS or Windows and the IIgs, with bold, italics and underline
  (added on 24 December: a volume downloaded before has Tools 0.1;
  the one of 26 December has wider windows, nothing else is new).

Corrected after 0.8 (tried in EmuBuddy only; in the volume below, whose
`/BUILD` is later than `20261226-1024`; on a volume you already have, replace
`SYSTEM/START` and `GST/GS.TRANSPORTER` with the new `GS.TRANSPORTER`, and
`PRODRIVE.COM` on D: with the new one):

- shared folders on HFS: copying over a file with a long name deleted it, the
  DOS names of long names changed when files were added, names with a `/`
  could not be opened;
- PRODRIVE 1.3: `DEL *.TXT` on the shared folder left every other file, on
  ProDOS too;
- GS Transporter Tools (in volumes whose `/BUILD` is of 27 December or later;
  on a volume you have, replace `GST/GST.TOOLS`): *New Launcher…*, which is
  not ready yet, closed the Tools instead of saying so; every text to translate is now in the resource fork
  ([how to translate](gsos/tools/README.md#translations)).

Corrected in 0.8:

- PRODRIVE 1.2 writes from FreeDOS ("disc full" before);
- files copied to a 1.2M or 1.44M image put in while the PC runs could be
  damaged, with no error;
- with `VIDEO SWITCH`, disk writes were flushed only on quitting.

[Version 0.7](gsos/disk/GS.TRANSPORTER-0.7-32MB.zip) is the last one tried on
a real card.

**Tested on a real card** (first run 5 December 2026, version 0.7 on 24
December): a real PC Transporter (slot 6) in a IIgs with an AppleSqueezer v1 (2.8 MHz, 13 MB).

| Works on the real card | Notes |
|---|---|
| Start-up, MS-DOS 5 from C: | three fixes no emulator could show: NEWVIDEO's bank latch bit, finding the card exactly as AEPC does, starting the card's DRAM refresh (its PIT counter 1) |
| Drive D: (`DISK2`) | |
| EMS, 11 MB with `EMS AUTO` | `EMSTEST` 688 pages, 0 bad; `EMS4TEST` all OK. The page frame moved to `9000` (the card has no RAM at `A000`), and the page count now comes through ports 2AA-2AB (2AC-2AD read `FF`) |
| Coloured text, composite colours (`COLTEST`) | as in the emulator |
| Windows 3.0 | with the serial mouse or the InPort bus mouse; Alt opens the menus |
| Locked hard disk (`MSDOSVOL` locked, or its volume write-protected) | GS Transporter says so at start-up and waits for a key; DOS then reports "Write protect error" |
| Color Switch (`VIDEO SWITCH`) | the settings panel comes and goes, and the Finder is back after quitting (0.7) |
| FreeDOS, OpenGEM, `PCTMOUSE` | the C: disk of the 0.7 volume |
| PC/GEOS | with the mouse; use it only with an accelerator on (below) |
| Network on a CoGS, Wi-Fi | DHCP and ping, also with the volume itself on a CoGS network disk (PCTPKT 1.2) |

Solved since the first run: the very slow mouse and redraw of Windows on
Super Hi-Res, Alt in Windows's menus, Windows stopping on a locked disk, the
settings and the Finder hidden behind the Color Switch's picture, `NET`
stopping when the PC's disks are on the same CoGS.

Known limits on the real card:

- **At 2.8 MHz** the pointer in Windows is still a little jerky on Super
  Hi-Res. The InPort mouse is the smoother one in the emulator; `VIDEO
  SWITCH` (with AE's Color Switch) and an accelerator help too.
- **PC/GEOS** takes very long to load at 2.8 MHz, the first 30 seconds or
  more on a black screen.

## GS Transporter Tools

A GS/OS desktop application (`GST.TOOLS` in the `GST` folder) for
the card: it makes and enlarges the PC's hard disks (below), changes the
settings, converts texts, spreadsheets and data bases between DOS and GS/OS
(WordStar, RTF, WordPerfect, CSV, dBASE, Lotus 1-2-3; Teach, AppleWorks,
AppleWorks GS), chooses
the shared folder and the 1.2/1.44 MB floppy images, shows what is in the IIgs and tests the
card's RAM. Its text is in
the resource fork, so it can be translated (English and Italian). The
volume also gets Finder icons (`ICONS/GST.ICONS`) for GS Transporter, the
Tools, launchers, the PC hard disks and the 720K/360K floppy images. See
[gsos/tools](gsos/tools/README.md).

## Bigger hard disks (up to 32 MB)

A ProDOS file holds at most 16 MB, so a bigger PC hard disk is **two
files**, the second going on after the first, as AEPC 2.0's two-part
drives: in `GST.CONFIG`

```
DISK /GS.TRANSPORTER/BIGVOL + /GS.TRANSPORTER/BIGVOL.2
```

(`DISK2` too). The limit is about 32 MB (963 cylinders of 4 heads and 17
sectors: the PC's sector number has 16 bits). The files are sparse: on
ProDOS they take only the space the PC has written.

GS Transporter Tools makes them:

- **File → New Disk Image…**: an empty disk of 16 or 32 MB, partitioned
  and formatted (FAT16). It has no system: start the PC from a DOS floppy
  and `SYS C:` if it should boot.
- **File → Enlarge Disk…**: a bigger copy (24 or 32 MB) of a disk, with
  all its files; the disk itself is only read. Before writing anything it
  checks that the chosen volume has room for the files in use; if not, it
  says how much is needed and stops. The clusters keep their
  size and their numbers, so the folders and files are exactly as before;
  only the FAT gets longer (FAT12 becomes FAT16) and there is more free
  space.

Both end by offering to write the new `DISK` line in
`*/GST/GST.CONFIG` (or `*/SYSTEM/GST.CONFIG` on an older volume) (*Use
as C:*); it counts from the next start of
GS Transporter. A disk made by AEPC 2.0 in two parts should work the same
way, but that has not been tried. `tools/pcdisk.py` does the same on a
Mac or PC (new, enlarge, split).

## Quick start

**Shared ProDOS folder**

    PRODRIVE /VOLUME/DIR E:

**GS Transporter**

1. Download [`gsos/disk/GS.TRANSPORTER-0.8-32MB.zip`](gsos/disk/GS.TRANSPORTER-0.8-32MB.zip)
   (GitHub: the file, then *Download raw file*) and write `GS.TRANSPORTER.32MB.po` to a 32 MB volume (CFFA3000, BOOTi, an SD or SCSI
   partition). It boots GS/OS 6.0.1 straight into GS Transporter.
   Everything is in the **`GST` folder**: `GS.TRANSPORTER` (also started
   from the Finder), `GST.TOOLS`, `GST.CONFIG` and your `AEPCBIOS`.
   `SYSTEM/START` is a copy of GS Transporter for the automatic start; it
   finds `AEPCBIOS` and `GST.CONFIG` in `/GST`. (GS Transporter looks for
   them next to itself first, then in `*/GST/`: a copy in any folder with
   its own BIOS and settings works too, and so do older volumes with
   everything in `SYSTEM`.)
2. **AEPCBIOS** (the PC Transporter's BIOS, Applied Engineering's code, not
   included): copy the file `AEPCBIOS` from the `AEPC` folder of your PC
   Transporter disk to **`/GS.TRANSPORTER/GST/AEPCBIOS`** (ProDOS type `$06`
   BIN, 8 KB). Without it GS Transporter stops at start-up and says where it looks.
3. The PC's hard disk C: (`MSDOSVOL`) is ready: it starts FreeDOS and the
   OpenGEM desktop; type `PCTQUIT` to go back to the IIgs. `GEOS` starts PC/GEOS:
   **use it only with an accelerator on**. At 2.8 MHz it takes very long to
   load, the first 30 seconds or more on a black screen: wait. OpenGEM is the
   desktop for a IIgs at its own speed.
   To use your own MS-DOS disk made by AEPC, copy your `MSDOSVOL` over it, or
   write its path on the `DISK` line of `/GS.TRANSPORTER/GST/GST.CONFIG`.
   Drive D: is `/GS.TRANSPORTER/MSDOSVOL2`, a formatted 8 MB disk with the DOS
   tools and mTCP already on it (the `DISK2` line; put a `#` in front of it for no
   D:). For EMS, add `DEVICE=D:\PCTEMS.SYS` to `C:\CONFIG.SYS` once
   (FreeDOS's `FDCONFIG.SYS` has it).
4. Start the IIgs from the volume. Settings: Open Apple-Esc.
5. Copy the DOS tools from drive B: to C: (see below).

**The DOS tools (drive B:)**

The tools are already on drive D: (`MSDOSVOL2`), and on drive B:
(`DOSTOOLS.720`, a 720K floppy image; the `FLOPPYB` line of
`GST.CONFIG`). With your own `MSDOSVOL` as C:, run them from D: (`d:`, then `emstest`), or copy them to
C: (step 2).

| File | What it does |
|---|---|
| `PRODRIVE.COM` | a GS/OS folder (or volume) as a DOS drive |
| `PCTEMS.SYS` | EMS driver (LIM 4.0) for the memory GS Transporter gives the PC |
| `PCTPKT.COM` | packet driver for the network (Ether), for mTCP |
| `PCTMOUSE.COM` | mouse driver (INT 33h) |
| `APLCLOCK.COM`, `PCTQUIT.COM`, `PCTANSI.COM`, `TEXT80.COM` | see [`dos/`](dos/) |
| `ADLTEST.COM` | AdLib card and speaker test |
| `EMSTEST.COM`, `EMS4TEST.COM` | EMS tests |
| `COLTEST.COM` | coloured text and composite colours test |
| `README.TXT` | the same in short |

1. In DOS: `dir b:`. If it answers with an error, open the settings
   (Open Apple-Esc): the line *Floppy B:* must be
   `/GS.TRANSPORTER/DOSTOOLS.720`.
2. `copy b:*.* c:\`
3. **Shared folders**: first add `LASTDRIVE=Z` to `C:\CONFIG.SYS` and
   restart (without it DOS stops at the last real drive and PRODRIVE
   fails). The volume has a folder for this, `/GS.TRANSPORTER/SHARED`:
   the FreeDOS disk connects it as drive E: at start-up, with
   `prodrive /s` in `AUTOEXEC.BAT` (the `SHARE` line of `GST.CONFIG`, or
   *Exchange, Shared Folder* in GS Transporter Tools). By hand:
   `prodrive /GS.TRANSPORTER/SHARED E:` (any GS/OS folder or
   volume works the same way; HFS needs `HFS.FST` in `System/FSTs`). Names
   DOS cannot have are shown like `LET~RT9S.TXT`. Then `dir e:`. Files saved there from DOS
   are files of that GS/OS folder; text files are converted both ways
   (tested on a real card: a file saved with EDIT opens in Teach).
4. **EMS**: `edit c:\config.sys`, add the line `DEVICE=D:\PCTEMS.SYS`
   (or `C:\PCTEMS.SYS` if you copied it),
   save. Then Open Apple-Esc, down arrow to *EMS memory*, Return until it
   shows `auto` (or a size),
   `S` (save), `Q` (quit), and start GS Transporter again. In DOS, `mem` lists the
   EMS memory; `emstest` and `ems4test` should end with OK.
5. **Network**: put the network card's slot in `GST.CONFIG` (`ETHER 4`,
   or the Network card line in the settings), restart, then `d:\net` loads PCTPKT and
   gets an address with DHCP. mTCP's programs are in `D:\MTCP` (`PING`,
   `HTGET`, `TELNET`, `FTP`, `SNTP`, `PKTTOOL`): `ping www.brutman.com`.
   mTCP is Michael Brutman's, GNU GPL v3 (`D:\MTCP\COPYING.TXT`;
   source at http://www.brutman.com/mTCP/).
6. **Colours**: `coltest`.

The same files are in this repository: [`prodrive/`](prodrive/),
[`ems/`](ems/), [`net/`](net/) and [`gsos/test/`](gsos/test/).

**Network under GS Transporter**: put `ETHER 4` (the network card's slot) in
`GST.CONFIG` next to GS Transporter, then run `PCTPKT` and mTCP in DOS.

**Network under AEPC**

1. Copy `net/ETHER` to `/AEPC/AEPC.DRIVERS` as ProDOS type `$6D`, aux `$1000`.
2. In the PC Transporter Control Panel choose *Configure Drivers*, then *Load
   Device Driver*, then `ETHER`, and give the slot of the network card.
3. Choose *Save Configuration*.
4. In DOS, run `PCTPKT`, then mTCP's `DHCP`, `PING`, `FTP`, `HTGET`, and so on.

Each folder's README has the details and the limits.

## Help wanted: tests on a real PC Transporter

Everything here was developed in an emulator. Some things can only be
answered by a real card. If you have one, these tests take a few minutes;
please report what you see in the
[Issues](https://github.com/Micheledipaola/pct-tools/issues) (a photo of
the screen is fine), with your card's RAM size and your IIgs (ROM 01 or 3,
accelerator, memory).

### 1. Which memory does the V30 see above 640 KB?

First answer (5 December 2026, one card): `A000` is **not** RAM, so the
EMS page frame moved to `9000`. Still open: whether a Hercules (720 × 348)
mode is possible (it would need RAM at `B000`, steps 4-7), and whether
other cards behave the same. It works under AE's own `AEPC.SYSTEM` as well as GS Transporter. It
writes into memory that AE's software may use, so restart the PC
afterwards.

1. Start MS-DOS on the card as usual.
2. Type `debug` and press Return.
3. `d a000:0 l 40` and note what it shows. Bytes other than all `FF` mean
   the V30 sees RAM at `A000`.
4. `e b000:0 11 22 33 44`
5. `d b000:0 l 10`: the first four bytes should read `11 22 33 44`.
6. Look at the top left corner of the screen. If characters changed after
   step 4, `B000` is only a mirror of the CGA's video memory, not RAM of
   its own.
7. `e b400:0 55 66`, then `d b400:0 l 4`: it should show `55 66`.
8. `q` to leave DEBUG, then restart the PC.

### 2. GS Transporter on your IIgs

What you need: the volume from Quick start (steps 1-3), and a photo of the
screen for each step.

1. **Start-up.** Start the IIgs from the volume. GS Transporter shows a text
   screen for 2 seconds: the card's slot, `AEPCBIOS`, the line
   `This IIgs: CPU about ... MHz, ...K of RAM` (and the AppleSqueezer
   line if you have one), the hard disks. Then the PC's screen. Note the
   line with and without an accelerator (it is also in Open Apple-Esc,
   right arrow: the About screen).
2. **DOS.** FreeDOS and OpenGEM (or your own DOS) should start from C:. Then, in
   DOS, type `dir d:`: drive D: is `MSDOSVOL2`, with the DOS tools.
3. **Tools.** `copy b:*.* c:\` (drive B: is the DOSTOOLS floppy image).
4. **EMS.** With your own DOS, add `DEVICE=D:\PCTEMS.SYS` to
   `C:\CONFIG.SYS` (the FreeDOS disk has it). Then Open Apple-Esc, down arrow to
   *EMS memory*, Return until it shows `auto`, `S` (save), `Q` (quit), and start GS Transporter again.
   Run `mem` (it should list EMS), then `emstest` and `ems4test`: both
   should end with OK.
5. **Colours.** `coltest`: coloured text, then (a key) the 16 composite
   colours, then (a key) back to DOS.

### 3. If GS Transporter does not start

- **`PC Transporter in slot none found.`** The next line says, for each
  slot 7 to 1, where the check stopped: `1` the card's registers do not
  answer, `2` its pointer does not count, `3` its memory does not answer,
  `+` found. Check the Control Panel: the card's slot must be set to
  *Your Card*.
- **Anything else** (a crash, a black or striped screen): use the debug
  build. Copy [`gsos/test/GST.DEBUG`](gsos/test/GST.DEBUG) over
  `/GS.TRANSPORTER/SYSTEM/START` (ProDOS type `$B3`, e.g. with CiderPress). It
  prints `#01`, `#02`... before each start-up step and goes on after 3
  seconds (or a key), then shows a status line for 15 seconds:
  `acc nnnn port pppp 32:xx 31:xx`. `acc` counts the V30's port accesses:
  if it stays at `0000`, the V30 is not running the BIOS. A photo of the
  last screen tells where it stopped.

## Building

Tools needed: `nasm`, plus Python 3 with `py65` for the 6502 driver.

    ./build.sh

The built files (`.COM`, `ETHER`) are committed too, so nothing has to be
built to use them.

The 32 MB volume: `gsos/disk/mkhd.sh System.Disk.po OUT.po` with Apple's
System Disk of System 6.0.1 (see [gsos/disk](gsos/disk/README.md)).

## Status

| Tool | EmuBuddy | Real PC Transporter |
|---|---|---|
| PRODRIVE | tested | tested (a file saved with EDIT opens in Teach) |
| ETHER + PCTPKT with Uthernet II | tested under AEPC (DHCP, ping, HTTP) and GS Transporter (DHCP, ping) | not yet |
| GS Transporter | 0.8 tested | 0.8 not yet; 0.7 tested: MS-DOS, FreeDOS, Windows 3.0, OpenGEM, Color Switch, EMS, drive D: (see [above](#gs-transporter)) |
| PCTPKT with CoGS | version 1.2 follows the CoGS SDK 1.0; tested on a simulated card (`net/test/cogs_sim.py`) | tested on Wi-Fi: DHCP and ping, also with the disks on the same CoGS |
| PCTMOUSE | tested with OpenGEM, PC/GEOS and Windows 3.0 | tested with OpenGEM and PC/GEOS |
| PCTANSI, APLCLOCK, PCTQUIT, TEXT80 | tested | the coloured prompt shows; the others not reported yet |

Reports from real hardware are welcome.

## Thanks

To Applied Engineering for the PC Transporter; to R. Belmont and Peter
Ferrie for its emulation in MAME; to portwally for
[EmuBuddy](https://github.com/portwally/EmuBuddy), where most of this was
tested; to Daniel Hepper for font8x8 (public domain, the screen font);
to Michael Brutman for mTCP; and to the whole wonderful Apple II
community, which tirelessly uses and builds hardware and software for
computers that should have been gone last century, and instead still
show how much they had, and have, to give. Apple II Forever!

## License

MIT, see [LICENSE](LICENSE). mTCP, which is not included here, is
(C) Michael Brutman, GPL v3: <https://www.brutman.com/mTCP/>.
