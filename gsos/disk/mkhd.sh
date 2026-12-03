#!/bin/sh
# Build a 32 MB PCT.GS boot volume from an Apple System Disk (System 6.0.x):
#   gsos/disk/mkhd.sh System.Disk.po PCT.GS.32MB.po [AEPCBIOS]
# The volume is called PCT.GS. PCT.GS becomes SYSTEM/START (the Finder is
# kept as SYSTEM/FINDER). AEPCBIOS (Applied Engineering's code) is added only
# if you give your own copy.
set -e
D=$(cd "$(dirname "$0")" && pwd); T=$D/../../tools
python3 $T/prodos_grow.py "$1" "$2" 65535 PCT.GS
python3 $T/prodos_ren.py "$2" /SYSTEM/START FINDER
python3 $T/prodos_add.py "$2" /SYSTEM/START B3 0000 $D/../PCT.GS
python3 $T/prodos_add.py "$2" /SYSTEM/PCT.CONFIG 04 0000 $D/PCT.CONFIG
python3 $T/prodos_add.py "$2" /README.TXT 04 0000 $D/README.TXT
[ -n "$3" ] && python3 $T/prodos_add.py "$2" /SYSTEM/AEPCBIOS 06 0000 "$3"
echo "$2 ready"
