This hard disk (C:, the file MSDOSVOL) starts FreeDOS, a free DOS, and the
OpenGEM desktop. Leave it with File, Quit: then type GEOS (PC/GEOS) or GEM
for a desktop, PCTQUIT to go back to the IIgs. AUTOEXEC.BAT says which
desktop starts by itself.

PC/GEOS: USE IT ONLY WITH AN ACCELERATOR ON. At 2.8 MHz it takes very long to
load, the first 30 seconds or more on a black screen: wait. OpenGEM is the
desktop for a IIgs at its own speed.

- FreeDOS: kernel 2044, FreeCOM 0.86 (www.freedos.org), GNU GPL 2 or later:
  C:\FREEDOS\COPYING. Source: ibiblio.org/pub/micro/pc-stuff/freedos/files/dos
  (kernel/2044, command/0.86).
- OpenGEM 7 (C:\GEMAPPS), GNU GPL 2 or later. Source, with the program:
  ibiblio.org/pub/micro/pc-stuff/freedos/files/repositories/1.4/gui
- PC/GEOS (C:\GEOS), by blueway.Softworks, a small part of build 1744:
  Apache License 2.0, C:\GEOS\LICENSE.TXT. github.com/bluewaysw/pcgeos
  Its kernel is changed here: the 386 instructions of the thread switch are
  16-bit ones, for the card's V30 (mkgeos.py in pct-tools).
- PCTMOUSE (mouse), PCTANSI (colours), APLCLOCK (the IIgs's clock), PCTQUIT,
  TEXT80 (back to text) in C:\FREEDOS and the tools on D:, by Michele Di Paola, MIT
  License. github.com/Micheledipaola/pct-tools

To use your own disk with MS-DOS or Windows, copy your MSDOSVOL over this
one, or write its path on the DISK line of GST.CONFIG.
More memory for PC/GEOS: EMS memory in the settings (Open Apple-Esc).
