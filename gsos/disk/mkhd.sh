#!/bin/sh
# 32 MB GS Transporter boot volume from the English System.Disk (System 6.0.x)
#   mkhd.sh test   -> /tmp/gs/hd.po   (with AEPCBIOS, test settings)
#   mkhd.sh share  -> /tmp/gs/GS.TRANSPORTER.32MB.po (no AE code: users add AEPCBIOS)
set -e
T=/home/claude/tools
SRC=/mnt/user-data/uploads/0840edf8-System.Disk.po
mkdir -p /tmp/gs
if [ "$1" = share ]; then OUT=/tmp/gs/GS.TRANSPORTER.32MB.po; else OUT=/tmp/gs/hd.po; fi
python3 $T/prodos_grow.py "$SRC" $OUT 65535 GS.TRANSPORTER >/dev/null
python3 $T/prodos_ren.py $OUT /SYSTEM/START FINDER >/dev/null
python3 $T/prodos_add.py $OUT /SYSTEM/START B3 0000 /home/claude/pctgs/src/GS.TRANSPORTER >/dev/null
if [ "$1" = share ]; then
  cp /home/claude/pctgs/share/GST.CONFIG /tmp/gs/cfg
  python3 $T/prodos_add.py $OUT /README.TXT 04 0000 /home/claude/pctgs/share/README.TXT >/dev/null
else
  python3 $T/prodos_mkdir.py $OUT /GST >/dev/null 2>&1 || true
  python3 $T/prodos_add.py $OUT /GST/AEPCBIOS 06 0000 "/tmp/aep/AEPCBIOS#6b0000" >/dev/null
  printf "${PCTCFG:-DISK /PRODOS32MB/MSDOSVOL\rETHER 4\r}" > /tmp/gs/cfg
fi
# the GST folder: the program, the Tools, the settings (and the user's AEPCBIOS);
# SYSTEM/START is a copy of the program, which finds them in */GST/
python3 $T/prodos_mkdir.py $OUT /GST >/dev/null 2>&1 || true
python3 $T/prodos_add.py $OUT /GST/GS.TRANSPORTER B3 0000 /home/claude/pctgs/src/GS.TRANSPORTER >/dev/null
python3 $T/prodos_add.py $OUT /GST/GST.CONFIG 04 0000 /tmp/gs/cfg >/dev/null
python3 $T/prodos_add.py $OUT /DOSTOOLS.720 06 0000 /home/claude/pctgs/share/DOSTOOLS.720 >/dev/null
if [ "$1" = share ]; then python3 $T/prodos_add.py $OUT /MSDOSVOL2 6F 0000 /home/claude/pctgs/share/MSDOSVOL2 >/dev/null; fi
if [ "$1" = share ]; then python3 $T/prodos_mkdir.py $OUT /SHARED >/dev/null; python3 $T/prodos_add.py $OUT /SHARED/README.TXT 04 0000 /home/claude/pctgs/share/SHARED_README.TXT >/dev/null; fi
# GS Transporter Tools (a desktop application with its resource fork) and
# the Finder's icons for GS Transporter, launchers (*.PC) and MSDOSVOL
python3 $T/prodos_addx.py $OUT /GST/GST.TOOLS B3 DB03 /home/claude/gst-tools/src/GST.TOOLS /home/claude/gst-tools/src/GST.TOOLS.r >/dev/null
python3 $T/prodos_add.py $OUT /ICONS/GST.ICONS CA 0000 /home/claude/gst-tools/src/GST.ICONS >/dev/null
echo "$OUT ok"
