# PCTMOUSE.COM: a mouse driver for DOS

INT 33h (functions 0-8, 0A-0C, 0F, 14-17, 1B, 21, 24) on the IIgs mouse, through the
Microsoft InPort bus mouse GS Transporter gives the PC (ports 23C-23F,
IRQ 2). Load it from `AUTOEXEC.BAT`. Open Apple + click is the right
button. It draws the pointer in text modes only; GEM, PC/GEOS and Windows
draw their own. MIT License. Build: `nasm -f bin -o PCTMOUSE.COM PCTMOUSE.ASM`.

Why not CuteMouse: it reads two ports of the serial mouse with one 16-bit
`IN` at an odd address, which never ends in the emulator (each half stops the
V30 and the whole instruction runs again); on the real card it is not known.

Tested in EmuBuddy with OpenGEM and PC/GEOS under FreeDOS, and with both
on a real card.
