# PCTEMS: expanded memory for PCT.GS

`PCTEMS.SYS` gives MS-DOS expanded memory (LIM EMS 4.0) in the IIgs's own
RAM, up to 16 MB (an AppleSqueezer GS has 14 MB). `EMS AUTO` in
`PCT.CONFIG` takes all the free memory but 2 MB. It needs PCT.GS 0.5 or later; under AEPC.SYSTEM it installs nothing.

## Setting it up

1. In `PCT.CONFIG` (next to PCT.GS) add a line with the size in KB, for
   example `EMS 1024`. Or open the settings in PCT.GS (Open Apple-Esc),
   press `8` until it shows the size you want, then `S` to save.
2. Start PCT.GS again. Its start-up screen says
   `EMS: 1024K in IIgs memory, page frame at $9C00`.
3. Copy `PCTEMS.SYS` to the PC's `C:\` and add to `CONFIG.SYS`:
   `DEVICE=C:\PCTEMS.SYS`
4. Restart the PC. `MEM` shows the EMS memory.

With EMS on, DOS has 624 KB instead of 640: the top 16 KB and the card
RAM at `A0000-ABFFF` make the page frame (`9C00`). `EMS 1024 LOW` puts the
frame at `9000` instead (DOS then has 576 KB).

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

How PCT.GS and the driver talk is in `docs/GSOS_PORT.md`.
