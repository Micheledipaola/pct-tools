# GS Transporter Tools

A GS/OS desktop application for the PC Transporter: the things AE's own
disks did around AEPC.SYSTEM, with menus and windows. The functions come
one at a time.

| Menu | Item | State |
|---|---|---|
| Apple | About GS Transporter Tools | done |
| File | New Launcher… (a Finder document that starts a DOS program) | next |
| File | New Disk Image… (an empty PC hard disk, 16 or 32 MB, FAT16) | done |
| File | Enlarge Disk… (a bigger copy of a PC hard disk, 24 or 32 MB; checks the room first) | done |
| File | Close, Quit | done |
| Edit | Undo, Cut, Copy, Paste, Clear (for desk accessories) | done |
| Card | Card Info… (the card, the network card, AEPCBIOS, the disks, the IIgs, the slots) | done |
| Card | Test the Card's RAM… (a super hi-res picture of the card, its 24 chips coloured as they are tested) | done |
| Card | Settings… (GST.CONFIG in a window like a Control Panel) | done |
| Exchange | Shared Folder… (a GS/OS folder as a DOS drive) | done |
| Exchange | 1.2 and 1.44 MB Images… (high-density floppy images in A: and B:) | done |

## PC hard disks

More than 16 MB is two ProDOS files, `NAME` and `NAME.2` (GS Transporter:
`DISK path + path.2`), up to 32 MB. The files are made sparse (their
length is set first, then only what has data is written). *Enlarge Disk*
keeps the old disk's cluster size, so every cluster keeps its number: the
FAT is made longer (FAT12 → FAT16 when there are 4085 clusters or more),
then the root directory and every cluster in use are copied. Disks whose
clusters are a single sector cannot pass 16 MB this way (their FAT would
pass 64 KB): make a new disk and copy the files with DOS. Both end with
*Use it as C:*, which writes `DISK …` in `*/GST/GST.CONFIG` (or, on an
older volume, `*/SYSTEM/GST.CONFIG`). Before anything is written,
*Enlarge Disk* checks the free space of the chosen volume (GetDevNumber,
DInfo, Volume) against what the copy writes; if a copy still fails, the
half-made files are removed.
`disk.s` follows `../../tools/pcdisk.py` step by step.

## Settings

*Card → Settings…* opens a window in the style of the GS/OS Control
Panels: the GS Transporter icon on the left, on the right the hard disks
C: and D:, the floppies A: and B: (each with a … button that opens
Standard File), EMS memory and the network card (pop-ups), the PC
speaker, the AdLib card, CGA composite colours, the printer (off, printer port or a file)
and COM1. It reads the first `GST.CONFIG` there is: in the program's own
folder (as GS Transporter looks), then `*/GST`, then `*/SYSTEM`; with
none, *Save* makes one beside the program. *Save* rewrites only the
settings that were changed: every other line, comments included, stays
as it was; a setting with no line takes the place of its `#KEYWORD`
comment, or goes at the end. The window is `rWindParam1 1` in
`res/gst.prez` (edit lines, pop-ups and radio buttons are written out
field by field there, as prez has no templates for them); the code is
`src/settings.s`. `mkseticon.py` makes the icon at twice its size.

## Shared Folder

*Exchange → Shared Folder…* chooses the GS/OS folder that DOS gets as a
drive, with its letter (E: to J:), and turns it on or off: the `SHARE` line
of `GST.CONFIG`. The … button opens the "save" dialog of Standard File: open
the folder, then Save (the file name does not matter, nothing is written).
In DOS `PRODRIVE /S` asks GS Transporter for it. The code is Settings' own
(`src/settings.s`), with the window `rWindParam1 3`.

## 1.2 and 1.44 MB Images

*Exchange → 1.2 and 1.44 MB Images…* puts image files of these sizes in A:
and B: (the `FLOPPYA` and `FLOPPYB` lines of `GST.CONFIG`), and says that
they work only as images: the card's own drives are double density. *Save*
refuses a file that is not there or is not 1,228,800 or 1,474,560 bytes
long; a drive that was not changed keeps its image, of any size. The code
is Settings' own (`src/settings.s`, `hdcheck`), with `rWindParam1 4`.

## Card Info

*Card → Card Info…* shows, in the same frame as Settings, what GS
Transporter will find: the PC Transporter's slot (found the way GS
Transporter finds it, without writing to the card's RAM), the network
card of `ETHER` (told apart as PCTPKT does: CoGS answers `A2` at its ID
register, a W5100 reads its address registers back), whether `AEPCBIOS`
is where GS Transporter looks (`1:` then `*/GST`), the size of each disk
in `GST.CONFIG` (two-part disks: both parts) or that it is not there,
the IIgs memory (total and free), the GS/OS version (System 6.0.1 is
GS/OS 4.0.2), and for each slot the built-in port or the card the
Control Panel has chosen. The code is `src/diag.s`.

## RAM test

*Card → Test the Card's RAM…* writes all 768 KB of the card and reads
them back through its pointer and data registers (`$CF00`-`$CF03`), with
the V30 halted and the DRAM refresh on, pass after pass until Esc: first
a pattern that differs at every address (it finds address faults and
missing memory), then `$00`, `$FF`, `$55`, `$AA`. The screen switches to
super hi-res 320 mode with a drawing of the card (`mkcard.py` makes it:
`art/card.png` is a preview, `src/card.s` the palette, the packed
picture and the chips' rectangles); its 24 RAM chips turn yellow while
tested, green when good, red when a bit came back wrong. The chips are
4464s (64K × 4): card RAM 64K × r is row r of the two left columns, the
low nibble in the left chip, and from 384 KB on the same in the two right
columns, as AE's PCTRAM marks them. Esc stops; a key brings the desktop
back. (In EmuBuddy the last 64 KB, `$B0000`-`$BFFFF`, is the 16 KB CGA
memory repeated, so there two chips come out red; a real card is plain
RAM there.)

## Translations

All the text — menus, alerts, window titles — is in the resource fork,
built from `res/strings_en.py`. To translate: copy it to
`res/strings_xx.py`, translate the right-hand sides, and build with
`./build.sh xx`. Italian is there (`./build.sh it`). The program itself
does not change.

## Icons

`mkicons.py` writes `GST.ICONS`, a Finder icon file for the `ICONS`
folder of the boot volume, with original icons in the IIgs Finder's
640-mode colours:

- **GS.TRANSPORTER**: a PC monitor (white `C>` prompt on a blue screen) on an Apple II card;
- **GST.TOOLS**: the same monitor with a wrench;
- **launchers** (`*.PC` text files): a page with the monitor;
- **PC hard disks** (ProDOS type `$6F`, AE's MSDOSVOL): a drive labelled `C:`;
- **floppy images** (type `$06` or `$00`): `*.720` a 3.5" disk labelled
  `B:`, `*.360` a 5.25" disk labelled `A:`.

The Finder takes the first record that matches, so a launcher's own icon
(a record with its exact name) will go before the `*.PC` one.

The icons are drawn as shapes in `icons.py`; `preview.py` shows them
enlarged as the Finder draws them (an icon pixel is two 640-mode dots:
the first black, red, green or white, the second black, blue, yellow or
white).

## Building

`./build.sh` needs Merlin32 and [prez](https://github.com/ksherlock/prez)
by Kelvin Sherlock (a resource compiler in Python; not included here).
`sortidx.py` sorts the resource index afterwards: the Resource Manager
does not find resources in an unsorted index. `../../tools/prodos_addx.py`
puts the two forks on a ProDOS volume as one extended file.
