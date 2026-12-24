; PCTPKT.COM - Packet driver (FTP Software spec 1.11, class 1 Ethernet)
; for the PC Transporter, through the ETHER bridge driver.
;
; Cards:  Uthernet II (W5100, MACRAW on socket 0)
;         CoGS (link layer, bridge mode, poll mode when the firmware has it)
;
; ETHER maps I/O ports 300h-30Fh to the card registers $C0n0-$C0nF of the
; slot chosen in the Control Panel, port 316h reads the slot, and ports
; 310h-316h run block transfers between a card register and PC memory.
;
; Receive is polled from the timer interrupt (INT 08h) and after every send.
;
; Usage: PCTPKT [int] [/M:xx:xx:xx:xx:xx:xx]     int: 0x60..0x80, default 0x60
;
; Assemble: nasm -f bin -o PCTPKT.COM PCTPKT.ASM
; MIT License. (C) 2026 Michele Di Paola and contributors.

	cpu	186
	org	100h

NH	equ	8		; handles
HSZ	equ	14		; handle record: used, len, type[8], recv far ptr
BUFSZ	equ	1536

P_REG	equ	300h		; card register 0
P_LIN	equ	310h		; block: linear lo, mid, hi, count lo, hi, reg
P_HOLD	equ	317h		; 1: an exchange with the card begins, 0: over (GS
				; Transporter keeps GS/OS off the card meanwhile)
P_CMD	equ	316h		; read: slot; write: 1 = card->mem, 2 = mem->card

W_MR	equ	304h
W_AH	equ	305h
W_AL	equ	306h
W_DR	equ	307h

C_DATA	equ	300h
C_STAT	equ	301h
C_RXLO	equ	302h
C_CTL	equ	304h		; write CONTROL, read LINKQ
C_ID	equ	305h
C_VER	equ	306h
C_SYNC	equ	30Ah		; parser generation: +1 when a flush-TX is done

start:	jmp	init

; ======================== resident part ==========================

pkt_entry:
	jmp	near pkt_handler
	db	'PKT DRVR',0

old_pkt	dd	0
old08	dd	0
hw_send	dw	0
hw_poll	dw	0
hw_stop	dw	0
busy	db	0
blkreg	db	7
c_pollm	db	0
mac	db	02h,50h,43h,54h,00h,00h
drvname	db	'PCTPKT',0
upcall	dd	0
dlen	dw	0
dhnd	dw	0
lin_lo	dw	0
lin_hi	db	0
ringcmd	db	0
npoll	db	0
hdr	dw	0
rxrd	dw	0
rxsz	dw	0
txlen	dw	0
txwr	dw	0
tmo	dw	0
c_op	db	0
c_len	dw	0
sav_ss	dw	0
sav_sp	dw	0
handles	times NH*HSZ db 0

; ---------- packet driver API ----------
; frame: ax 0, bx 2, cx 4, dx 6, si 8, di 10, bp 12, es 14, ds 16,
;        ip 18, cs 20, flags 22

pkt_handler:
	push	ds
	push	es
	push	bp
	push	di
	push	si
	push	dx
	push	cx
	push	bx
	push	ax
	mov	bp,sp
	cld
	push	cs
	pop	ds
	and	word [bp+22],0FFFEh
	cmp	ah,1
	je	f_info
	cmp	ah,2
	je	f_access
	cmp	ah,3
	je	f_release
	cmp	ah,4
	je	f_send
	cmp	ah,5
	je	f_term
	cmp	ah,6
	je	f_addr
	cmp	ah,7
	je	done
	mov	dl,11		; BAD_COMMAND
error:	mov	[bp+7],dl
	or	word [bp+22],1
done:	pop	ax
	pop	bx
	pop	cx
	pop	dx
	pop	si
	pop	di
	pop	bp
	pop	es
	pop	ds
	iret

f_info:
	mov	word [bp+2],1		; version
	mov	word [bp+4],0100h	; class 1, number 0
	mov	word [bp+6],1		; type
	mov	word [bp+8],drvname
	mov	[bp+16],cs
	mov	byte [bp+0],1		; basic functions
	jmp	done

f_access:
	mov	dl,2			; NO_CLASS
	cmp	byte [bp+0],1
	jne	error
	mov	dl,3			; NO_TYPE
	mov	ax,[bp+2]
	cmp	ax,0FFFFh
	je	.t
	cmp	ax,1
	jne	error
.t:	mov	dl,4			; NO_NUMBER
	mov	al,[bp+6]
	cmp	al,0
	je	.n
	cmp	al,0FFh
	jne	error
