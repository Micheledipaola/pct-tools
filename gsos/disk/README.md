**Ready to use:** [`PCT.GS-0.5-32MB.zip`](PCT.GS-0.5-32MB.zip) holds the 32 MB volume (PCT.GS 0.5, GS/OS 6.0.1) and its README.TXT. Drive B: is `DOSTOOLS.720`, a floppy image with PRODRIVE, PCTEMS, PCTPKT and the tests (`COPY B:*.* C:\` in DOS). Drive D: is `MSDOSVOL2`, a formatted 16 MB disk with the DOS tools and mTCP; `SHARED` is a folder for PRODRIVE (`DISK2` in PCT.CONFIG). Copy your own `AEPCBIOS` to `/PCT.GS/SYSTEM/AEPCBIOS` before the first start.

# PCT.GS boot volume

`mkhd.sh` makes a 32 MB ProDOS volume, `PCT.GS`, that boots GS/OS straight
into PCT.GS:

    gsos/disk/mkhd.sh System.Disk.po PCT.GS.32MB.po

- `System.Disk.po`: Apple's System Disk of System 6.0.1 (or later).
- PCT.GS is `SYSTEM/START`; the Finder stays as `SYSTEM/FINDER`.
- `PCT.CONFIG` (settings) and `README.TXT` (first steps) come from this folder.
- `AEPCBIOS` is Applied Engineering's code and is not included: copy it from
  your own PC Transporter disk into `SYSTEM`, or give it as a third argument.

The tools in `tools/` (`prodos_grow.py`, `prodos_ren.py`, `prodos_add.py`,
`prodos_del.py`) work on ProDOS images: grow a volume (new size, new block
map, new name), rename, add and delete files.
