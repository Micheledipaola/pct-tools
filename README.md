# PCT Tools

Tools for the **Applied Engineering PC Transporter**, the 8086/V30 card for
the Apple II and Apple IIGS. They run under MS-DOS on the card and work
through its own 6502 driver (`AEPC.SYSTEM`), so they are meant for real
hardware. They were developed and tested in the
[EmuBuddy](https://github.com/Micheledipaola/EmuBuddy) emulator.

| Tool | What it does |
|---|---|
| [`prodrive/`](prodrive/) | **PRODRIVE.COM**: a ProDOS directory as a DOS drive (`DIR`, `COPY`, `TYPE`, `DEL`...), with ProDOS text files read and written as DOS text |
| [`gsos/`](gsos/), [`docs/GSOS_PORT.md`](docs/GSOS_PORT.md) | **PCT.GS** (in progress): a native GS/OS host to replace `AEPC.SYSTEM`. Today it boots MS-DOS from `MSDOSVOL` through GS/OS and runs it on the IIgs's own screen and keyboard, with the date from the IIgs clock |
| [`docs/AEPC_PROTOCOL.md`](docs/AEPC_PROTOCOL.md) | What `AEPC.SYSTEM` does for the V30: start-up, IRQ, every PC port, hard disk, clock, floppy, mailbox |
| [`tools/dis816.py`](tools/) | 6502/65816 flow-tracing disassembler (Merlin 32 output); with `aepc_cfg.py` it rebuilds a byte-identical source of your own `AEPC.SYSTEM` |
| [`net/`](net/) | **SLOTIO** + **PCTPKT.COM**: networking. SLOTIO is an AE device driver that exposes the registers of another slot as PC I/O ports. PCTPKT is a packet driver for an Uthernet II (W5100) or a CoGS card. mTCP, WATTCP and other packet driver programs run on top |

## Quick start

**Shared ProDOS folder**

    PRODRIVE /VOLUME/DIR E:

**Network**

1. Copy `net/SLOTIO` to `/AEPC/AEPC.DRIVERS` as ProDOS type `$6D`, aux `$1000`.
2. In the PC Transporter Control Panel choose *Configure Drivers*, then *Load
   Device Driver*, then `SLOTIO`, and give the slot of the network card.
3. Choose *Save Configuration*.
4. In DOS, run `PCTPKT`, then mTCP's `DHCP`, `PING`, `FTP`, `HTGET`, and so on.

Each folder's README has the details and the limits.

## Building

Tools needed: `nasm`, plus Python 3 with `py65` for the 6502 driver.

    ./build.sh

The built files (`.COM`, `SLOTIO`) are committed too, so nothing has to be
built to use them.

## Status

| Tool | EmuBuddy | Real PC Transporter |
|---|---|---|
| PRODRIVE | tested | not yet |
| SLOTIO + PCTPKT with Uthernet II | tested (DHCP, ping, HTTP) | not yet |
| PCTPKT with CoGS | written to the CoGS technical reference, not yet run | not yet |

Reports from real hardware are welcome.

## License

MIT, see [LICENSE](LICENSE). mTCP, which is not included here, is
(C) Michael Brutman, GPL v3: <https://www.brutman.com/mTCP/>.
