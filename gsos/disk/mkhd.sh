#!/bin/sh
# mkhd.sh System.Disk.po OUT.po [AEPCBIOS] : the 32 MB GS Transporter volume,
# from Apple's System Disk of System 6.0.1 (or later). Needs Python 3, unzip.
# AEPCBIOS (Applied Engineering's, not included) goes in /GST when given;
# otherwise it is to be copied there before the first start.
#   MSDOSVOL=file   the PC's C: (for example made by freedos/mkfreedos.sh)
#   MSDOSVOL2=file  the PC's D:
#   CONFIG=file     the settings (GST.CONFIG here)
# Without them C: and D: are those of the release, GS.TRANSPORTER-*-32MB.zip.
set -e
[ $# -ge 2 ] || { sed -n '2,9s/^# \{0,1\}//p' "$0"; exit 2; }
SYS=$1; OUT=$2; BIOS=$3
D=$(cd "$(dirname "$0")" && pwd); R=$(cd "$D/../.." && pwd); T=$R/tools
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
add() { python3 "$T/prodos_add.py" "$OUT" "$@" >/dev/null; }
mkdir_() { python3 "$T/prodos_mkdir.py" "$OUT" "$1" >/dev/null; }
if [ -z "$MSDOSVOL" ] || [ -z "$MSDOSVOL2" ]; then
  Z=$(ls "$D"/GS.TRANSPORTER-*-32MB.zip | sort | tail -1)
  unzip -q "$Z" GS.TRANSPORTER.32MB.po -d "$W"
  for f in MSDOSVOL MSDOSVOL2; do
    python3 "$T/prodos_cat.py" "$W/GS.TRANSPORTER.32MB.po" /$f "$W/$f" >/dev/null
  done
  rm "$W/GS.TRANSPORTER.32MB.po"
fi
python3 "$T/prodos_grow.py" "$SYS" "$OUT" 65535 GS.TRANSPORTER >/dev/null
# GS Transporter starts by itself (SYSTEM/START); the Finder is SYSTEM/FINDER
python3 "$T/prodos_ren.py" "$OUT" /SYSTEM/START FINDER >/dev/null
add /SYSTEM/START B3 0000 "$R/gsos/GS.TRANSPORTER"
add /README.TXT 04 0000 "$D/README.TXT"
# the GST folder: the program, the Tools, the settings and your AEPCBIOS
mkdir_ /GST
add /GST/GS.TRANSPORTER B3 0000 "$R/gsos/GS.TRANSPORTER"
add /GST/GST.CONFIG 04 0000 "${CONFIG:-$D/GST.CONFIG}"
# the PC's disks: floppy B:, hard disks C: and D:
add /DOSTOOLS.720 06 0000 "$D/DOSTOOLS.720"
add /MSDOSVOL 6F 0000 "${MSDOSVOL:-$W/MSDOSVOL}"
add /MSDOSVOL2 6F 0000 "${MSDOSVOL2:-$W/MSDOSVOL2}"
# a folder for PRODRIVE
mkdir_ /SHARED
add /SHARED/README.TXT 04 0000 "$D/SHARED_README.TXT"
# GS Transporter Tools (with its resource fork) and the Finder's icons
S=$R/gsos/tools/src
python3 "$T/prodos_addx.py" "$OUT" /GST/GST.TOOLS B3 DB03 "$S/GST.TOOLS" "$S/GST.TOOLS.r" >/dev/null
add /ICONS/GST.ICONS CA 0000 "$S/GST.ICONS"
# /BUILD: date and time, this repository's commit, + when it has changes
C=$(git -C "$R" rev-parse --short=7 HEAD 2>/dev/null || echo nogit)
[ -z "$(git -C "$R" status --porcelain 2>/dev/null)" ] || C=$C+
printf 'GS Transporter volume, build %s-%s\r' "$(date +%Y%m%d-%H%M)" "$C" > "$W/BUILD"
add /BUILD 04 0000 "$W/BUILD"
if [ -n "$BIOS" ]; then add /GST/AEPCBIOS 06 0000 "$BIOS"; fi
echo "$OUT ok"
