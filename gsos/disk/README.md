**Ready to use:** [`GS.TRANSPORTER-0.7-32MB.zip`](GS.TRANSPORTER-0.7-32MB.zip) holds the 32 MB volume (GS Transporter 0.7, GS/OS 6.0.1) and its README.TXT. Drive C: is `MSDOSVOL`, with FreeDOS, OpenGEM and PC/GEOS ([`freedos/`](freedos/); PC/GEOS only with an accelerator: at 2.8 MHz it loads very slowly, on a black screen at first). Drive B: is `DOSTOOLS.720`, a floppy image with PRODRIVE, PCTEMS, PCTPKT and the tests (`COPY B:*.* C:\` in DOS). Drive D: is `MSDOSVOL2`, a formatted 8 MB disk with the DOS tools and mTCP; `SHARED` is a folder for PRODRIVE (`DISK2` in GST.CONFIG). Copy your own `AEPCBIOS` to `/GS.TRANSPORTER/GST/AEPCBIOS` before the first start.

# GS Transporter boot volume

`mkhd.sh` makes a 32 MB ProDOS volume, `GS Transporter`, that boots GS/OS straight
into GS Transporter:

    gsos/disk/mkhd.sh System.Disk.po GS.TRANSPORTER.32MB.po

- `System.Disk.po`: Apple's System Disk of System 6.0.1 (or later).
- GS Transporter is `SYSTEM/START`; the Finder stays as `SYSTEM/FINDER`.
- `GST.CONFIG` (settings) and `README.TXT` (first steps) come from this folder.
- `AEPCBIOS` is Applied Engineering's code and is not included: copy it from
  your own PC Transporter disk into `SYSTEM`, or give it as a third argument.

The tools in `tools/` (`prodos_grow.py`, `prodos_ren.py`, `prodos_add.py`,
`prodos_del.py`) work on ProDOS images: grow a volume (new size, new block
map, new name), rename, add and delete files.
