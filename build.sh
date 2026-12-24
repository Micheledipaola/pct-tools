#!/bin/sh
# Build every tool. Needs nasm and Python 3 with py65.
set -e
cd "$(dirname "$0")"
nasm -f bin -o prodrive/PRODRIVE.COM prodrive/PRODRIVE.ASM
nasm -f bin -o mouse/PCTMOUSE.COM mouse/PCTMOUSE.ASM
nasm -f bin -o gsos/test/ADLTEST.COM gsos/test/ADLTEST.ASM
for f in PCTQUIT APLCLOCK PCTANSI TEXT80; do nasm -f bin -o dos/$f.COM dos/$f.ASM; done
nasm -f bin -o net/PCTPKT.COM net/PCTPKT.ASM
nasm -f bin -o net/NETTEST.COM net/NETTEST.ASM
python3 net/asm6502.py net/ETHER.S net/ETHER
if command -v merlin32 >/dev/null 2>&1; then
    (cd gsos && merlin32 . pctgs_link.s >/dev/null && echo "built: gsos/GS.TRANSPORTER")
else
    echo "merlin32 not found: gsos/GS.TRANSPORTER not rebuilt"
fi
echo "built: prodrive/PRODRIVE.COM net/PCTPKT.COM net/NETTEST.COM net/ETHER"