.n:	mov	dl,5			; BAD_TYPE
	mov	cx,[bp+4]
	cmp	cx,8
	ja	error
	; same type already taken?
	mov	bx,handles
	mov	ax,NH
.dup:	cmp	byte [bx],0
	je	.dn
	cmp	[bx+1],cl
	jne	.dn
	push	cx
	lea	di,[bx+2]
	mov	si,[bp+8]
	push	ds
	pop	es
	mov	ds,[bp+16]
	repe	cmpsb
	push	cs
	pop	ds
	pop	cx
	jne	.dn
	mov	dl,10			; TYPE_INUSE
	jmp	error
.dn:	add	bx,HSZ
	dec	ax
	jnz	.dup
	; free record
	mov	bx,handles
	mov	ax,1
.free:	cmp	byte [bx],0
	je	.got
	add	bx,HSZ
	inc	ax
	cmp	ax,NH
	jbe	.free
	mov	dl,9			; NO_SPACE
	jmp	error
.got:	mov	[bp+0],ax		; handle
	mov	[bx+1],cl
	lea	di,[bx+2]
	mov	si,[bp+8]
	push	ds
	pop	es
	mov	ds,[bp+16]
	rep	movsb
	push	cs
	pop	ds
	mov	ax,[bp+10]
	mov	[bx+10],ax
	mov	ax,[bp+14]
	mov	[bx+12],ax
	mov	byte [bx],1
	jmp	done

; BX = handle -> BX = record, CF if bad
chk_handle:
	mov	ax,[bp+2]
	dec	ax
	cmp	ax,NH
	jae	.bad
	mov	bx,HSZ
	mul	bx
	add	ax,handles
	mov	bx,ax
	cmp	byte [bx],0
	je	.bad
	clc
	ret
.bad:	stc
	ret

f_release:
	call	chk_handle
	mov	dl,1			; BAD_HANDLE
	jc	error
	mov	byte [bx],0
	jmp	done

f_send:
	mov	dl,12			; CANT_SEND
	mov	cx,[bp+4]
	cmp	cx,1514
	ja	error
	inc	byte [busy]
	mov	ax,[bp+16]
	mov	bx,[bp+8]
	call	hold
	call	[hw_send]
	call	unhold
	dec	byte [busy]
	mov	dl,12
	jc	error
	call	poll_safe
	jmp	done

f_addr:
	mov	dl,9			; NO_SPACE
	cmp	word [bp+4],6
	jb	error
	mov	es,[bp+14]
	mov	di,[bp+10]
	mov	si,mac
	mov	cx,6
	rep	movsb
	mov	word [bp+4],6
	jmp	done

f_term:
	call	chk_handle
	mov	dl,1
	jc	error
	mov	byte [bx],0
	; other handles still open: just release this one
	mov	bx,handles
	mov	cx,NH
.any:	cmp	byte [bx],0
	jne	done
	add	bx,HSZ
	loop	.any
	; vectors still ours?
	xor	ax,ax
	mov	es,ax
	mov	bl,[pkt_int]
	xor	bh,bh
	shl	bx,2
	mov	dl,7			; CANT_TERMINATE
	cmp	word [es:bx],pkt_entry
	jne	error
	mov	ax,cs
	cmp	[es:bx+2],ax
	jne	error
	cmp	word [es:20h],int08
	jne	error
	cmp	[es:22h],ax
	jne	error
	cli
	mov	ax,[old_pkt]
	mov	[es:bx],ax
	mov	ax,[old_pkt+2]
	mov	[es:bx+2],ax
	mov	ax,[old08]
	mov	[es:20h],ax
	mov	ax,[old08+2]
	mov	[es:22h],ax
	sti
	inc	byte [busy]
	call	hold
	call	[hw_stop]
	call	unhold
	push	cs
	pop	es
	mov	ah,49h
	int	21h
	jmp	done

pkt_int	db	60h

; ---------- receive ----------

poll_safe:
	cmp	byte [busy],0
	jne	.r
	inc	byte [busy]
	call	hold
	call	[hw_poll]
	call	unhold
	dec	byte [busy]
.r:	ret

; keep GS/OS off the card during an exchange, and let it go (all registers
; and flags kept)
hold:	push	ax
	mov	al,1
	jmp	short unhold.p
unhold:	push	ax
	mov	al,0
.p:	push	dx
	mov	dx,P_HOLD
	out	dx,al
	pop	dx
	pop	ax
	ret

