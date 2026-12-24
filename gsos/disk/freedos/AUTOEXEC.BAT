@ECHO OFF
PATH C:\;C:\FREEDOS;D:\;D:\MTCP
PCTANSI
APLCLOCK
PROMPT $e[1;35mApplied Engineering$e[36m PC/Transporter ($d $t$h$h$h)$e[K$_$p$g
PCTMOUSE
PRODRIVE /S
REM The desktop: OpenGEM. Put GEOS.BAT here for PC/GEOS (bigger, starts
REM later), or REM in front of the line for the prompt only
CALL GEM.BAT
ECHO FreeDOS. Type GEM or GEOS for a desktop. README.TXT tells more.
