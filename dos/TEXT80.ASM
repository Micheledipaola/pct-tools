; TEXT80.COM - after a program that may have stopped in a graphics mode:
; nothing in a text mode, else waits for a key (what is on the screen may be
; its last message) and goes back to 80-column text.
; nasm -f bin -o TEXT80.COM TEXT80.ASM
; MIT License. (C) 2026 Michele Di Paola
	cpu	8086
	org	100h
	mov	ah,0Fh
	int	10h
	cmp	al,3
	jbe	.x
	mov	dx,m
	mov	ah,9
	int	21h
	xor	ah,ah
	int	16h
	mov	ax,3
	int	10h
.x:	mov	ax,4C00h
	int	21h
m	db	13,10,'The program stopped in graphics mode. Press a key.',13,10,'$'
