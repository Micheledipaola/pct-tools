; PCTQUIT.COM - leave the PC and go back to the IIgs: GS Transporter's (or
; AEPC's) mailbox command AE. A new program: Applied Engineering's own
; PCTQUIT does the same through the same ports (docs/AEPC_PROTOCOL.md, 9).
; nasm -f bin -o PCTQUIT.COM PCTQUIT.ASM
; MIT License. (C) 2026 Michele Di Paola
	cpu	8086
	org	100h
	mov	ah,0Dh			; what DOS still holds goes to the disk
	int	21h
	mov	ax,cs			; the block's linear address: DL:AX
	mov	cl,4
	rol	ax,cl
	mov	dl,al
	and	dl,0Fh
	and	al,0F0h
	add	ax,block
	adc	dl,80h			; 80: go
	out	2Ah,al
	mov	al,ah
	out	29h,al
	mov	al,dl
	out	28h,al
	call	secs			; six seconds, then nobody has answered
	mov	bl,dh
	mov	cx,6
.w:	call	secs
	cmp	dh,bl
	je	.w
	mov	bl,dh
	loop	.w
	mov	dx,m_no
	mov	ah,9
	int	21h
	mov	ax,4C01h
	int	21h
secs:	push	cx			; DH = the DOS clock's second
	mov	ah,2Ch
	int	21h
	pop	cx
	ret
m_no	db	'The IIgs does not answer.',13,10,'$'
block	db	0AEh
