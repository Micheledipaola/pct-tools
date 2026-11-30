#!/bin/sh
# Build every tool. Needs nasm and Python 3 with py65.
set -e
cd "$(dirname "$0")"
nasm -f bin -o prodrive/PRODRIVE.COM prodrive/PRODRIVE.ASM
nasm -f bin -o net/PCTPKT.COM net/PCTPKT.ASM
nasm -f bin -o net/NETTEST.COM net/NETTEST.ASM
python3 net/asm6502.py net/SLOTIO.S net/SLOTIO
echo "built: prodrive/PRODRIVE.COM net/PCTPKT.COM net/NETTEST.COM net/SLOTIO"
