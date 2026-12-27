# GS Transporter Tools

A GS/OS desktop application for the PC Transporter: the things AE's own
disks did around AEPC.SYSTEM, with menus and windows. The functions come
one at a time. Its version is that of GS Transporter (0.8; it said 0.1 until
then).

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
| Exchange | Convert Files… (texts, tables and data bases between DOS or Windows and the IIgs) | done |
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
`res/gst.py`; the code is `src/settings.s`. `mkseticon.py` makes the icon at twice its size.

## Convert Files

*Exchange → Convert Files…* reads a file and writes it in another form, in a
new file: the original is only read. Texts:

| It is | Make |
|---|---|
| DOS text (code page 850 or 437), Windows text, GS/OS text or Teach, AppleWorks word processor, AppleWorks GS word processor, WordStar (3 or 4, 5 to 7), RTF, WordPerfect 5.x, WordPerfect 4.x or for the IIgs | Teach document, GS/OS text, AppleWorks word processor, AppleWorks GS word processor, WordPerfect for the IIgs, DOS text (850 or 437), Windows text, RTF, WordPerfect 4.2 for DOS |

- What the file is comes from its type (Teach, AppleWorks) or from its first
  8 KB: line ends, and which set makes letters or lines of the bytes over
  `$80`. WordStar 5 to 7 has a header; 3 and 4 have soft returns, or most
  words end with bit 7. The guess can be changed in the window. Code pages
  850 and 437 differ in few signs: 437 is chosen when there are corners of
  single and double lines, or mathematical signs, and a note says to try the
  other one if they come out wrong.
- WordPerfect 6 or later (or with a password), Word, Quattro Pro and ZIP files
  are told by how they start and refused by name; other files with zero bytes
  are refused too.
- Styles (`src/styles.s`): bold, italics, underline, superscript and
  subscript go from and to AppleWorks GS, RTF and WordPerfect. Teach has no
  superscript and subscript, AppleWorks and WordPerfect for the IIgs no
  italics. WordStar and
  AppleWorks files give theirs too. Fonts, sizes, colours, centred or
  justified lines, notes, headers, footers and pictures are left out.
- WordPerfect for the IIgs and 4.x for DOS are of one family, 5.x is another:
  that is why they are two entries.
- An AppleWorks GS document made here holds 5400 paragraphs at most.
- WordStar: the lines that the word wrap made are joined, also at a soft
  hyphen; soft spaces that justify are left out, those that were a tab become
  one; `.PA` is a new page. Other dot commands and notes are left
  out. Written from WordStar International's description of release 7, and tried only on
  files made after it, not on ones that WordStar saved.
- Characters go through the IIgs's own set. Those without an equivalent
  become the nearest (box lines `+ - |`), or `?`, and the last message
  counts these. AppleWorks has plain ASCII: *città* becomes *citta'*.
- *Join the lines of each paragraph* makes one line of lines of 50
  characters or more, up to an empty line, an indented one or a list.
- Teach documents get Courier 10, so that tables stay straight, or Geneva 12
  when the text is in paragraphs (joined lines, RTF, WordPerfect): Shaston 8
  does not show the underline. AppleWorks files get side margins of 0 (the usual ones
  with joined lines). They have no feature of AppleWorks 3.0.
- DOS texts, RTF and WordPerfect for DOS are written as type BIN: PRODRIVE gives a BIN file to DOS byte
  for byte, but changes the line ends of a TXT one.

Tables (`src/tables.s`):

| It is | Make |
|---|---|
| CSV, dBASE or FoxPro (DBF), Lotus 1-2-3 (WKS, WK1), AppleWorks data base, AppleWorks spreadsheet | AppleWorks spreadsheet, AppleWorks data base, CSV with commas, CSV with semicolons (and decimal commas) |

- CSV is told by its first lines, or by its name: `;`, tab or comma, and
  whether numbers have decimal commas. `1.234,50` becomes a number; `00123`,
  a telephone number or more than 15 digits stay text.
- Lotus's formulas become AppleWorks's when it has the same functions (sum,
  average, count, minimum, maximum, if, and, or, round, absolute value,
  integer, square root); the others become their last value. Parentheses are
  added where the order could be read in two ways. Dates become text in a
  spreadsheet (`2026-12-24`) and dates in a data base. AppleWorks's own
  formulas go to CSV as values.
- dBASE: deleted records are left out; so are memos and binary fields.
- AppleWorks holds 999 rows, 127 columns and 70 characters in a cell (as
  written here), 30 fields and 76 characters in a data base. What does not
  fit is left out, and the last message counts it, as well as the formulas
  that became values.
- The cells are kept in the IIgs's free memory, up to 16382 rows.

The numbers are converted by SANE. A spreadsheet's header is as AppleWorks
3.0 writes it: the columns in it count from 1, which the File Type Note does
not say, and 3.0 hangs if they do not.

A text passes through a buffer, so it can be of any length. The code is
`src/convert.s`; `mkcvt.py` makes its tables, and the resource fork of a
Teach document, in `src/cvtabs.s`. Tested in EmuBuddy: the results compared
with a separate model, then opened in Teach, AppleWorks GS and AppleWorks 3.0, where the formulas
also recalculate; RTF was opened in LibreOffice, WordPerfect 4.2 read by
libwpd. The test files were made for this (some RTF by LibreOffice), not by
the DOS programs themselves. WordPerfect 2.1 for the IIgs opens the files
made for it, and eight documents of its own disk were converted.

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

All the text is in the resource fork, built from `res/strings_en.py`:
menus, alerts, windows, and also what the program puts together or writes in
files (units, the names proposed when saving, the message on a new PC hard
disk, the names of unnamed fields). To translate: copy it to
`res/strings_xx.py`, translate the right-hand sides, and build with
`./build.sh xx`. Italian is there (`./build.sh it`). The program itself
does not change. `src/common.s` reads a text by its ID (`loadstr`, `getstr`).

`res/check.py` stops the build and says what is wrong: a string that is
missing, a list with a line too few, an alert without its `*0` or a button,
a proposed name that is not a ProDOS name or is too long, accents where the
PC or AppleWorks would show another sign. It does not measure the windows:
their places are fixed, so look at each of them, and keep labels about as
long as the English ones. The characters are the Mac's Roman set (western
European languages).

Left in the code, as they are the same in every language: names of products
(PC Transporter, CoGS, Uthernet II, GS/OS), the words of `GST.CONFIG`, the
endings of converted files (`.TXT`, `.TEACH`) and the commands of RTF.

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

`./build.sh` needs Merlin32 and Python 3, nothing else.

`gsres.py` makes the resource fork from `res/gst.py`: menus, windows and
their controls, alerts and texts, one line of Python for each. The IDs that
the program does not use are chosen by it. It knows only the dozen types that
the Tools have, and is free for other IIgs programs too (MIT):

    python3 gsres.py DESCRIPTION.py OUT [ARGUMENT...]

`../../tools/prodos_addx.py` puts the two forks on a ProDOS volume as one
extended file.
