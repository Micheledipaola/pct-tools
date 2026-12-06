# GS Transporter Tools

A GS/OS desktop application for the PC Transporter: the things AE's own
disks did around AEPC.SYSTEM, with menus and windows. Version 0.1 is the
skeleton; the functions come one at a time.

| Menu | Item | State |
|---|---|---|
| Apple | About GS Transporter Tools | done |
| File | New Launcher… (a Finder document that starts a DOS program) | next |
| File | New Disk Image… (an empty MSDOSVOL of a chosen size) | planned |
| File | Close, Quit | done |
| Edit | Undo, Cut, Copy, Paste, Clear (for desk accessories) | done |
| Card | Diagnostics… (finds the card, its slot, the IIgs) | planned |
| Card | Test the Card's RAM… (like AE's PCTRAM) | planned |
| Card | Settings… (GST.CONFIG in a dialog) | planned |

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
