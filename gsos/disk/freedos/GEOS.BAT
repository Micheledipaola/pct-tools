@ECHO OFF
C:
IF NOT EXIST \GEOS\LOADER.EXE GOTO NONE
CD \GEOS
ECHO PC/GEOS is loading. At 2.8 MHz it takes very long, with a black screen for
ECHO 30 seconds or more: better with an accelerator on. GEM is the quick desktop.
LOADER
CD \
TEXT80
GOTO END
:NONE
ECHO PC/GEOS is not on this disk.
:END
