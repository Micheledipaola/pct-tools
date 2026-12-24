#!/bin/sh
# mkfreedos.sh OUT : a 16 MB hard disk for the PC (MSDOSVOL) that starts
# FreeDOS: kernel 2044 (8086, FAT16) and FreeCOM 0.86 (kswap, for the 8086).
# FREEDOS = a folder with ke2044_86f16.zip, ke2044s.zip (kernel) and
# English.zip (FreeCOM) from ibiblio.org/pub/micro/pc-stuff/freedos/files/dos
# and opengem.zip (the desktop: OpenGEM 7, repositories/1.4/gui)
# (downloaded there if missing). Needs nasm, mtools, unzip, curl, Python 3.
set -e
OUT=$1; D=$(cd "$(dirname "$0")" && pwd); T=${T:-$D/../../../tools}
F=${FREEDOS:-/tmp/freedos}; mkdir -p "$F"; W=$(mktemp -d)
B=https://www.ibiblio.org/pub/micro/pc-stuff/freedos/files/dos
[ -f "$F/ke2044_86f16.zip" ] || curl -sfL $B/kernel/2044/ke2044_86f16.zip -o "$F/ke2044_86f16.zip"
[ -f "$F/ke2044s.zip" ] || curl -sfL $B/kernel/2044/ke2044s.zip -o "$F/ke2044s.zip"
[ -f "$F/English.zip" ] || curl -sfL $B/command/0.86/English.zip -o "$F/English.zip"
[ -f "$F/opengem.zip" ] || curl -sfL $B/../repositories/1.4/gui/opengem.zip -o "$F/opengem.zip"
unzip -q "$F/ke2044_86f16.zip" -d $W/k; unzip -q "$F/ke2044s.zip" -d $W/s; unzip -q "$F/English.zip" -d $W/c
nasm -f bin -o $W/mbr.bin "$D/mbr.asm"
python3 "$T/pcdisk.py" new "$OUT" 470 >/dev/null
FAT=$(dd if="$OUT" bs=1 skip=8758 count=5 2>/dev/null)     # FAT12 or FAT16
BOOT=$(find $W/s -path '*ke2044/boot/boot.asm' | head -1)
(cd "$(dirname "$BOOT")" && nasm -dIS$FAT -o $W/boot.bin boot.asm)
python3 - "$OUT" $W/mbr.bin $W/boot.bin <<'PY'
import sys
out, mbr, bs = sys.argv[1], open(sys.argv[2],'rb').read(), bytearray(open(sys.argv[3],'rb').read())
d = bytearray(open(out,'rb').read()); p = 17*512
assert len(bs) == 512 and bs[510:] == b'\x55\xaa' and bs[54:59] == d[p+54:p+59]
d[0:len(mbr)] = mbr
bs[11:62] = d[p+11:p+62]                 # the BPB stays the disk's
d[p:p+512] = bs
open(out,'wb').write(d)
PY
export MTOOLS_SKIP_CHECK=1; I="$OUT@@8704"
mcopy -i "$I" $W/k/bin/kernel.sys ::/KERNEL.SYS
mcopy -i "$I" $W/c/kswap/command.com ::/COMMAND.COM
mmd -i "$I" ::/FREEDOS
mcopy -i "$I" $W/k/bin/sys.com $W/c/kswap/kssf.com $W/k/bin/country.sys "$D/../../../mouse/PCTMOUSE.COM" "$D"/../../../dos/*.COM ::/FREEDOS/
# OpenGEM with the CGA driver and fonts only (no setup, printers, sources)
unzip -q "$F/opengem.zip" 'GUI/OPENGEM/*' -d $W/g; G=$W/g/GUI/OPENGEM/GEMAPPS; Y=$G/GEMSYS
mkdir -p $W/o/GEMSYS $W/o/FONTS $W/o/HELPZONE
for f in GEMVDI.EXE GEM.EXE GEM.RSC GEM.CFG DESKTOP.APP DESKTOP.RSC DESKTOP.DFN DESKTOP.FMT \
  DESKHI.ICN DESKLO.ICN SETTINGS.APP GEMSET.RSC CALCLOCK.ACC SHUTDOWN.COM LICENSE.TXT; do cp $Y/$f $W/o/GEMSYS/; done
cp $Y/SETUP/VIDEO/SDCGA8.CGA $W/o/GEMSYS/; cp $G/FONTS/*.CGA $W/o/FONTS/
cp $G/HELPZONE/*.TXT $W/o/HELPZONE/; cp $G/2048.* $W/o/
# (a window with C: placed for 200 lines, not for a VGA)
sed 's#^\#W00000214420809 .*@#\#W00000202400F09 C:\\*.*@#' $Y/DESKTOP.INF > $W/o/GEMSYS/DESKTOP.INF
mcopy -s -i "$I" $W/o ::/GEMAPPS
# PC/GEOS, when its package is there (PCGEOS=pcgeos-ensemble_nc.zip)
G=${PCGEOS:-$F/pcgeos-ensemble_nc.zip}
if [ -f "$G" ]; then python3 "$D/mkgeos.py" "$G" $W/geos; mcopy -s -i "$I" $W/geos ::/GEOS; fi
mcopy -i "$I" "$D/COPYING" ::/FREEDOS/COPYING
for f in FDCONFIG.SYS AUTOEXEC.BAT GEM.BAT GEOS.BAT README.TXT; do sed 's/$/\r/' "$D/$f" > $W/$f; mcopy -i "$I" $W/$f ::/$f; done
rm -r $W
