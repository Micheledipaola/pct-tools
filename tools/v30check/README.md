# v30check: instructions the card's V30 does not have

EmuBuddy's PC processor (libx86emu) also runs 386 instructions. A program
built for the 386 works there, and on the real card it crashes: the V30 has
no "invalid opcode" trap, it just runs on into garbage. PC/GEOS did this.

`v30check.py` adds a check to EmuBuddy's source
([the fork with the PC Transporter](https://github.com/Micheledipaola/EmuBuddy),
branch `pc-transporter`):

    python3 v30check.py EmuBuddy/emubuddy/src/x86emu/decode.c
    cmake -G Ninja -B build -S EmuBuddy/emubuddy/src
    cmake --build build --target gsplus-sdl

Run the program in that EmuBuddy, using as much of it as you can: only what
runs is checked. Its output has one line for each place found:

    DIAG 1 2da0:a7cd 66 56 66 57 66 51 9c 66 52 66 8b c8 tsc 10302161

that is the kind, the address, the bytes there and when. The kinds:

| Kind | What | On the V30 |
|---|---|---|
| 1 | a prefix `64`-`67`, or 32-bit registers | not there: the program crashes |
| 2 | `0F`, `63`, `D6`, `F1` | not there, or other instructions |
| 3 | `AAM`, `AAD` with a number other than ten | may give other results |
| 4, 5 | shifts by more than 31 | the V30 shifts by the whole count |
| 6 | `PUSH SP` | pushes the new SP, as the 8086 |

Kinds 4 and 6 are often a program finding out which processor it is on
(Windows 3.0 does), and are no problem. No line is a good sign, not a proof:
the real card has the last word.
