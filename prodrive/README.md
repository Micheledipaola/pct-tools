# PRODRIVE: a ProDOS directory as an MS-DOS drive

`PRODRIVE.COM` is a small TSR for MS-DOS 4 or later running on the
Applied Engineering PC Transporter. It maps a drive letter to a ProDOS
directory:

    PRODRIVE /VOLUME/DIR [X:] [/Q]
    PRODRIVE /S

`/S` (version 1.2, under GS Transporter) connects the folder of the `SHARE`
line of `GST.CONFIG`, for `AUTOEXEC.BAT`: GS Transporter Tools sets it
(Exchange menu, *Shared Folder...*). Without a folder there it does nothing.

DOS must allow the drive letter: put `LASTDRIVE=Z` in `CONFIG.SYS`
(without it DOS stops at the last real drive, and PRODRIVE cannot take
E: or later).

`PRODRIVE` alone shows what it is and how to use it, `PRODRIVE /?` the
help with the limits listed below. The limits are also shown when it
installs, unless `/Q` is given.

It uses no EmuBuddy-specific hardware. It talks to the card's own 6502
driver (AEPC.SYSTEM) through the same command mailbox as AE's
TRANSFER.EXE and PCTQUIT.COM. The commands are ProDOS MLI calls:
CREATE, DESTROY, GET_FILE_INFO, OPEN, READ, WRITE and CLOSE. It should
therefore work on a real card as well; so far it has been tested only in
EmuBuddy.

What works: `DIR`, `CD`, `TYPE`, `COPY` in both directions, `DEL` (with
wildcards), `RD`, and opening, reading and writing files from programs.

Since version 1.2 it also writes from FreeDOS, whose `COPY` asks for the
file's size before writing (before, it said "disc full").

**Under GS Transporter** (the GS/OS host in `gsos/`) PRODRIVE finds four more
commands when it starts (it asks with `$A0`; AEPC answers "unknown") and
then also does:

- `REN` (one file or directory at a time, no wildcards) and `MD`;
- writing anywhere in a file, going back in it and cutting it short
  (a 0-byte write), through SET_MARK and SET_EOF — for binary files;
  TXT files are still converted, so they are read and written in order.

Since version 1.3 deleting, renaming or making files while a search is under
way there (`DEL *.TXT`, `REN *.TXT *.BAK`) no longer makes the search jump
over files: GS Transporter's folders have no empty places, so the entries
after a deleted one move up.

`RANDTEST.ASM` is the test for this: it writes, seeks back, overwrites,
reads back and cuts a file on the drive.

Limits under AEPC, which come from its driver's command set:

- It keeps one ProDOS file open at a time and has no SET_MARK. Files are
  read in order; a backwards seek reopens the file and skips forward.
- A file can be written only at its end. Creating a new file or
  replacing one works; changing bytes in the middle does not.
- `REN` and `MD` are refused ("Access denied").
- ProDOS names longer than 8.3 are shown shortened
  (`APPLEWORKS.SYSTEM` appears as `APPLEWOR.SYS`).

Text files: a ProDOS text file (type TXT) is read as DOS text, with each
CR becoming CR LF. Writing to a TXT file does the reverse: CR LF becomes
CR, and a lone LF becomes CR. New files named `.TXT` or `.BAT` are created
as TXT; everything else is created as BIN and copied byte for byte.
`DIR` shows the ProDOS size of a text file, but a program that opens the
file sees the size with the LFs added.

Build: `nasm -f bin -o PRODRIVE.COM PRODRIVE.ASM` (or `./build.sh` at the top). MIT License.
