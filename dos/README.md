# Small DOS programs

- **PCTQUIT.COM** leaves the PC and goes back to the IIgs.
- **APLCLOCK.COM** sets the DOS date and time from the IIgs's clock.
- **PCTANSI.COM** gives ANSI colours and cursor moves to a DOS without
  `ANSI.SYS`. It takes INT 29h, which FreeDOS's console uses for every
  character. With it the prompt of Applied Engineering's disks works:
  `PROMPT $e[1;35mApplied Engineering$e[36m PC/Transporter ($d $t$h$h$h)$e[K$_$p$g`
- **TEXT80.COM**, after a program that stopped in a graphics mode, waits for a
  key and goes back to text. (In graphics mode FreeCOM's `CLS` draws vertical
  lines.)

PCTQUIT and APLCLOCK are new programs with the names of Applied
Engineering's: they use the same ports
([docs/AEPC_PROTOCOL.md](../docs/AEPC_PROTOCOL.md), 7 and 9), so they are meant
to work under `AEPC.SYSTEM` too, which is not tested. MIT License. Build:
`nasm -f bin -o NAME.COM NAME.ASM`.
