; ADLTEST.COM - the AdLib card (ports 388, 389) and the PC speaker:
; finds the card as games do, plays a scale on three instruments, a chord on
; nine voices, the five drums, then a scale on the speaker.
; nasm -f bin -o ADLTEST.COM ADLTEST.ASM
; MIT License. (C) 2026 Michele Di Paola
	cpu	8086
	org	100h
	mov	dx,m0
	call	say
	mov	ax,6004h		; reset the timers
	call	wr
	mov	ax,8004h
	call	wr
	mov	dx,388h
	in	al,dx
	mov	bl,al
	mov	ax,0FF02h
	call	wr
	mov	ax,2104h		; start timer 1
	call	wr
	mov	cx,200
.w:	in	al,dx
	loop	.w
	mov	bh,al
	mov	ax,6004h
	call	wr
	mov	ax,8004h
	call	wr
	and	bx,0E0E0h
	cmp	bx,0C000h
	je	.yes
	mov	dx,m_no
	call	say
	jmp	spk
.yes:	mov	dx,m_ok
	call	say
	mov	cx,0F5h			; all registers to 0
.z:	mov	ah,0
	mov	al,cl
	call	wr
	loop	.z
	mov	ax,2001h
	call	wr
	mov	si,ins			; three instruments: a scale each
.i:	mov	cl,0
	call	setins
	mov	di,scale
	mov	cx,8
.n:	mov	bx,[di]

	push	cx
	mov	cl,0
	call	keyon
	mov	cx,4
	call	wait_
	mov	cl,0
	call	keyoff
	mov	cx,1
	call	wait_
	pop	cx
	inc	di
	inc	di
	loop	.n
	cmp	si,ins_end
	jb	.i
	mov	cl,0			; nine voices together
.c:	mov	si,ins
	push	cx
	call	setins
	pop	cx
	mov	bl,cl
	mov	bh,0
	shl	bx,1
	mov	bx,[bx+chord]
	call	keyon
	inc	cl
	cmp	cl,9
	jb	.c
	mov	cx,30
	call	wait_
	mov	cl,0
.o:	call	keyoff
	inc	cl
	cmp	cl,9
	jb	.o
	mov	cx,10
	call	wait_
	mov	dx,m_dr			; drums
	call	say
	mov	si,drset
.d:	lodsw
	or	ax,ax
	jz	.d1
	call	wr
	jmp	.d
.d1:	mov	bx,1020h		; BD, SD, TT, CY, HH
.d2:	mov	al,0BDh
	mov	ah,bl
	call	wr
	mov	al,0BDh
	mov	ah,bl
	or	ah,bh
	call	wr
	mov	cx,9
	call	wait_
	shr	bh,1
	jnz	.d2
	mov	ax,00BDh
	call	wr
spk:	mov	dx,m_sp
	call	say
	mov	al,0B6h
	out	43h,al
	mov	di,scale2
	mov	cx,8
.n:	mov	ax,[di]
	out	42h,al
	mov	al,ah
	out	42h,al
	in	al,61h
	or	al,3
	out	61h,al
	push	cx
	mov	cx,4
	call	wait_
	pop	cx
	inc	di
	inc	di
	loop	.n
	in	al,61h
	and	al,0FCh
	out	61h,al
	mov	dx,m_end
	call	say
	mov	ax,4C00h
	int	21h

say:	mov	ah,9
	int	21h
	ret
; register AL = AH, with the waits games use (6 and 35 reads)
wr:	push	ax
	push	cx
	push	dx
	mov	dx,388h
	out	dx,al
	mov	cx,6
.a:	in	al,dx
	loop	.a
	inc	dx
	mov	al,ah
	out	dx,al
	dec	dx
	mov	cx,35
.b:	in	al,dx
	loop	.b
	pop	dx
	pop	cx
	pop	ax
	ret
; CX clock ticks (18.2 a second)
wait_:	push	ax
	push	dx
	push	cx
	mov	ah,0
	int	1Ah
	pop	cx
	add	cx,dx
.w:	push	cx
	mov	ah,0
	int	1Ah
	pop	cx
	cmp	dx,cx
	jb	.w
	pop	dx
	pop	ax
	ret
; instrument at SI (11 bytes, SI goes past it) on channel CL
setins:	push	di
	push	cx
	mov	bl,cl
	mov	bh,0
	mov	bl,[bx+ops]
	mov	di,regs
	mov	cx,10
.l:	mov	al,[di]
	add	al,bl
	inc	di
	mov	ah,[si]
	inc	si
	call	wr
	loop	.l
	pop	cx
	mov	al,0C0h
	add	al,cl
	mov	ah,[si]
	inc	si
	call	wr
	pop	di
	ret
regs	db	20h,23h,40h,43h,60h,63h,80h,83h,0E0h,0E3h
ops	db	0,1,2,8,9,10,16,17,18
; BX = block * 1024 + F-number, channel CL
keyon:	mov	al,0A0h
	add	al,cl
	mov	ah,bl
	call	wr
	mov	al,0B0h
	add	al,cl
	mov	ah,bh
	or	ah,20h
	call	wr
	mov	[last],bh
	ret
keyoff:	mov	al,0B0h
	add	al,cl
	mov	ah,[last]
	call	wr
	ret
last	db	0
; 20m 20c 40m 40c 60m 60c 80m 80c E0m E0c C0
ins	db	01h,01h,10h,00h,0F0h,0F0h,77h,77h,0,0,08h	; mild brass
	db	01h,11h,4Fh,00h,0F1h,0F2h,53h,74h,0,0,06h	; piano-like
	db	07h,12h,4Fh,00h,0F2h,0F2h,60h,72h,0,0,08h	; bell
ins_end:
F4	equ	4*1024
scale	dw	F4+343,F4+385,F4+432,F4+458,F4+514,F4+577,F4+647,F4+686
chord	dw	F4+343,F4+432,F4+514,F4+686,F4+864,F4+1023-1024+1024,F4+172,F4+216,F4+257
scale2	dw	4560,4063,3619,3416,3043,2711,2415,2280
drset	db	30h,00h,33h,00h,50h,0Bh,53h,00h,70h,0A8h,73h,0D6h,90h,4Ch,93h,4Fh
	db	31h,0Ch,51h,00h,71h,0F8h,91h,0B5h,34h,0Ch,54h,00h,74h,0F8h,94h,0B5h
	db	32h,04h,52h,00h,72h,0F7h,92h,0B5h,35h,01h,55h,00h,75h,0F5h,95h,0B5h
	db	0A6h,00h,0B6h,09h,0A7h,00h,0B7h,0Ah,0A8h,57h,0B8h,09h,0C6h,08h
	dw	0
m0	db	'AdLib test',13,10,'$'
m_ok	db	'An AdLib card answers. Three scales, nine voices...',13,10,'$'
m_no	db	'No AdLib card.',13,10,'$'
m_dr	db	'Drums: bass, snare, tom, cymbal, hi-hat',13,10,'$'
m_sp	db	'The PC speaker',13,10,'$'
m_end	db	'Done.',13,10,'$'
