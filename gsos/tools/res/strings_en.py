# GS Transporter Tools - English text. To translate: copy this file to
# strings_xx.py, translate the right-hand sides, build with LANG=xx.
# In menus a leading space and a trailing space frame the title.
# Alerts: "<size><icon><sep><text><sep><buttons>" (the third character
# separates; we use |) - size 0-9, icon 0 none,
# 2 stop, 3 note, 4 caution; ^ marks the default button; #0 is "OK".
S = {
 'version':     "0.1",
 'short':       "GS Transporter Tools",
 'long':        "GS Transporter Tools 0.1 (C) 2026 Michele Di Paola",
 'm_apple':     "@",
 'i_about':     "About GS Transporter Tools...",
 'm_file':      " File ",
 'i_newln':     "New Launcher...",
 'i_newdk':     "New Disk Image...",
 'i_close':     "Close",
 'i_quit':      "Quit",
 'm_edit':      " Edit ",
 'i_undo':      "Undo",
 'i_cut':       "Cut",
 'i_copy':      "Copy",
 'i_paste':     "Paste",
 'i_clear':     "Clear",
 'm_card':      " Card ",
 'i_diag':      "Diagnostics...",
 'i_ram':       "Test the Card's RAM...",
 'i_setup':     "Settings...",
 'a_about':     "93|GS Transporter Tools 0.1\r"
                "for the Applied Engineering PC Transporter on an Apple IIgs\r\r"
                "(C) 2026 Michele Di Paola - MIT License\r"
                "github.com/Micheledipaola/pct-tools|^#0",
 'a_notyet':    "73|This is not ready yet: it comes in a later version.|^#0",

 'i_enlarge':   "Enlarge Disk...",
 'p_new':       "Save the new PC hard disk as:",
 'p_old':       "The PC hard disk to enlarge:",
 'p_big':       "Save the bigger disk as:",
 'a_newsize':   "84|How big should the new PC hard disk be?\r\r"
                "More than 16 MB is two files: the name you give, and the same with .2 after it.|16 MB|^32 MB|Cancel",
 'a_ensize':    "94|*0 is *1 MB, with *2 MB in use. Make a bigger copy of it?\r\r"
                "The copy needs *2 MB free; the disk itself is only read. It can take a VERY LONG TIME (minutes on a real IIgs): do not turn off until the watch cursor goes away.|24 MB|^32 MB|Cancel",
 'a_full':      "72|There is not enough room there: the copy needs about *0 MB free. What was written has been removed.|^#0",
 'a_done':      "93|The new disk is ready:\r*0\r\r"
                "Use it as the MS-DOS C: volume at the next start of GS Transporter?|^Use as C:|Not now",
 'a_err':       "72|The disk could not be made: GS/OS error $*0.|^#0",
 'a_toolong':   "72|For a disk of more than 16 MB the name can have 13 characters at most (the second file adds .2).|^#0",
 'a_notpc':     "72|*0 is not a PC hard disk that this can enlarge: no partition with a FAT file system, or one already as big as this.|^#0",
 'a_small':     "72|The clusters of *0 are too small to grow it past 16 MB. Make a new disk and copy the files with DOS (XCOPY).|^#0",
 'a_cfgok':     "73|GST.CONFIG now says:\rDISK *0\r\rIt counts from the next start of GS Transporter.|^#0",
 'a_nocfg':     "72|GST.CONFIG was not found in the SYSTEM folder of the startup disk. Put this line in it:\rDISK *0|^#0",
 'a_noroom':    "72|There is not enough room there: the copy needs *0 MB free, and there are *1 MB. Nothing has been written.|^#0",
}
