# Networking for the PC Transporter

Two pieces give the PC Transporter's DOS a network card that sits in another
Apple II slot. The card can be an Uthernet II (W5100) or a CoGS. Any packet
driver program then runs on top, for example mTCP (DHCP, FTP, Telnet, HTTP,
NetDrive) or WATTCP.

| File | What it is |
|---|---|
| `ETHER` | AE device driver (ProDOS type `$6D`, aux `$1000`), built from `ETHER.S` |
| `PCTPKT.COM` | DOS packet driver, built from `PCTPKT.ASM` |
| `NETTEST.COM` | bring-up test: prints the slot and reads W5100 registers |
| `COGSTEST.COM` | CoGS test, step by step: registers, flush, PING, NETINFO with the bytes that come back |
| `asm6502.py` | small two-pass 6502 assembler (needs `py65`) used for `ETHER.S` |

## ETHER: a slot's registers as PC I/O ports

ETHER is loaded like AE's own drivers. It goes in `AEPC.DRIVERS` and is
loaded from the Control Panel, which asks which slot to assign it to. That
answer is the slot of the network card. It is saved with *Save
Configuration*, so DOS programs never need to be told where the card is.

| Port | Read | Write |
|---|---|---|
| `300h`–`30Fh` | register `$C0n0`–`$C0nF` | register `$C0n0`–`$C0nF` |
| `310h`–`312h` | | PC linear address of a block (low, middle, high) |
| `313h`–`314h` | | block length (low, high) |
| `315h` | | register number (0–15) for the block |
| `316h` | slot number | `1`: register → PC memory, `2`: PC memory → register |
| `317h` | the same | GS Transporter only. `1`: an exchange with the card begins, `0`: it is over |

A block transfer moves the whole count on the 6502 side, from or to one
register. It uses the same `$CF00` window that AE's own commands use, and it
saves and restores the window pointer. With that, a W5100 data register or
a CoGS FIFO is read at 6502 speed, not one I/O trap per byte.

The layout copies AE's drivers: a vector header, a probe, a Control Panel
page (copied from `PICLPT1`), and a resident part that `AEPC.SYSTEM`
relocates. The resident part holds the name, the device name, the port
table, the init and poll entries, and the code. See the comments in
`ETHER.S`.

Build: `python3 asm6502.py ETHER.S ETHER` (or `./build.sh` at the top), then copy the file into
`/AEPC/AEPC.DRIVERS` as type `$6D`, aux `$1000`.

## PCTPKT: packet driver

`PCTPKT [0x60..0x80] [/M:xx:xx:xx:xx:xx:xx]` follows the FTP Software
packet driver spec, class 1 (Ethernet), basic functions 1–7. At load it reads
the slot from port `316h` and identifies the card:

- **CoGS**: ID register reads `$A2`, VERSION is nonzero, STATUS is not
  `$FF`. PCTPKT flushes the FIFOs and reads the MAC to use from `NETINFO`. It
  then opens the link layer in bridge mode with `LINK_OPEN $80` (poll mode,
  firmware 1.26 or later), or `LINK_OPEN 0` on older firmware. Frames go out
  with `LINK_FRAME $41`. They come in with `LINK_POLL $44`, gated by LINKQ
  (register +4), or as `$96` events without poll mode. Since version 1.1 it
  follows the rules of the Technical Reference's chapter 9 (and the CoGS SDK
  1.0): `NETINFO` after the open; on Wi-Fi, where the card and the PC share
  one MAC, the DHCP messages carry a MAC of their own (bit `$02` set, in
  `chaddr` and in option 61, broadcast flag on), so the router gives the PC
  its own address and not the card's; the address seen in the PC's ARP
  packets is reported with `LINK_IP`.
- **Uthernet II**: W5100 reset, then auto-increment and indirect mode,
  SHAR, 8 KB of RX and TX for socket 0, and socket 0 in MACRAW with the MAC
  filter. The default MAC is `02:50:43:54:00:0s` (locally administered,
  `s` = slot); `/M` sets another one.

Receive is polled. Nothing in the PC Transporter carries a slot interrupt
to the V30, so PCTPKT chains INT 08h (18.2 Hz) and also polls after every
send. Each poll drains up to 16 frames and hands them to the receiver
upcalls (`AX=0`, then `AX=1`). The timer path switches to its own stack. A
busy counter keeps the timer out while the API is talking to the card.

Build: `nasm -f bin -o PCTPKT.COM PCTPKT.ASM`.

One CoGS can serve the PC's network and, to GS/OS, the network disks the
PC's hard disks are on. The two must not talk to the card at the same time:
since version 1.2 PCTPKT brackets each exchange with port `317h`, GS
Transporter makes no GS/OS call meanwhile, and during its own GS/OS calls the
PC's accesses to the card wait. Under `AEPC.SYSTEM` nothing does this.

## Tested

In EmuBuddy (PC Transporter in slot 2, Uthernet II in slot 4, slirp):
ETHER loaded and saved from the Control Panel; `NETTEST` reads slot 4,
W5100 MR `03`, RTR `07D0`, and the same bytes by block transfer. mTCP 2020:
`DHCP` gets a lease, `PING` 3/3, and `HTGET` downloads a 64 KB file intact
(same MD5).

The CoGS path is written to the CoGS Technical Reference. First run on a
real CoGS (5 December 2026, under GS Transporter): the card is found (ID `A2`,
STATUS `50`) but did not answer NETINFO. PCTPKT now waits for SYNC to
move after the flush, as the reference says, before it sends a command;
`COGSTEST.COM` shows each step.

`test/cogs_sim.py` runs `PCTPKT.COM` on a simulated 8086 against a simulated
card and router (DHCP, ARP, unicast; Wi-Fi, wired, firmware before 1.26).
Versions 1.1 and 1.2 pass; for 1.2 it also checks that every exchange with
the card is between two writes to port `317h`. On a real CoGS (24 December 2026, slot 7, Wi-Fi) it
gets its own address with mTCP's `DHCP`, and `PING www.brutman.com` answers
4 out of 4 (165 ms). With the volume itself on a CoGS network disk, 1.1
stopped in `DHCP`; 1.2 gets its address and `PING` answers.