int08:
	pushf
	call	far [cs:old08]
	cmp	byte [cs:busy],0
	jne	.out
	inc	byte [cs:busy]
	cli
	mov	[cs:sav_ss],ss
	mov	[cs:sav_sp],sp
	push	cs
	pop	ss
	mov	sp,stack_top
	sti
	pusha
	push	ds
	push	es
	push	cs
	pop	ds
	cld
	call	hold
	call	[hw_poll]
	call	unhold
	pop	es
	pop	ds
	popa
	cli
	mov	ss,[cs:sav_ss]
	mov	sp,[cs:sav_sp]
	dec	byte [cs:busy]
.out:	iret

; frame in buf, CX = length: hand it to the matching handle
deliver:
	mov	[dlen],cx
	mov	bx,handles
	mov	dx,1
.h:	cmp	byte [bx],0
	je	.next
	mov	cl,[bx+1]
	xor	ch,ch
	jcxz	.match
	mov	ax,cx
	add	ax,12
	cmp	ax,[dlen]
	ja	.next
	lea	si,[bx+2]
	mov	di,buf+12
	push	cs
	pop	es
	repe	cmpsb
	je	.match
.next:	add	bx,HSZ
	inc	dx
	cmp	dx,NH
	jbe	.h
	ret
.match:	mov	[dhnd],dx
	mov	ax,[bx+10]
	mov	[upcall],ax
	mov	ax,[bx+12]
	mov	[upcall+2],ax
	xor	ax,ax
	mov	bx,dx
	mov	cx,[dlen]
	push	ds
	call	far [cs:upcall]
	pop	ds
	cld
	mov	ax,es
	or	ax,di
	jz	.r
	push	es
	push	di
	mov	si,buf
	mov	cx,[dlen]
	rep	movsb
	pop	si
	pop	ds
	mov	ax,1
	mov	bx,[cs:dhnd]
	mov	cx,[cs:dlen]
	call	far [cs:upcall]
	push	cs
	pop	ds
	cld
.r:	ret

; ---------- bridge helpers ----------

; AX = segment, BX = offset -> lin_lo/lin_hi
mklin:	mov	dx,ax
	shl	ax,4
	shr	dx,12
	add	ax,bx
	adc	dl,0
	mov	[lin_lo],ax
	mov	[lin_hi],dl
	ret

; AL = command (1 card->mem, 2 mem->card), CX = count, register = blkreg
; advances lin by CX
blk:	push	ax
	mov	dx,P_LIN
	mov	al,[lin_lo]
	out	dx,al
	inc	dx
	mov	al,[lin_lo+1]
	out	dx,al
	inc	dx
	mov	al,[lin_hi]
	out	dx,al
	inc	dx
	mov	al,cl
	out	dx,al
	inc	dx
	mov	al,ch
	out	dx,al
	inc	dx
	mov	al,[blkreg]
	out	dx,al
	inc	dx
	pop	ax
	out	dx,al
	add	[lin_lo],cx
	adc	byte [lin_hi],0
	ret

; ---------- W5100 ----------

w_addr:	mov	dx,W_AH
	mov	al,bh
	out	dx,al
	inc	dx
	mov	al,bl
	out	dx,al
	ret

w_rd8:	call	w_addr
	inc	dx
	in	al,dx
	ret

w_wr8:	push	ax
	call	w_addr
	pop	ax
	inc	dx
	out	dx,al
	ret

w_rd16:	call	w_addr
	inc	dx
	in	al,dx
	mov	ah,al
	in	al,dx
	ret

w_wr16:	push	ax
	call	w_addr
	pop	ax
	inc	dx
	xchg	al,ah
	out	dx,al
	xchg	al,ah
	out	dx,al
	ret

w_waitcr:
	mov	cx,2000
.w:	push	cx
	mov	bx,0401h
	call	w_rd8
	pop	cx
	test	al,al
	jz	.r
	loop	.w
.r:	ret

; SI = ring offset, CX = count, DI = ring base, AL = command
w_ring:	mov	[ringcmd],al
	mov	ax,2000h
	sub	ax,si
	cmp	cx,ax
	jbe	.last
	sub	cx,ax
	push	cx
	mov	cx,ax
	mov	bx,di
	add	bx,si
	call	w_addr
	mov	al,[ringcmd]
	call	blk
	pop	cx
	xor	si,si
.last:	jcxz	.r
	mov	bx,di
	add	bx,si
	call	w_addr
	mov	al,[ringcmd]
	call	blk
.r:	ret

; open socket 0 in MACRAW -> AL = status ($42)
w_open:	mov	bx,0401h
	mov	al,10h			; CLOSE
	call	w_wr8
	call	w_waitcr
	mov	bx,0400h
	mov	al,44h			; MACRAW, MAC filter
	call	w_wr8
	mov	bx,0401h
	mov	al,01h			; OPEN
	call	w_wr8
	call	w_waitcr
	mov	bx,0403h
	call	w_rd8
	ret

