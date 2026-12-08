#!/bin/sh
# build.sh [en|it] : GST.TOOLS (data fork) and GST.TOOLS.r (resource fork)
# Needs Merlin32 and prez (github.com/ksherlock/prez, with audioop-lts).
set -e
cd "$(dirname "$0")"
LANG_=${1:-en}
M=${MERLIN:-/tmp/merlin32/Source/merlin32}
P=${PREZ:-/home/claude/ext/prez/prez.py}
python3 mkseticon.py src/setico.s
python3 mkcard.py art src/card.s
( cd src && $M . gst_link.s > l.log 2>&1; ! grep -q Error l.log || { grep Error l.log; exit 1; } )
GST_RES=$PWD/res GST_LANG=$LANG_ python3 $P --data-fork -o src/GST.TOOLS.r res/gst.prez
python3 sortidx.py src/GST.TOOLS.r
python3 mkicons.py src/GST.ICONS
ls -l src/GST.TOOLS src/GST.TOOLS.r src/GST.ICONS
