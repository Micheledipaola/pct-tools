**Ready to use:** [`GS.TRANSPORTER-0.8-32MB.zip`](GS.TRANSPORTER-0.8-32MB.zip) holds the 32 MB volume (GS Transporter 0.8, GS/OS 6.0.1) and its README.TXT. Drive C: is `MSDOSVOL`, with FreeDOS, OpenGEM and PC/GEOS ([`freedos/`](freedos/); PC/GEOS only with an accelerator: at 2.8 MHz it loads very slowly, on a black screen at first). Drive B: is `DOSTOOLS.720`, a floppy image with PRODRIVE, PCTEMS, PCTPKT and the tests (`COPY B:*.* C:\` in DOS). Drive D: is `MSDOSVOL2`, a formatted 8 MB disk with the DOS tools and mTCP; `SHARED` is a folder for PRODRIVE (`DISK2` in GST.CONFIG). Copy your own `AEPCBIOS` to `/GS.TRANSPORTER/GST/AEPCBIOS` before the first start. 0.8's new functions were tried in EmuBuddy only; [`GS.TRANSPORTER-0.7-32MB.zip`](GS.TRANSPORTER-0.7-32MB.zip) is the last version tried on a real card.

# GS Transporter boot volume

`mkhd.sh` makes the 32 MB ProDOS volume, `GS.TRANSPORTER`, that boots GS/OS
straight into GS Transporter. It needs Python 3 and `unzip`:

    gsos/disk/mkhd.sh System.Disk.po GS.TRANSPORTER.32MB.po [AEPCBIOS]

- `System.Disk.po`: Apple's System Disk of System 6.0.1 (or later).
- `AEPCBIOS` is Applied Engineering's code and is not included: give your
  own as the third argument, or copy it to `/GS.TRANSPORTER/GST/` later.
- GS Transporter is `SYSTEM/START`; the Finder stays as `SYSTEM/FINDER`.
- `GST.CONFIG`, `README.TXT` and `DOSTOOLS.720` come from this folder
  (`CONFIG=file` for other settings).
- The PC's disks C: and D: are taken from the newest
  `GS.TRANSPORTER-*-32MB.zip` here. For others set `MSDOSVOL=file` (for
  example the one [`freedos/mkfreedos.sh`](freedos/) makes) and
  `MSDOSVOL2=file`.
- `/BUILD` on the volume has the date and this repository's commit.

The result has the same files as the release, but for `/BUILD`.

The tools in `tools/` (`prodos_grow.py`, `prodos_ren.py`, `prodos_add.py`,
`prodos_cat.py`, `prodos_del.py`) work on ProDOS images: grow a volume (new
size, new block map, new name), rename, add, read and delete files.