w_poll:	mov	byte [blkreg],7
	mov	byte [npoll],16
.loop:	mov	bx,0426h
	call	w_rd16
	mov	si,ax
	mov	bx,0426h
	call	w_rd16
	cmp	ax,si
	jne	.loop
	cmp	ax,2
	jbe	.done
	mov	bx,0428h
	call	w_rd16
	mov	[rxrd],ax
	mov	ax,cs
	mov	bx,hdr
	call	mklin
	mov	si,[rxrd]
	and	si,1FFFh
	mov	cx,2
	mov	di,6000h
	mov	al,1
	call	w_ring
	mov	ax,[hdr]
	xchg	al,ah
	mov	[rxsz],ax
	sub	ax,2
	cmp	ax,14
	jb	.bad
	cmp	ax,1518
	ja	.bad
	mov	[dlen],ax
	mov	ax,cs
	mov	bx,buf
	call	mklin
	mov	si,[rxrd]
	add	si,2
	and	si,1FFFh
	mov	cx,[dlen]
	mov	di,6000h
	mov	al,1
	call	w_ring
	mov	ax,[rxrd]
	add	ax,[rxsz]
	mov	bx,0428h
	call	w_wr16
	mov	bx,0401h
	mov	al,40h			; RECV
	call	w_wr8
	call	w_waitcr
	mov	cx,[dlen]
	call	deliver
	dec	byte [npoll]
	jnz	.loop
.done:	ret
.bad:	call	w_open
	ret

; AX:BX = frame, CX = length -> CF on error
w_send:	mov	byte [blkreg],7
	call	mklin
	cmp	cx,60
	jae	.l
	mov	cx,60
.l:	mov	[txlen],cx
	mov	word [tmo],4000
.w:	mov	bx,0420h
	call	w_rd16
	cmp	ax,[txlen]
	jae	.free
	dec	word [tmo]
	jnz	.w
	stc
	ret
.free:	mov	bx,0424h
	call	w_rd16
	mov	[txwr],ax
	mov	si,ax
	and	si,1FFFh
	mov	cx,[txlen]
	mov	di,4000h
	mov	al,2
	call	w_ring
	mov	ax,[txwr]
	add	ax,[txlen]
	mov	bx,0424h
	call	w_wr16
	mov	bx,0401h
	mov	al,20h			; SEND
	call	w_wr8
	call	w_waitcr
	clc
	ret

w_stop:	mov	bx,0401h
	mov	al,10h
	call	w_wr8
	ret

; ---------- CoGS ----------

c_out:	mov	dx,C_DATA
	out	dx,al
	ret

c_in:	mov	dx,C_DATA
	in	al,dx
	ret

; -> AX = bytes queued for the host
c_count:
	mov	dx,C_RXLO
	in	al,dx
	xchg	al,ah
	inc	dx
	in	al,dx
	xchg	al,ah
	ret

; wait until CX bytes are queued -> CF on timeout
c_wait:	mov	word [tmo],30000
.w:	call	c_count
	cmp	ax,cx
	jae	.ok
	dec	word [tmo]
	jnz	.w
	stc
	ret
.ok:	clc
	ret

; read one frame: AL = opcode, CX = length, payload in buf -> CF on timeout
c_frame:
	mov	cx,3
	call	c_wait
	jc	.r
	call	c_in
	mov	[c_op],al
	call	c_in
	mov	cl,al
	call	c_in
	mov	ch,al
	mov	[c_len],cx
	jcxz	.ok
	call	c_wait
	jc	.r
	cmp	cx,BUFSZ
	ja	.skip
	mov	byte [blkreg],0
	mov	ax,cs
	mov	bx,buf
	call	mklin
	mov	cx,[c_len]
	mov	al,1
	call	blk
	jmp	.ok
.skip:	call	c_in
	loop	.skip
.ok:	mov	al,[c_op]
	mov	cx,[c_len]
	clc
.r:	ret

; AX:BX = frame, CX = length -> CF on error
c_send:	call	c_out_fix
	call	mklin
	cmp	cx,60
	jae	.l
	mov	cx,60
.l:	mov	[txlen],cx
	mov	word [tmo],4000
	mov	dx,C_STAT
.w:	in	al,dx
	test	al,40h
	jnz	.go
	dec	word [tmo]
	jnz	.w
	stc
	ret
.go:	mov	al,41h			; LINK_FRAME
	call	c_out
	mov	al,[txlen]
	call	c_out
	mov	al,[txlen+1]
	call	c_out
	mov	byte [blkreg],0
	mov	cx,[txlen]
	mov	al,2
	call	blk
	clc
	ret

