; APLCLOCK.COM - set the DOS date and time from the IIgs's clock (port 2C0,
; docs/AEPC_PROTOCOL.md, 7). A new program, for GS Transporter and for AEPC;
; Applied Engineering's own APLCLOCK reads the same port.
; nasm -f bin -o APLCLOCK.COM APLCLOCK.ASM
; MIT License. (C) 2026 Michele Di Paola
	cpu	8086
	org	100h
	cld
	mov	dx,2C0h			; this read asks for the time
	in	al,dx
	mov	cx,5
	mov	di,buf
	stosb
.r:	inc	dx			; year high, month, day, hour, minute
	in	al,dx
	stosb
	loop	.r
	mov	cx,[buf]		; AEPC counts from 1900: 1926 is 2026
	cmp	cx,1980
	jae	.y
	add	cx,100
.y:	cmp	cx,2099
	ja	bad
	mov	dh,[buf+2]
	mov	dl,[buf+3]
	mov	ah,2Bh
	int	21h
	or	al,al
	jnz	bad
	mov	ch,[buf+4]
	mov	cl,[buf+5]
	xor	dx,dx
	mov	ah,2Dh
	int	21h
	or	al,al
	jnz	bad
	mov	ax,4C00h
	int	21h
bad:	mov	dx,m_no
	mov	ah,9
	int	21h
	mov	ax,4C01h
	int	21h
m_no	db	'APLCLOCK: the IIgs clock does not answer.',13,10,'$'
buf	equ	$
