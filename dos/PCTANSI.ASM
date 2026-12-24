; PCTANSI.COM - ANSI colours and cursor moves for a DOS without ANSI.SYS
; (FreeDOS, whose console writes every character with INT 29h). Text modes;
; in graphics modes characters go through unchanged.
;   ESC[..m colours   ESC[r;cH / f place   ESC[nA B C D moves
;   ESC[2J clear      ESC[K to the end of the line   ESC[s ESC[u keep, back
; nasm -f bin -o PCTANSI.COM PCTANSI.ASM
; MIT License. (C) 2026 Michele Di Paola
	cpu	186
	org	100h
	jmp	init
sig	db	'PCTANSI1'
attr	db	7
state	db	0			; 0 text, 1 after ESC, 2 in ESC[
np	db	0
par	times 8 db 0
keep	dw	0

int29:	pusha
	push	ds
	push	es
	push	cs
	pop	ds
	cld
	mov	cl,al
	cmp	byte [state],0
	jne	seq
	cmp	al,27
	jne	.c
	inc	byte [state]
	jmp	short done
.c:	mov	ah,0Fh
	int	10h			; AL mode, BH page
	cmp	al,3
	ja	.tty
	cmp	cl,32
	jb	.tty
	mov	al,cl
	mov	bl,[attr]
	push	cx
	mov	cx,1
	mov	ah,9
	int	10h
	pop	cx
.tty:	mov	al,cl
	mov	bl,7
	mov	ah,0Eh
	int	10h
done:	pop	es
	pop	ds
	popa
	iret

seq:	cmp	byte [state],2
	je	.p
	mov	byte [state],0
	cmp	al,'['
	jne	int29.c
	mov	byte [state],2
	mov	byte [np],0
	push	ds
	pop	es
	mov	di,par
	mov	cx,4
	xor	ax,ax
	rep	stosw
	jmp	done
.p:	mov	bl,[np]
	xor	bh,bh
	cmp	al,';'
	jne	.d
	cmp	bl,7
	jae	done
	inc	byte [np]
	jmp	done
.d:	cmp	al,'0'
	jb	.q
	cmp	al,'9'
	ja	.fin
	sub	al,'0'
	mov	cl,al
	mov	al,10
	mul	byte [par+bx]
	add	al,cl
	mov	[par+bx],al
	jmp	done
.q:	cmp	al,'?'			; ESC[=7h and ESC[?25h: read and left
	je	done
	cmp	al,'='
	je	done
.fin:	mov	byte [state],0
	push	ax
	mov	ah,0Fh
	int	10h
	mov	[cols],ah
	cmp	al,3
	pop	ax
	ja	done
	mov	di,cmds			; the letter
	push	ds
	pop	es
	push	cx
	mov	cx,ncmd
	repne	scasb
	pop	cx
	jne	done
	sub	di,cmds+1
	shl	di,1
	push	bx
	mov	ah,3			; DX the cursor, BH the page
	int	10h
	pop	ax
	mov	cl,[par]
	call	[di+cmdt]
	jmp	done
cmds	db	'mHfABCDJKsu'
ncmd	equ	$-cmds
cmdt	dw	c_m,c_h,c_h,c_a,c_b,c_c,c_d,c_j,c_k,c_s,c_u
cols	db	80

c_s:	mov	[keep],dx
	ret
c_u:	mov	dx,[keep]
	jmp	short place
c_h:	mov	dh,cl
	mov	dl,[par+1]
	or	dh,dh
	jz	.a
	dec	dh
.a:	or	dl,dl
	jz	place
	dec	dl
	jmp	short place
one:	or	cl,cl
	jnz	.r
	inc	cl
.r:	ret
c_a:	call	one
	sub	dh,cl
	jae	place
	xor	dh,dh
	jmp	short place
c_b:	call	one
	add	dh,cl
	jmp	short place
c_c:	call	one
	add	dl,cl
	jmp	short place
c_d:	call	one
	sub	dl,cl
	jae	place
	xor	dl,dl
place:	cmp	dh,24			; DX, kept on the screen
	jbe	.a
	mov	dh,24
.a:	mov	al,[cols]
	dec	al
	cmp	dl,al
	jbe	.b
	mov	dl,al
.b:	mov	ah,2
	int	10h
	ret
c_j:	cmp	cl,2
	jne	.r
	push	bx
	mov	ax,600h
	mov	bh,[attr]
	xor	cx,cx
	mov	dh,24
	mov	dl,[cols]
	dec	dl
	int	10h
	pop	bx
	xor	dx,dx
	jmp	short place
.r:	ret
c_k:	mov	ax,920h
	mov	bl,[attr]
	mov	cl,[cols]
	sub	cl,dl
	xor	ch,ch
	int	10h
	ret
c_m:	mov	cl,[np]
	xor	ch,ch
	inc	cx
	mov	si,par
	mov	ah,[attr]
.l:	lodsb
	or	al,al
	jnz	.1
	mov	ah,7
.1:	cmp	al,1
	jne	.5
	or	ah,8
.5:	cmp	al,5
	jne	.7
	or	ah,80h
.7:	cmp	al,7
	jne	.30
	ror	ah,4			; black on white (and the bold as blink)
	and	ah,7Fh
.30:	mov	bx,rgb
	sub	al,30
	jb	.n
	cmp	al,7
	ja	.40
	xlatb
	and	ah,0F8h
	or	ah,al
	jmp	short .n
.40:	sub	al,10
	jb	.n
	cmp	al,7
	ja	.n
	xlatb
	shl	al,4
	and	ah,8Fh
	or	ah,al
.n:	loop	.l
	mov	[attr],ah
	ret
rgb	db	0,4,2,6,1,5,3,7			; ANSI's colours as the CGA's
res_end:

init:	mov	ax,3529h
	int	21h
	mov	di,sig
	mov	si,sig
	mov	cx,4
	cld
	repe	cmpsw
	mov	dx,m_two
	je	.f
	mov	dx,int29
	mov	ax,2529h
	int	21h
	mov	es,[2Ch]
	mov	ah,49h
	int	21h
	mov	dx,(res_end-$$+100h+15)/16
	mov	ax,3100h
	int	21h
.f:	mov	ah,9
	int	21h
	mov	ax,4C01h
	int	21h
m_two	db	'PCTANSI is already loaded.',13,10,'$'
