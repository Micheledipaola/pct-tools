# PCTEMS: expanded memory for GS Transporter

`PCTEMS.SYS` gives MS-DOS expanded memory (LIM EMS 4.0) in the IIgs's own
RAM, up to 16 MB (an AppleSqueezer GS has 14 MB). `EMS AUTO` in
`GST.CONFIG` takes all the free memory but 2 MB. It needs GS Transporter 0.6 or later; under AEPC.SYSTEM it installs nothing.

## Setting it up

1. In `GST.CONFIG` (next to GS Transporter) add a line with the size in KB, for
   example `EMS 1024`. Or open the settings in GS Transporter (Open Apple-Esc),
   press `8` until it shows the size you want, then `S` to save.
2. Start GS Transporter again. Its start-up screen says
   `EMS: 1024K in IIgs memory, page frame at $9000`.
3. Copy `PCTEMS.SYS` to the PC's `C:\` and add to `CONFIG.SYS`:
   `DEVICE=C:\PCTEMS.SYS`
4. Restart the PC. `MEM` shows the EMS memory.

With EMS on, DOS has 576 KB instead of 640: the top 64 KB of the card's
memory (`90000-9FFFF`) is the page frame (`9000`). A real PC Transporter
has no RAM at `A0000` (reads give `FF`, writes are lost), so the frame
cannot go above 640 KB. (Before 5 December 2026 the frame was at `9C00`,
with three windows at `A000-ABFF`: that worked only in the emulator.)

## Speed

The pages live in the IIgs, so mapping a page means copying 16 KB out of
the card and 16 KB in, through the 1 MHz slot bus: about 0.15 s on a
2.8 MHz IIgs. That suits RAM disks (`RAMDRIVE.SYS 512 /A`), disk caches
and programs that keep big documents in EMS. Programs that switch pages
all the time will be slow.

## Files

| File | |
|---|---|
| `PCTEMS.ASM`, `PCTEMS.SYS` | the driver (NASM: `nasm -f bin -o PCTEMS.SYS PCTEMS.ASM`) |
| `EMSTEST.ASM`, `EMSTEST.COM` | writes every free page through every window, reads them back |
| `EMS4TEST.ASM`, `EMS4TEST.COM` | checks the LIM 4.0 functions (names, move/exchange, reallocation, several pages at once, the whole and partial map) |

How GS Transporter and the driver talk is in `docs/GSOS_PORT.md`.
