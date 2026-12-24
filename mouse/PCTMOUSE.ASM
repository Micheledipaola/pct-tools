; PCTMOUSE.COM - INT 33h mouse driver for the PC Transporter's IIgs mouse,
; through the Microsoft InPort bus mouse of GS Transporter (ports 23C-23F,
; IRQ 2; also AE's MOUSE driver under AEPC.SYSTEM).
; Every port access is one byte. The pointer is drawn in text modes only:
; in graphics programs draw their own (GEM, Windows and GEOS do).
; nasm -f bin -o PCTMOUSE.COM PCTMOUSE.ASM
; MIT License. (C) 2026 Michele Di Paola
	cpu	186
	org	100h
IPADR	equ	23Ch
IPDAT	equ	23Dh
IPID	equ	23Eh
MODE	equ	09h			; data interrupts

start:	jmp	init
sig	db	'PCTMOUSE'
old33	dd	0
old0a	dd	0

; ---- the driver's state ----
state:
posx	dw	0
posy	dw	0
remx	dw	0			; mickeys not yet worth a step
remy	dw	0
minx	dw	0
maxx	dw	639
miny	dw	0
maxy	dw	199
ratx	dw	8			; mickeys for 8 pixels
raty	dw	16
mickx	dw	0
micky	dw	0
butt	dw	0
hidden	dw	-1			; 0 or more: shown
umask	dw	0
uoff	dw	0
useg	dw	0
scrmsk	dw	0FFFFh			; text pointer: and, xor
curmsk	dw	7700h
pcnt	dw	0,0			; presses, left and right, with place
ppx	dw	0,0
ppy	dw	0,0
rcnt	dw	0,0			; releases
rpx	dw	0,0
rpy	dw	0,0
state_end:
curp	dw	0			; where the pointer is drawn
curw	dw	0			; what was there
curon	db	0
inusr	db	0
evt	dw	0
nbut	dw	0

; ---- IRQ 2 ----
int0a:	push	ax
	push	bx
	push	cx
	push	dx
	push	si
	push	di
	push	ds
	push	es
	push	bp
	push	cs
	pop	ds
	cld
	mov	al,7			; hold while it is read
	call	ipset
	mov	al,MODE|20h
	call	ipput
	xor	al,al
	call	ipget
	mov	bl,al			; status: 4 left, 1 right
	mov	al,1
	call	ipget
	cbw
	mov	si,ax
	mov	al,2
	call	ipget
	cbw
	mov	di,ax
	mov	al,7
	call	ipset
	mov	al,MODE
	call	ipput
	mov	al,20h
	out	20h,al
	xor	bh,bh			; buttons as INT 33h has them
	mov	ax,bx
	shr	al,2
	and	al,1
	and	bl,1
	shl	bl,1
	or	al,bl
	xor	ah,ah
	mov	[nbut],ax
	mov	word [evt],0
	; movement
	mov	ax,si
	or	ax,di
	jz	.b
	or	word [evt],1
	add	[mickx],si
	add	[micky],di
	mov	ax,si			; pixels = mickeys * 8 / ratio
	shl	ax,3
	add	ax,[remx]
	cwd
	idiv	word [ratx]
	mov	[remx],dx
	add	ax,[posx]
	mov	bx,minx
	call	clamp
	mov	[posx],ax
	mov	ax,di
	shl	ax,3
	add	ax,[remy]
	cwd
	idiv	word [raty]
	mov	[remy],dx
	add	ax,[posy]
	mov	bx,miny
	call	clamp
	mov	[posy],ax
.b:	mov	ax,[nbut]		; buttons: press and release counts
	xor	ax,[butt]
	mov	cx,[nbut]
	mov	[butt],cx
	xor	bx,bx
.bl:	shr	ax,1
	jnc	.bn
	mov	si,pcnt
	mov	dx,2			; event: press left 2, right 8
	test	cl,1
	jnz	.bp
	mov	si,rcnt
	mov	dx,4			; release left 4, right 16
.bp:	test	bx,bx
	jz	.bq
	shl	dx,2
.bq:	or	[evt],dx
	inc	word [si+bx]
	mov	dx,[posx]
	mov	[si+bx+4],dx
	mov	dx,[posy]
	mov	[si+bx+8],dx
.bn:	shr	cx,1
	inc	bx
	inc	bx
	cmp	bx,4
	jb	.bl
	test	word [evt],1
	jz	.nd
	call	redraw
.nd:	mov	ax,[evt]		; the program's handler
	and	ax,[umask]
	jz	.x
	cmp	byte [inusr],0
	jne	.x
	inc	byte [inusr]
	mov	bx,[butt]
	mov	cx,[posx]
	mov	dx,[posy]
	mov	si,[mickx]
	mov	di,[micky]
	sti
	call	far [uoff]
	cli
	mov	byte [cs:inusr],0
.x:	pop	bp
	pop	es
	pop	ds
	pop	di
	pop	si
	pop	dx
	pop	cx
	pop	bx
	pop	ax
	iret

clamp:	cmp	ax,[bx]			; AX into [BX] .. [BX+2]
	jge	.a
	mov	ax,[bx]
.a:	cmp	ax,[bx+2]
	jle	.r
	mov	ax,[bx+2]
.r:	ret

ipset:	mov	dx,IPADR		; register AL
	out	dx,al
	ret
ipput:	mov	dx,IPDAT
	out	dx,al
	ret
ipget:	mov	dx,IPADR		; AL = register -> AL = its value
	out	dx,al
	inc	dx
	in	al,dx
	ret

; ---- the text pointer ----
redraw:	call	erase
draw:	cmp	word [hidden],0
	jl	.r
	push	es
	mov	ax,40h
	mov	es,ax
	mov	al,[es:49h]		; the video mode: text only
	mov	bx,[es:4Ah]		; columns
	mov	di,[es:4Eh]		; the page's start
	cmp	al,3
	ja	.x
	mov	ax,[posy]
	shr	ax,3
	mul	bx
	shl	ax,1
	add	di,ax
	mov	ax,[posx]
	shr	ax,3
	cmp	bx,40
	ja	.w
	shr	ax,1
.w:	shl	ax,1
	add	di,ax
	mov	ax,0B800h
	mov	es,ax
	mov	ax,[es:di]
	mov	[curp],di
	mov	[curw],ax
	and	ax,[scrmsk]
	xor	ax,[curmsk]
	mov	[es:di],ax
	mov	byte [curon],1
.x:	pop	es
.r:	ret
erase:	cmp	byte [curon],0
	je	.r
	mov	byte [curon],0
	push	es
	mov	ax,40h
	mov	es,ax
	cmp	byte [es:49h],3		; (the mode has changed: nothing left)
	ja	.x
	mov	ax,0B800h
	mov	es,ax
	mov	di,[curp]
	mov	bx,[curw]		; only if it is still our pointer
	mov	ax,bx
	and	ax,[scrmsk]
	xor	ax,[curmsk]
	cmp	[es:di],ax
	jne	.x
	mov	[es:di],bx
.x:	pop	es
.r:	ret

; ---- INT 33h ----  frame: bp+0 ds, es, bp, di, si, dx, cx, bx, ax
FDS	equ	0
FES	equ	2
FDI	equ	6
FSI	equ	8
FDX	equ	10
FCX	equ	12
FBX	equ	14
FAX	equ	16
int33:	push	ax
	push	bx
	push	cx
	push	dx
	push	si
	push	di
	push	bp
	push	es
	push	ds
	mov	bp,sp
	push	cs
	pop	ds
	cld
	cmp	ax,24h
	ja	.x
	mov	si,ax
	shl	si,1
	call	[cs:si+funcs]
.x:	pop	ds
	pop	es
	pop	bp
	pop	di
	pop	si
	pop	dx
	pop	cx
	pop	bx
	pop	ax
	iret
funcs	dw	f00,f01,f02,f03,f04,f05,f06,f07,f08,none,f0a,f0b,f0c,none,none,f0f
	dw	f02,none,none,none,f14,f15,f16,f17,none,none,none,f1b,none,none,none,none
	dw	none,f00,none,none,f24
none:	ret
f00:	cli
	call	erase
	push	ds
	pop	es
	mov	di,state
	mov	si,defs
	mov	cx,state_end-state
	rep	movsb
	mov	ax,40h			; 40 columns or 80: 0-639 all the same
	mov	es,ax
	sti
	mov	word [bp+FAX],0FFFFh
	mov	word [bp+FBX],2
	ret
f01:	cli
	cmp	word [hidden],0
	jge	.r
	inc	word [hidden]
	jnz	.r
	call	draw
.r:	sti
	ret
f02:	cli
	cmp	word [hidden],0
	jl	.n
	call	erase
.n:	dec	word [hidden]
	sti
	ret
f03:	cli
	mov	ax,[butt]
	mov	[bp+FBX],ax
	mov	ax,[posx]
	mov	[bp+FCX],ax
	mov	ax,[posy]
	mov	[bp+FDX],ax
	sti
	ret
f04:	cli
	mov	ax,cx
	mov	bx,minx
	call	clamp
	mov	[posx],ax
	mov	ax,dx
	mov	bx,miny
	call	clamp
	mov	[posy],ax
	call	redraw
	sti
	ret
f06:	mov	si,rcnt
	jmp	short f05.g
f05:	mov	si,pcnt
.g:	cli
	mov	bx,[bp+FBX]
	and	bx,1
	shl	bx,1
	xor	ax,ax
	xchg	ax,[si+bx]
	mov	[bp+FBX],ax
	mov	ax,[si+bx+4]
	mov	[bp+FCX],ax
	mov	ax,[si+bx+8]
	mov	[bp+FDX],ax
	mov	ax,[butt]
	mov	[bp+FAX],ax
	sti
	ret
f07:	mov	bx,minx
	jmp	short f08.g
f08:	mov	bx,miny
.g:	cli
	cmp	cx,dx
	jle	.o
	xchg	cx,dx
.o:	mov	[bx],cx
	mov	[bx+2],dx
	mov	si,posx
	cmp	bx,minx
	je	.p
	mov	si,posy
.p:	mov	ax,[si]
	call	clamp
	mov	[si],ax
	call	redraw
	sti
	ret
f0a:	test	bx,bx			; the software text pointer
	jnz	.r
	cli
	call	erase
	mov	ax,[bp+FCX]
	mov	[scrmsk],ax
	mov	ax,[bp+FDX]
	mov	[curmsk],ax
	call	draw
	sti
.r:	ret
f0b:	cli
	xor	ax,ax
	xchg	ax,[mickx]
	mov	[bp+FCX],ax
	xor	ax,ax
	xchg	ax,[micky]
	mov	[bp+FDX],ax
	sti
	ret
f14:	cli				; as 0C, giving the old one back
	mov	ax,[umask]
	mov	[bp+FCX],ax
	mov	ax,[uoff]
	mov	[bp+FDX],ax
	mov	ax,[useg]
	push	word [bp+FES]
	mov	[bp+FES],ax
	pop	ax
	jmp	short f0c.g
f0c:	cli
	mov	ax,[bp+FES]
.g:	mov	[useg],ax
	mov	[uoff],dx
	mov	[umask],cx
	sti
	ret
f0f:	jcxz	.r
	test	dx,dx
	jz	.r
	mov	[ratx],cx
	mov	[raty],dx
.r:	ret
f15:	mov	word [bp+FBX],state_end-state
	ret
f16:	mov	di,dx			; save the state at ES:DX
	mov	es,[bp+FES]
	mov	si,state
	mov	cx,state_end-state
	cli
	rep	movsb
	sti
	ret
f17:	cli				; and back
	call	erase
	mov	si,[bp+FDX]
	push	ds
	pop	es
	mov	ds,[bp+FES]
	mov	di,state
	mov	cx,state_end-state
	rep	movsb
	push	cs
	pop	ds
	call	draw
	sti
	ret
f1b:	mov	word [bp+FBX],50
	mov	word [bp+FCX],50
	mov	word [bp+FDX],50
	ret
f24:	mov	word [bp+FBX],0626h	; version 6.26, an InPort mouse, IRQ 2
	mov	word [bp+FCX],0302h
	ret
defs:	dw	320,96,0,0,0,639,0,199,8,16,0,0,0,-1,0,0,0,0FFFFh,7700h
	times	12 dw 0
res_end:

; ---- installation ----
init:	mov	dx,m_ban
	mov	ah,9
	int	21h
	mov	ax,3533h
	int	21h
	mov	[old33],bx
	mov	[old33+2],es
	mov	di,sig			; already here?
	mov	si,sig
	mov	cx,4
	repe	cmpsw
	mov	dx,m_two
	je	fail
	mov	dx,IPID			; the InPort's signature: DE and 10 in turn
	in	al,dx
	mov	ah,al
	in	al,dx
	cmp	ax,0DE10h
	je	.ok
	cmp	ax,10DEh
	mov	dx,m_no
	jne	fail
.ok:	mov	ax,350Ah
	int	21h
	mov	[old0a],bx
	mov	[old0a+2],es
	push	ds
	pop	es
	mov	si,defs
	mov	di,state
	mov	cx,state_end-state
	rep	movsb
	mov	ax,250Ah
	mov	dx,int0a
	int	21h
	mov	ax,2533h
	mov	dx,int33
	int	21h
	cli
	mov	al,80h			; reset, then the mode
	call	ipset
	mov	al,7
	call	ipset
	mov	al,MODE
	call	ipput
	in	al,21h
	and	al,0FBh
	out	21h,al
	sti
	mov	dx,m_ok
	mov	ah,9
	int	21h
	mov	es,[2Ch]
	mov	ah,49h
	int	21h
	mov	dx,(res_end-$$+100h+15)/16
	mov	ax,3100h
	int	21h
fail:	mov	ah,9
	int	21h
	mov	ax,4C01h
	int	21h
m_ban	db	'PCTMOUSE 1.0 - mouse driver for the PC Transporter',13,10
	db	'(C) 2026 Michele Di Paola - MIT License',13,10,'$'
m_ok	db	'The IIgs mouse is ready (INT 33h). Open Apple + click: right button.',13,10,'$'
m_two	db	'It is already loaded.',13,10,'$'
m_no	db	'No bus mouse answers: it needs GS Transporter (or the MOUSE driver of AEPC).',13,10,'$'
