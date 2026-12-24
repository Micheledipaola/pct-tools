# The PC's hard disk with FreeDOS and PC/GEOS

`mkfreedos.sh OUT` makes a 16 MB `MSDOSVOL` that starts by itself: FreeDOS
(kernel 2044 for the 8086, FreeCOM 0.86), `PCTMOUSE` and the programs of
[`dos/`](../../../dos/), the OpenGEM 7 desktop and, typing `GEOS`, PC/GEOS
(`mkgeos.py`: GeoManager with Clock, Solitaire and Text File Editor). It downloads FreeDOS and
OpenGEM from ibiblio.org; for PC/GEOS put `pcgeos-ensemble_nc.zip`, from the
releases of github.com/bluewaysw/pcgeos, in the same folder (`FREEDOS=`) or
give its path (`PCGEOS=`). `mbr.asm` is the disk's first sector.

PC/GEOS Ensemble is built for the 386, and on the card's V30 its kernel
crashes at the first thread switch: `mkgeos.py` puts 16-bit instructions in
their place and leaves out the modules with 386 code. An emulator that also
runs 386 instructions does not show this. The changed one runs on
a real card, but at 2.8 MHz it loads very slowly (30 seconds or more of black
screen first): it is for an accelerated IIgs.

PC/GEOS uses the CGA driver as "640x200 Black & White": the other choice
looks for the 6845 by reading a register back, and does not find it here.

Licences: FreeDOS and OpenGEM GNU GPL 2 or later, PC/GEOS Apache 2.0; their
texts are on the disk (`README.TXT`). The sources of the GPL programs are in
[`source/`](source/), as downloaded from ibiblio.org.
