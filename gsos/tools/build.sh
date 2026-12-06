#!/bin/sh
# build.sh [en|it] : GS Transporter Tools
#   src/GST.TOOLS    the program (data fork; ProDOS type $B3, aux $DB03)
#   src/GST.TOOLS.r  its resource fork (menus, alerts, all the text)
#   src/GST.ICONS    the Finder's icons (type $CA, for the ICONS folder)
# Needs Merlin32 (MERLIN=...) and prez by Kelvin Sherlock
# (github.com/ksherlock/prez; PREZ=.../prez.py; on Python 3.13 also
# pip install audioop-lts). The two forks go on a ProDOS volume with
# ../../tools/prodos_addx.py.
set -e
cd "$(dirname "$0")"
L=${1:-en}
M=${MERLIN:-merlin32}
P=${PREZ:-prez.py}
( cd src && $M . gst_link.s > l.log 2>&1; ! grep -q Error l.log || { grep Error l.log; exit 1; } )
GST_RES=$PWD/res GST_LANG=$L python3 $P --data-fork -o src/GST.TOOLS.r res/gst.prez
python3 sortidx.py src/GST.TOOLS.r      # the Resource Manager needs it sorted
python3 mkicons.py src/GST.ICONS
ls -l src/GST.TOOLS src/GST.TOOLS.r src/GST.ICONS