c_poll:	mov	byte [npoll],16
	cmp	byte [c_pollm],0
	je	.push
.l:	mov	dx,C_CTL		; LINKQ
	in	al,dx
	test	al,al
	jz	.r
	mov	al,44h			; LINK_POLL
	call	c_out
	xor	al,al
	call	c_out
	call	c_out
.f:	call	c_frame
	jc	.r
	cmp	al,0C4h
	jne	.f
	jcxz	.r
	call	c_deliver
	dec	byte [npoll]
	jnz	.l
.r:	ret
.push:	call	c_count
	cmp	ax,3
	jb	.r
	call	c_frame
	jc	.r
	cmp	al,96h			; inbound LINK_FRAME event
	jne	.pn
	jcxz	.pn
	call	c_deliver
.pn:	dec	byte [npoll]
	jnz	.push
	ret

c_stop:	mov	al,42h			; LINK_CLOSE
	call	c_out
	xor	al,al
	call	c_out
	call	c_out
	ret

; ---- the host's identity (CoGS Technical Reference, chapter 9) ----
; On Wi-Fi the card and this PC send with the same MAC, so a stock DHCP
; client is, to the router, the card itself: it gets the card's own address
; and then hears nothing. So, inside DHCP messages only, the PC has a MAC of
; its own (the same with bit 02h set in the first byte): in chaddr and in
; the client identifier, with the broadcast flag; put back in the replies.
; On both links the PC's address, seen in the ARP packets it sends, is
; reported with LINK_IP: the card then passes on only what is for it.

E_IP	equ	14			; offsets in the frame (20-byte IP header)
E_UDP	equ	34
E_BP	equ	42			; BOOTP: flags +10, chaddr +28,
E_OPT	equ	E_BP+240		; options +240, after the magic cookie

; before a frame goes out: AX:BX = frame, CX = length; may come back as a
; changed copy in buf
c_out_fix:
	push	es
	push	si
	push	di
	push	dx
	mov	es,ax
	cmp	cx,42
	jb	.x
	cmp	word [es:bx+12],0608h	; ARP
	jne	.ip
	mov	dx,[es:bx+28]		; the sender's address
	mov	si,[es:bx+30]
	mov	di,dx
	or	di,si
	jz	.x			; (0.0.0.0: a probe)
	cmp	dx,[my_ip]
	jne	.new
	cmp	si,[my_ip+2]
	je	.x
.new:	mov	[my_ip],dx
	mov	[my_ip+2],si
	call	c_setip
	jmp	.x
.ip:	cmp	byte [c_wifi],0
	je	.x
	cmp	cx,E_OPT+1
	jb	.x
	cmp	cx,BUFSZ-10
	ja	.x
	cmp	word [es:bx+12],0008h	; IP, 20-byte header, UDP to port 67
	jne	.x
	cmp	byte [es:bx+E_IP],45h
	jne	.x
	cmp	byte [es:bx+E_IP+9],17
	jne	.x
	cmp	word [es:bx+E_UDP+2],4300h
	jne	.x
	push	ds			; a copy in buf
	pop	es
	mov	di,buf
	mov	si,bx
	mov	dx,cx
	mov	ds,ax
	rep	movsb
	push	cs
	pop	ds
	mov	cx,dx
	or	byte [buf+E_BP+10],80h	; answer with a broadcast
	or	byte [buf+E_BP+28],02h	; chaddr
	mov	di,buf			; the end of the frame
	add	di,cx
	mov	si,buf+E_OPT		; the options
.o:	cmp	si,di
	jae	.sum			; (no end mark: leave them)
	mov	al,[si]
	inc	si
	test	al,al			; pad
	jz	.o
	cmp	al,0FFh
	je	.add
	mov	dl,[si]			; the option's length
	xor	dh,dh
	inc	si
	cmp	al,61			; a client identifier with the MAC
	jne	.sk
	cmp	dx,7
	jne	.sk
	cmp	byte [si],1
	jne	.sk
	or	byte [si+1],02h
	jmp	.sum
.sk:	add	si,dx
	jmp	.o
.add:	dec	si			; none: add it at the end mark
	mov	word [si],073Dh
	mov	byte [si+2],1
	mov	ax,[buf+E_BP+28]
	mov	[si+3],ax
	mov	ax,[buf+E_BP+30]
	mov	[si+5],ax
	mov	ax,[buf+E_BP+32]
	mov	[si+7],ax
	mov	byte [si+9],0FFh
	add	si,10			; longer than the frame was?
	sub	si,buf
	cmp	si,cx
	jbe	.sum
	mov	cx,si
	mov	ax,cx
	sub	ax,E_IP
	xchg	al,ah
	mov	[buf+E_IP+2],ax		; IP total length
	mov	ax,cx
	sub	ax,E_UDP
	xchg	al,ah
	mov	[buf+E_UDP+4],ax	; UDP length
