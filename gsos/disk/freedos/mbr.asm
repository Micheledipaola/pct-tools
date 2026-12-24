; mbr.asm - the first sector of the PC's hard disk: starts the active
; partition (CHS, 8086). nasm -f bin -o mbr.bin mbr.asm
; MIT License. (C) 2026 Michele Di Paola
	cpu	8086
	org	0600h
	xor	ax,ax
	cli
	mov	ss,ax
	mov	sp,7C00h
	sti
	mov	ds,ax
	mov	es,ax
	cld
	mov	si,7C00h		; out of the way of the boot sector
	mov	di,0600h
	mov	cx,256
	rep	movsw
	jmp	0:go
go:	mov	si,0600h+1BEh
	mov	cx,4
.f:	cmp	byte [si],80h
	je	.a
	add	si,16
	loop	.f
	mov	bx,m_none
	jmp	short msg
.a:	mov	di,4			; four tries
.r:	mov	dx,[si]			; DL = 80h, DH = head
	mov	cx,[si+2]		; sector, cylinder
	mov	bx,7C00h
	mov	ax,0201h
	int	13h
	jnc	.ok
	xor	ah,ah
	int	13h
	dec	di
	jnz	.r
	mov	bx,m_err
	jmp	short msg
.ok:	cmp	word [7DFEh],0AA55h
	mov	bx,m_none
	jne	msg
	mov	dl,[si]
	jmp	0:7C00h
msg:	mov	al,[bx]
	test	al,al
	jz	$
	inc	bx
	push	bx
	mov	bx,7
	mov	ah,0Eh
	int	10h
	pop	bx
	jmp	msg
m_none	db	'No system on the hard disk.',0
m_err	db	'Hard disk read error.',0
	times 1B8h-($-$$) db 0
