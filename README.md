# PCT Tools

By **Michele Di Paola** — MIT License.

Tools for the **Applied Engineering PC Transporter**, the 8086/V30 card for
the Apple II and Apple IIGS. The main one is **PCT.GS**, a native GS/OS
program that replaces AE's own `AEPC.SYSTEM` on the IIgs. The DOS tools run
under MS-DOS on the card, with PCT.GS or with `AEPC.SYSTEM`. They are meant
for real hardware and were developed and tested in the
[EmuBuddy](https://github.com/Micheledipaola/EmuBuddy) emulator.

| Tool | What it does |
|---|---|
| [`prodrive/`](prodrive/) | **PRODRIVE.COM**: a ProDOS directory as a DOS drive (`DIR`, `COPY`, `TYPE`, `DEL`...), with ProDOS text files read and written as DOS text. Under PCT.GS also `REN`, `MD`, `RD` and writing anywhere in a file |
| [`gsos/`](gsos/), [`docs/GSOS_PORT.md`](docs/GSOS_PORT.md) | **PCT.GS** (version 0.5, in progress): runs MS-DOS on the PC Transporter under GS/OS in place of `AEPC.SYSTEM`. See [PCT.GS](#pctgs) below. [`gsos/disk/`](gsos/disk/) builds a 32 MB boot volume |
| [`docs/AEPC_PROTOCOL.md`](docs/AEPC_PROTOCOL.md) | What `AEPC.SYSTEM` does for the V30: start-up, IRQ, every PC port, hard disk, clock, floppy, mailbox |
| [`tools/dis816.py`](tools/) | 6502/65816 flow-tracing disassembler (Merlin 32 output); with `aepc_cfg.py` it rebuilds a byte-identical source of your own `AEPC.SYSTEM` |
| [`ems/`](ems/) | **PCTEMS.SYS**: expanded memory (LIM EMS 4.0, up to 16 MB) for the PC in the IIgs's RAM, under PCT.GS (`EMS n` in `PCT.CONFIG`) |
| [`net/`](net/) | **ETHER** + **PCTPKT.COM**: networking. ETHER is an AE device driver that exposes the registers of another slot as PC I/O ports. PCTPKT is a packet driver for an Uthernet II (W5100) or a CoGS card. mTCP, WATTCP and other packet driver programs run on top |

## PCT.GS

PCT.GS starts the card's V30 with AE's BIOS (your own `AEPCBIOS`, not
included) and serves everything the PC asks for through GS/OS:

- **Hard disk**: `MSDOSVOL` (AE's format) on any GS/OS volume. Writes are
  flushed a second later, so nothing is lost if the IIgs is turned off.
- **Floppy drives A: and B:** on image files (360K to 1.44M), swapped while
  the PC runs; `FORMAT` makes 360K and 720K images.
- **Screen** on the IIgs's own Super Hi-Res, no Color Switch needed: every
  CGA mode, text in the CGA's 16 colours (a palette per text row),
  blinking, and the 16 composite colours of games written for composite
  monitors.
- **Keyboard and mouse** (a Mouse Systems mouse on COM2), the IIgs clock
  for DOS, card interrupts through GS/OS.
- **Shared folders**: PRODRIVE on any GS/OS volume, including names that
  are not valid in ProDOS.
- **Network**: Ether + PCTPKT with an Uthernet II or a CoGS card.
- **Printer** (to a file or the printer port) and **COM1** on an IIgs
  serial port.
- **EMS**: up to 16 MB of expanded memory in the IIgs's RAM with
  `PCTEMS.SYS` (an AppleSqueezer's 14 MB fit; `EMS AUTO` takes all the
  free memory but 2 MB).
- **Accelerators**: the CPU's speed is measured at start-up (stock,
  ZipGS, TransWarp GS, AppleSqueezer); a faster IIgs redraws the PC's
  screen more often. An AppleSqueezer is recognised (board and core).
- **Settings panel** (Open Apple-Esc): disk, floppies, network, speaker,
  printer, COM1, EMS, composite colours; save, restart the PC, quit.

Not yet: physical floppy drives, sound beyond the speaker's clicks, a
window on the Finder's desktop. The roadmap is in
[`docs/GSOS_PORT.md`](docs/GSOS_PORT.md). Real hardware reports are
welcome.

## Quick start

**Shared ProDOS folder**

    PRODRIVE /VOLUME/DIR E:

**PCT.GS**

1. Download [`gsos/disk/PCT.GS-0.5-32MB.zip`](gsos/disk/PCT.GS-0.5-32MB.zip)
   (GitHub: the file, then *Download raw file*) and write `PCT.GS.32MB.po` to a 32 MB volume (CFFA3000, BOOTi, an SD or SCSI
   partition). It boots GS/OS 6.0.1 straight into PCT.GS.
2. **AEPCBIOS** (the PC Transporter's BIOS, Applied Engineering's code, not
   included): copy the file `AEPCBIOS` from the `AEPC` folder of your PC
   Transporter disk to **`/PCT.GS/SYSTEM/AEPCBIOS`** (ProDOS type `$06`
   BIN, 8 KB). Without it PCT.GS stops at start-up and says where it looks.
3. Copy your `MSDOSVOL` (the PC's hard disk made by AEPC) to `/PCT.GS/`,
   or write its path on the `DISK` line of `/PCT.GS/SYSTEM/PCT.CONFIG`.
4. Start the IIgs from the volume. Settings: Open Apple-Esc.

**EMS under PCT.GS**: `EMS 1024` in `PCT.CONFIG` (or key 8 in the
settings), then `DEVICE=C:\PCTEMS.SYS` in the PC's `CONFIG.SYS`.

**Network under PCT.GS**: put `ETHER 4` (the network card's slot) in
`PCT.CONFIG` next to PCT.GS, then run `PCTPKT` and mTCP in DOS.

**Network under AEPC**

1. Copy `net/ETHER` to `/AEPC/AEPC.DRIVERS` as ProDOS type `$6D`, aux `$1000`.
2. In the PC Transporter Control Panel choose *Configure Drivers*, then *Load
   Device Driver*, then `ETHER`, and give the slot of the network card.
3. Choose *Save Configuration*.
4. In DOS, run `PCTPKT`, then mTCP's `DHCP`, `PING`, `FTP`, `HTGET`, and so on.

Each folder's README has the details and the limits.

## Building

Tools needed: `nasm`, plus Python 3 with `py65` for the 6502 driver.

    ./build.sh

The built files (`.COM`, `ETHER`) are committed too, so nothing has to be
built to use them.

## Status

| Tool | EmuBuddy | Real PC Transporter |
|---|---|---|
| PRODRIVE | tested | not yet |
| ETHER + PCTPKT with Uthernet II | tested under AEPC (DHCP, ping, HTTP) and PCT.GS (DHCP, ping) | not yet |
| PCT.GS | phases 1-6 tested | not yet |
| PCTPKT with CoGS | written to the CoGS technical reference, not yet run | not yet |

Reports from real hardware are welcome.

## License

MIT, see [LICENSE](LICENSE). mTCP, which is not included here, is
(C) Michael Brutman, GPL v3: <https://www.brutman.com/mTCP/>.