.sum:	mov	word [buf+E_UDP+6],0	; no UDP checksum
	push	cx
	mov	word [buf+E_IP+10],0	; the IP header's checksum
	mov	si,buf+E_IP
	mov	cx,10
	xor	dx,dx
.c:	lodsw
	add	dx,ax
	adc	dx,0
	loop	.c
	not	dx
	mov	[buf+E_IP+10],dx
	pop	cx
	mov	ax,cs
	mov	bx,buf
.x:	pop	dx
	pop	di
	pop	si
	pop	es
	ret

; LINK_IP with my_ip (its reply, C3h, is skipped by the next c_poll)
c_setip:
	push	ax
	push	cx
	push	dx
	push	si
	mov	al,43h
	call	c_out
	mov	al,4
	call	c_out
	xor	al,al
	call	c_out
	mov	si,my_ip
	mov	cx,4
.b:	lodsb
	call	c_out
	loop	.b
	pop	si
	pop	dx
	pop	cx
	pop	ax
	ret

; a frame in buf, CX = length: DHCP answers get the real MAC back (those
; for the card's own client are dropped), then deliver
c_deliver:
	cmp	byte [c_wifi],0
	je	.go
	cmp	cx,E_OPT
	jb	.go
	cmp	word [buf+12],0008h
	jne	.go
	cmp	byte [buf+E_IP],45h
	jne	.go
	cmp	byte [buf+E_IP+9],17
	jne	.go
	cmp	word [buf+E_UDP+2],4400h ; to port 68
	jne	.go
	cmp	byte [buf+E_BP],2
	jne	.go
	mov	ax,[buf+E_BP+30]
	cmp	ax,[mac+2]
	jne	.go
	mov	ax,[buf+E_BP+32]
	cmp	ax,[mac+4]
	jne	.go
	mov	ax,[buf+E_BP+28]
	cmp	ax,[mac]
	je	.drop
	and	al,0FDh
	cmp	ax,[mac]
	jne	.go
	mov	[buf+E_BP+28],al
	mov	word [buf+E_UDP+6],0
.go:	jmp	deliver
.drop:	ret

c_wifi	db	0
	align	2
my_ip	dw	0,0

	align	2
buf	times BUFSZ db 0
	times 512 db 0
stack_top:
res_end:

; ======================== transient part =========================

init:	mov	dx,m_banner
	call	puts
	call	parse
	jc	usage
	; already a packet driver on this vector?
	mov	al,[pkt_int]
	mov	ah,35h
	int	21h
	mov	[old_pkt],bx
	mov	[old_pkt+2],es
	lea	di,[bx+3]
	mov	si,pkt_entry+3
	mov	cx,8
	repe	cmpsb
	jne	.free
	mov	dx,m_inuse
	jmp	fail
.free:	push	cs
	pop	es
	; ETHER bridge
	mov	dx,P_CMD
	in	al,dx
	cmp	al,1
	jb	.nob
	cmp	al,7
	jbe	.slot
.nob:	mov	dx,m_noslotio
	jmp	fail
.slot:	mov	[slot],al
	add	al,'0'
	mov	[m_slot_n],al
	; CoGS?
	mov	dx,C_ID
	xor	al,al
	out	dx,al
	in	al,dx
	cmp	al,0A2h
	jne	.w5100
	mov	dx,C_VER
	in	al,dx
	test	al,al
	jz	.w5100
	mov	dx,C_STAT
	in	al,dx
	cmp	al,0FFh
	je	.w5100
	call	hold
	call	c_init
	call	unhold
	jc	fail
	mov	word [hw_send],c_send
	mov	word [hw_poll],c_poll
	mov	word [hw_stop],c_stop
	mov	dx,m_cogs
	cmp	byte [c_pollm],0
	jne	.hook
	mov	dx,m_cogs2
	jmp	.hook
.w5100:	call	w_init
	jc	fail
	mov	word [hw_send],w_send
	mov	word [hw_poll],w_poll
	mov	word [hw_stop],w_stop
	mov	dx,m_uth
.hook:	push	dx
	mov	ax,3508h
	int	21h
	mov	[old08],bx
	mov	[old08+2],es
	mov	ax,2508h
	mov	dx,int08
	int	21h
	mov	al,[pkt_int]
	mov	ah,25h
	mov	dx,pkt_entry
	int	21h
	; report
	mov	dx,m_ok
	call	puts
	mov	al,[pkt_int]
	call	hex8
	mov	dx,m_slot
	call	puts
	mov	dl,[slot]
	add	dl,'0'
	mov	ah,2
	int	21h
	pop	dx
	push	dx
	call	puts
	pop	dx
	cmp	dx,m_uth
	je	.nl
	mov	dx,m_wifi
	cmp	byte [c_wifi],0
	jne	.lk
	mov	dx,m_wired
.lk:	call	puts
.nl:	mov	dx,m_mac
	call	puts
	mov	si,mac
	mov	cx,6
.m:	lodsb
	push	cx
	call	hex8
	pop	cx
	cmp	cx,1
	je	.mn
	mov	dl,':'
	mov	ah,2
	int	21h
.mn:	loop	.m
	mov	dx,m_crlf
	call	puts
	; free the environment, stay resident
	mov	es,[2Ch]
	mov	ah,49h
	int	21h
	mov	dx,(res_end - $$ + 100h + 15) / 16
	mov	ax,3100h
	int	21h

usage:	mov	dx,m_usage
	call	puts
	mov	ax,4C01h
	int	21h

fail:	call	puts
	mov	ax,4C02h
	int	21h

; W5100 bring-up -> CF + DX = message on error
w_init:	mov	dl,[slot]
	cmp	byte [mac_set],0
	jne	.ms
	mov	[mac+5],dl
.ms:	mov	dx,W_MR
	mov	al,80h			; reset
	out	dx,al
	mov	cx,100
.d:	in	al,dx
	test	al,80h
	jz	.rd
	loop	.d
.rd:	mov	al,03h			; auto-increment, indirect
	out	dx,al
	in	al,dx
	cmp	al,03h
	jne	.none
	mov	bx,0009h		; SHAR
	call	w_addr
	inc	dx
	mov	si,mac
	mov	cx,6
.sh:	lodsb
	out	dx,al
	loop	.sh
	mov	bx,001Ah		; RMSR, TMSR: 8 KB to socket 0
	mov	al,03h
	call	w_wr8
	mov	bx,001Bh
	mov	al,03h
	call	w_wr8
	call	w_open
	cmp	al,42h
	jne	.nomr
	clc
	ret
.none:	mov	dx,m_nocard
	stc
	ret
.nomr:	mov	dx,m_nomacraw
	stc
	ret

; CoGS bring-up -> CF + DX = message on error
c_init:	mov	dx,C_SYNC		; the card's microcontroller works on its
	in	al,dx			; own: wait until the flush is done
	mov	[c_sync],al		; (SYNC moves), or the next bytes are
	mov	dx,C_CTL		; flushed too
	mov	al,08h			; flush host->card, reset parser
	out	dx,al
	mov	word [tmo],20000
.sw:	mov	dx,C_SYNC
	in	al,dx
	cmp	al,[c_sync]
	jne	.sd
	dec	word [tmo]
	jnz	.sw
.sd:	mov	dx,C_CTL
	mov	al,04h			; flush card->host
	out	dx,al
	mov	cx,200			; a moment for that flush as well
.sp:	mov	dx,C_STAT
	in	al,dx
	loop	.sp
	mov	byte [opens],5
.open:	mov	al,80h			; bridge, poll mode
	call	c_open
	jc	.dead
	test	al,al
	jnz	.plain
	mov	byte [c_pollm],1
	jmp	.info
.plain:	cmp	al,15			; BUSY: no free queue yet, again
	jne	.old
	dec	byte [opens]
	jnz	.open
.old:	xor	al,al			; older firmware: bridge, events
	call	c_open
	jc	.dead
	test	al,al
	jnz	.refused
.info:	mov	al,08h			; NETINFO, after the open: the MAC to
	call	c_out			; send with depends on the link in use
	xor	al,al
	call	c_out
	call	c_out
	mov	byte [tries],20
.ni:	call	c_frame
	jc	.dead
	cmp	al,88h
	je	.nig
	dec	byte [tries]
	jnz	.ni
	jmp	.dead
.nig:	cmp	word [buf+21],0A206h	; 06:A2:... = the wired port, where the
	je	.wire			; PC has a MAC of its own
	mov	byte [c_wifi],1
.wire:	cmp	byte [mac_set],0
	jne	.ok
	mov	si,buf+21
	mov	di,mac
	mov	cx,6
	rep	movsb
.ok:	clc
	ret
.dead:	mov	dx,m_cogsdead
	stc
	ret
.refused:
	mov	dx,m_cogsref
	stc
	ret

; LINK_OPEN with mode AL -> AL = result, CF on timeout
c_open:	push	ax
	mov	al,40h
	call	c_out
	mov	al,1
	call	c_out
	xor	al,al
	call	c_out
	pop	ax
	call	c_out
	mov	byte [tries],20
.f:	call	c_frame
	jc	.r
	cmp	al,0C0h
	je	.g
	dec	byte [tries]
	jnz	.f
	stc
	ret
.g:	mov	al,[buf]
	clc
.r:	ret

; command line: [int] [/M:xx:xx:xx:xx:xx:xx]
parse:	mov	si,81h
.next:	lodsb
	cmp	al,' '
	je	.next
	cmp	al,9
	je	.next
	cmp	al,13
	je	.end
	cmp	al,'/'
	je	.opt
	cmp	al,'-'
	je	.opt
	dec	si
	cmp	word [si],'0x'
	je	.hx
	cmp	word [si],'0X'
	jne	.hn
.hx:	add	si,2
.hn:	call	gethex
	jc	.bad
	cmp	ax,60h
	jb	.bad
	cmp	ax,80h
	ja	.bad
	mov	[pkt_int],al
	jmp	.next
.opt:	lodsb
	and	al,0DFh
	cmp	al,'M'
	jne	.bad
	lodsb
	cmp	al,':'
	jne	.bad
	mov	di,mac
	mov	cx,6
.mb:	call	gethex
	jc	.bad
	cmp	ax,0FFh
	ja	.bad
	mov	[di],al
	inc	di
	dec	cx
	jz	.md
	lodsb
	cmp	al,':'
	je	.mb
	cmp	al,'-'
	je	.mb
	jmp	.bad
.md:	mov	byte [mac_set],1
	jmp	.next
.end:	clc
	ret
.bad:	stc
	ret

; hex number at SI -> AX, CF if none
gethex:	xor	ax,ax
	xor	bx,bx
	mov	dx,0
.l:	mov	bl,[si]
	cmp	bl,'0'
	jb	.e
	cmp	bl,'9'
	jbe	.dig
	and	bl,0DFh
	cmp	bl,'A'
	jb	.e
	cmp	bl,'F'
	ja	.e
	sub	bl,7
.dig:	sub	bl,'0'
	shl	ax,4
	or	al,bl
	inc	si
	inc	dx
	jmp	.l
.e:	cmp	dx,1
	ret

puts:	mov	ah,9
	int	21h
	ret

hex8:	push	ax
	shr	al,4
	call	.d
	pop	ax
	and	al,0Fh
.d:	add	al,'0'
	cmp	al,'9'
	jbe	.o
	add	al,7
.o:	mov	dl,al
	mov	ah,2
	int	21h
	ret

slot	db	0
mac_set	db	0
tries	db	0
opens	db	0
c_sync	db	0

m_banner db 'PCTPKT 1.2 - packet driver for the PC Transporter (Uthernet II / CoGS)',13,10
	db	'(C) 2026 Michele Di Paola - MIT License - github.com/Micheledipaola/pct-tools',13,10,'$'
m_usage	db	'Usage: PCTPKT [0x60..0x80] [/M:xx:xx:xx:xx:xx:xx]',13,10,'$'
m_inuse	db	'A packet driver is already loaded at that interrupt.',13,10,'$'
m_noslotio db 'The Ether bridge is not active.',13,10
	db	'Under GS Transporter: put ETHER and the network card slot in',13,10
	db	'GST.CONFIG (for example ETHER 4), then start GS Transporter again.',13,10
	db	'Under AEPC: Control Panel, Configure Drivers, Load Device Driver,',13,10
	db	'ETHER, give the slot of the network card, then Save Configuration.',13,10,'$'
m_nocard db	'No Uthernet II or CoGS card answers in slot '
m_slot_n db	'0.',13,10,'$'
m_nomacraw db	'The W5100 refused to open a MACRAW socket.',13,10,'$'
m_cogsdead db	'The CoGS card does not answer.',13,10,'$'
m_cogsref db	'The CoGS card refused LINK_OPEN (link layer busy?).',13,10,'$'
m_ok	db	'Packet driver loaded at INT 0x$'
m_slot	db	', card in slot $'
m_uth	db	': Uthernet II (W5100)',13,10,'$'
m_cogs	db	': CoGS, poll mode$'
m_cogs2	db	': CoGS$'
m_wifi	db	', Wi-Fi',13,10,'$'
m_wired	db	', wired',13,10,'$'
m_mac	db	'MAC address $'
m_crlf	db	13,10,'$'
