# PCT Tools

By **Michele Di Paola** — MIT License.

Tools for the **Applied Engineering PC Transporter**, the 8086/V30 card for
the Apple II and Apple IIGS. They run under MS-DOS on the card and work
through its own 6502 driver (`AEPC.SYSTEM`), so they are meant for real
hardware. They were developed and tested in the
[EmuBuddy](https://github.com/Micheledipaola/EmuBuddy) emulator.

| Tool | What it does |
|---|---|
| [`prodrive/`](prodrive/) | **PRODRIVE.COM**: a ProDOS directory as a DOS drive (`DIR`, `COPY`, `TYPE`, `DEL`...), with ProDOS text files read and written as DOS text |
| [`gsos/`](gsos/), [`docs/GSOS_PORT.md`](docs/GSOS_PORT.md) | **PCT.GS** (in progress): a native GS/OS host to replace `AEPC.SYSTEM`. It boots MS-DOS from `MSDOSVOL` through GS/OS and runs it on the IIgs's own screen, keyboard and mouse (Windows 3.0 runs), with the IIgs clock, card interrupts through GS/OS, PRODRIVE folders on any GS/OS volume, floppy images for A: and B:, the network through Ether, a printer (file or printer port), COM1 on an IIgs serial port, EMS in the IIgs's memory, and a settings panel. [`gsos/disk/`](gsos/disk/) builds a 32 MB boot volume |
| [`docs/AEPC_PROTOCOL.md`](docs/AEPC_PROTOCOL.md) | What `AEPC.SYSTEM` does for the V30: start-up, IRQ, every PC port, hard disk, clock, floppy, mailbox |
| [`tools/dis816.py`](tools/) | 6502/65816 flow-tracing disassembler (Merlin 32 output); with `aepc_cfg.py` it rebuilds a byte-identical source of your own `AEPC.SYSTEM` |
| [`ems/`](ems/) | **PCTEMS.SYS**: expanded memory (LIM EMS 4.0) for the PC in the IIgs's RAM, under PCT.GS (`EMS n` in `PCT.CONFIG`) |
| [`net/`](net/) | **ETHER** + **PCTPKT.COM**: networking. ETHER is an AE device driver that exposes the registers of another slot as PC I/O ports. PCTPKT is a packet driver for an Uthernet II (W5100) or a CoGS card. mTCP, WATTCP and other packet driver programs run on top |

## Quick start

**Shared ProDOS folder**

    PRODRIVE /VOLUME/DIR E:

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
