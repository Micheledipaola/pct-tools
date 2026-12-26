; PRODRIVE.COM - a DOS drive letter for a ProDOS directory, on the
; Applied Engineering PC Transporter.
;
;   PRODRIVE /VOLUME/DIR [E:]
;
; An MS-DOS network redirector (INT 2Fh, AH=11h). It asks the card's 6502
; driver (AEPC.SYSTEM) for ProDOS files through the same mailbox as the
; card's TRANSFER.EXE and PCTQUIT.COM: a command block in PC memory whose
; linear address goes to ports 2Ah (low), 29h (middle) and 28h (high, with
; bit 7 set); the driver clears port 28h when it is done and leaves the
; ProDOS error code in the block's first byte. The commands are ProDOS MLI
; calls: C0 CREATE, C1 DESTROY, C4 GET_FILE_INFO, C8 OPEN, CA READ,
; CB WRITE, CC CLOSE. The driver keeps one ProDOS file open at a time and
; has no SET_MARK, RENAME or directory CREATE, so:
;   - files are read and written in order (a backwards seek re-opens and
;     skips forward); writing is possible only at the end of a file;
;   - REN and MD are refused ("access denied").
;
; MS-DOS 4.0 or later (the SDA and CDS layouts of DOS 4+).
;
; Build: nasm -f bin -o PRODRIVE.COM PRODRIVE.ASM
; MIT License. (C) 2026 Michele Di Paola and contributors.

	cpu	8086
	org	100h

	jmp	install

; --------------------------------------------------------------------------
; Resident data
; --------------------------------------------------------------------------

NFILES		equ	8		; DOS files open on the drive at once
NSEARCH		equ	4		; FINDFIRST/FINDNEXT contexts
PATHLEN		equ	80

old2f		dd	0
sda		dd	0		; DOS swappable data area
drive		db	4		; 0 = A:
rootlen		dw	0		; length of the root path in root[]
root		times PATHLEN db 0	; e.g. /HARD1/SHARE (no trailing /)
volname		times 20 db 0		; /HARD1, for the free space
blk_lin		db	0, 0, 0		; linear address of blk: lo, mid, hi
dir_lin		db	0, 0, 0		; ... of dirbuf
scr_lin		db	0, 0, 0		; ... of scratch
xbuf_lin	db	0, 0, 0		; ... of xbuf

; registers of the call
r_ax		dw	0
r_bx		dw	0
r_cx		dw	0
r_dx		dw	0
r_si		dw	0
r_di		dw	0
r_bp		dw	0
r_ds		dw	0
r_es		dw	0
r_ss		dw	0
r_sp		dw	0
r_cf		db	0		; 1: return with CF set
stkword		dw	0		; the word DOS pushed before INT 2Fh
func		db	0
pctgs		db	0		; 1: PCT.GS answers (more commands)

; the ProDOS file the driver has open (one at a time)
ao_idx		db	0FFh		; files[] index, FEh = a directory, FFh none
ao_pos		dw	0, 0		; its position, as DOS counts it
ao_xlat		db	0		; 1: a ProDOS text file (CR <-> CR LF)
ao_lf		db	0		; text: a LF owed after a CR
ao_lastcr	db	0		; text, writing: the last byte was a CR
xb_cnt		dw	0		; text, reading: raw bytes left in xbuf
xb_ptr		dw	0
xr_store	db	0		; xread: 1 store, 0 skip

; open files: used, size, text, ProDOS path
files:
%rep NFILES
		db	0				; used
		dw	0, 0				; size (as DOS sees it)
		db	0				; 1: ProDOS text file
		times PATHLEN db 0			; ProDOS path
%endrep
FSIZE		equ	1 + 4 + 1 + PATHLEN

; search contexts: stamp (0 = free), ProDOS path of the directory, the
; entry number left in the caller's search block, and how many entries before
; it went away since (GS Transporter's folders have no holes: see srch_fix)
srchs:
%rep NSEARCH
		dw	0
		times PATHLEN db 0
		dw	0, 0
%endrep
SLAST		equ	2 + PATHLEN
SADJ		equ	SLAST + 2
SSIZE		equ	SADJ + 2
srch_stamp	dw	0
sf_idx		dw	0		; srch_fix: the entry's number
sf_old		dw	0		; srch_new: the number it had, 0FFFFh none

; scratch
ppath		times PATHLEN+16 db 0	; ProDOS path being built
dpath		times 130 db 0		; copy of the SDA's fn1 ("E:\DIR\FILE")
fcbname		times 11 db 0		; 8.3 name of a directory entry (FCB form)
comp		times 11 db 0		; a path component, FCB form
pdname		times 16 db 0		; a ProDOS name made from a DOS name
; the directory entry found by lookup / scan
e_storage	db	0		; storage type (high nibble of +0)
e_type		db	0
e_eof		dw	0, 0
e_cdate		dw	0
e_ctime		dw	0
e_access	db	0
e_mdate		dw	0
e_mtime		dw	0
e_name		times 16 db 0		; ProDOS name, zero-terminated
e_index		dw	0		; entry number in its directory
E_SIZE		equ	$ - e_storage
e_save		times E_SIZE db 0
dosdate		dw	0
dostime		dw	0
scan_idx	dw	0		; entry number reached by scan
scan_left	dw	0		; entries left in the current block
scan_ptr	dw	0		; offset of the next entry in dirbuf
want_idx	dw	0		; scan: first entry number to consider
tmpl		times 11 db 0		; FINDFIRST template / DELETE pattern
srch_attr	db	0

blk		times 300 db 0		; the mailbox command block
dirbuf		times 512 db 0
scratch		times 512 db 0
xbuf		times 512 db 0

; --------------------------------------------------------------------------
; INT 2Fh
; --------------------------------------------------------------------------

int2f:
	cmp	ah, 11h
	je	.maybe
.chain:
	jmp	far [cs:old2f]
.maybe:
	cmp	al, 2Eh
	ja	.chain
	cmp	al, 0
	je	.chain
	push	bx
	mov	bl, al
	xor	bh, bh
	cmp	byte [cs:bx+handled], 0
	pop	bx
	je	.chain
	; is it for our drive?
	push	ax
	push	bx
	push	ds
	push	si
	cmp	al, 06h
	jb	.bypath
	cmp	al, 0Bh
	jbe	.bysft
	cmp	al, 21h
	je	.bysft
	cmp	al, 0Ch
	je	.bycds
	cmp	al, 1Ch
	je	.bysdb
.bypath:			; 01 03 05 0E 0F 11 13 16 17 1B 2E: SDA fn1
	lds	si, [cs:sda]
	mov	al, [si+9Eh]
	and	al, 1Fh			; 'E' or 'e' -> 5
	dec	al
	jmp	short .check
.bysft:
	mov	ax, [es:di+5]		; device info word
	test	ax, 8000h
	jz	.notours
	and	al, 3Fh
	jmp	short .check
.bycds:
	mov	al, [es:di]
	and	al, 1Fh
	dec	al
	jmp	short .check
.bysdb:
	mov	al, [es:di]		; the search block in the DTA
	test	al, 80h
	jz	.notours
	and	al, 1Fh
.check:
	cmp	al, [cs:drive]
	jne	.notours
	pop	si
	pop	ds
	pop	bx
	pop	ax
	jmp	short ours
.notours:
	pop	si
	pop	ds
	pop	bx
	pop	ax
	jmp	short .chain

ours:
	mov	[cs:r_ds], ds
	push	cs
	pop	ds
	mov	[r_ax], ax
	mov	[r_bx], bx
	mov	[r_cx], cx
	mov	[r_dx], dx
	mov	[r_si], si
	mov	[r_di], di
	mov	[r_bp], bp
	mov	[r_es], es
	mov	[r_ss], ss
	mov	[r_sp], sp
	mov	[func], al
	mov	bp, sp
	mov	ax, [ss:bp+6]		; above IP, CS, FLAGS
	mov	[stkword], ax
	cli
	push	cs
	pop	ss
	mov	sp, stacktop
	sti
	cld
	push	cs
	pop	es
	mov	byte [r_cf], 0
	mov	word [r_ax], 0
	mov	bl, [func]
	xor	bh, bh
	shl	bx, 1
	call	[bx+jumptab]
	cli
	mov	ss, [r_ss]
	mov	sp, [r_sp]
	sti
	mov	bp, sp
	and	word [ss:bp+4], 0FFFEh	; caller's FLAGS: CF
	cmp	byte [r_cf], 0
	je	.nocf
	or	word [ss:bp+4], 1
.nocf:
	mov	ax, [r_ax]
	mov	bx, [r_bx]
	mov	cx, [r_cx]
	mov	dx, [r_dx]
	mov	si, [r_si]
	mov	di, [r_di]
	mov	bp, [r_bp]
	mov	es, [r_es]
	mov	ds, [r_ds]
	iret

handled:	; 2Fh subfunctions we answer
	db	0, 1, 0, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1	; 00-0F
	db	0, 1, 0, 1, 0, 0, 1, 1, 0, 0, 0, 1, 1, 0, 0, 0	; 10-1F
	db	0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1	; 20-2E

jumptab:
	dw	f_none, f_rmdir, f_none, f_mkdir, f_none, f_chdir, f_close
	dw	f_commit, f_read, f_write, f_ok, f_ok, f_space, f_none
	dw	f_ok, f_getattr, f_none, f_rename, f_none, f_delete, f_none
	dw	f_none, f_open, f_create, f_none, f_none, f_none, f_ffirst
	dw	f_fnext, f_none, f_none, f_none, f_none, f_seekend
	times 0Ch dw f_none
	dw	f_spopen

; --------------------------------------------------------------------------
; Results
; --------------------------------------------------------------------------

f_none:
f_ok:
	ret
f_denied:
	mov	ax, 5
fail:				; AX = DOS error
	mov	[r_ax], ax
	mov	byte [r_cf], 1
	ret

; --------------------------------------------------------------------------
; The card's mailbox
; --------------------------------------------------------------------------

; Send blk to the driver, wait for it. AL = the ProDOS error (0 = done).
aecall:
	mov	al, [blk_lin]
	out	2Ah, al
	mov	al, [blk_lin+1]
	out	29h, al
	mov	al, [blk_lin+2]
	or	al, 80h
	out	28h, al
.wait:
	in	al, 28h
	test	al, 80h
	jnz	.wait
	mov	al, [blk]
	ret

; Copy the zero-terminated ProDOS path at SI into blk+DI. DI past the 0.
putpath:
.l:	lodsb
	mov	[blk+di], al
	inc	di
	or	al, al
	jnz	.l
	ret

; Close the driver's file, if any.
ae_close:
	mov	word [xb_cnt], 0
	mov	byte [ao_lf], 0
	mov	byte [ao_lastcr], 0
	cmp	byte [ao_idx], 0FFh
	je	.done
	mov	byte [blk], 0CCh
	call	aecall
	mov	byte [ao_idx], 0FFh
.done:	ret

; Open the ProDOS path at SI. AL = error.
ae_open:
	push	si
	call	ae_close
	pop	si
	mov	byte [blk], 0C8h
	mov	di, 1
	call	putpath
	call	aecall
	or	al, al
	jnz	.err
	mov	word [ao_pos], 0
	mov	word [ao_pos+2], 0
	ret
.err:	mov	byte [ao_idx], 0FFh
	ret

; READ (AH = CAh) or WRITE (AH = CBh) CX bytes at the 24-bit linear
; address in BL:DX (BL high). Returns AX = bytes moved, CF on error (AL).
ae_rw:
	mov	[blk], ah
	mov	byte [blk+1], 0
	mov	[blk+2], ch
	mov	[blk+3], cl
	mov	[blk+4], bl
	mov	[blk+5], dh
	mov	[blk+6], dl
	mov	word [blk+7], 0
	mov	byte [blk+9], 0
	call	aecall
	or	al, al
	jz	.ok
	cmp	al, 4Ch			; end of file
	jne	.err
.ok:	mov	ah, [blk+8]		; transferred: hi, mid, lo
	mov	al, [blk+9]
	clc
	ret
.err:	stc
	ret

; Linear address of ES:SI in BL:DX
lin:
	mov	ax, es
	mov	dx, ax
	mov	cl, 4
	shl	dx, cl
	mov	bl, ah
	shr	bl, cl
	add	dx, si
	adc	bl, 0
	ret

; --------------------------------------------------------------------------
; Directories
; --------------------------------------------------------------------------

; Open the directory whose ProDOS path is at SI for scanning.
dir_open:
	call	ae_open
	or	al, al
	jnz	.err
	mov	byte [ao_idx], 0FEh
	mov	word [scan_idx], 0
	mov	word [scan_left], 0
	clc
	ret
.err:	stc
	ret

; Next entry of the open directory into e_*. CF at the end.
; e_index = its number (the volume/subdirectory header is never returned).
dir_next:
.again:
	cmp	word [scan_left], 0
	jne	.have
	; read the next 512-byte block
	mov	ah, 0CAh
	mov	cx, 512
	mov	bl, [dir_lin+2]
	mov	dh, [dir_lin+1]
	mov	dl, [dir_lin]
	call	ae_rw
	jc	.end
	cmp	ax, 512
	jne	.end
	mov	word [scan_ptr], dirbuf + 4
	mov	word [scan_left], 13
.have:
	mov	si, [scan_ptr]
	add	word [scan_ptr], 39
	dec	word [scan_left]
	mov	ax, [scan_idx]
	inc	word [scan_idx]
	mov	[e_index], ax
	mov	al, [si]
	mov	ah, al
	and	ah, 0Fh			; name length
	mov	cl, 4
	shr	al, cl
	jz	.again			; deleted entry
	cmp	al, 0Eh
	jae	.again			; a directory header
	mov	[e_storage], al
	mov	cl, ah
	xor	ch, ch
	push	si
	inc	si
	mov	di, e_name
	rep	movsb
	xor	al, al
	stosb
	pop	si
	mov	al, [si+16]
	mov	[e_type], al
	mov	ax, [si+21]
	mov	[e_eof], ax
	mov	al, [si+23]
	xor	ah, ah
	mov	[e_eof+2], ax
	mov	ax, [si+24]
	mov	[e_cdate], ax
	mov	ax, [si+26]
	mov	[e_ctime], ax
	mov	al, [si+30]
	mov	[e_access], al
	mov	ax, [si+33]
	mov	[e_mdate], ax
	mov	ax, [si+35]
	mov	[e_mtime], ax
	clc
	ret
.end:
	call	ae_close
	stc
	ret

; ProDOS name in e_name -> 8.3 FCB form in fcbname. "LONGNAME.SYSTEM" ->
; "LONGNAMESYS", inner dots become '_' ("A.B.C" -> "A_B     C  ").
make83:
	mov	di, fcbname
	mov	cx, 11
	mov	al, ' '
	rep	stosb
	; find the last dot
	mov	si, e_name
	xor	bx, bx			; offset of the last dot + 1 (0: none)
.f:	lodsb
	or	al, al
	jz	.found
	cmp	al, '.'
	jne	.f
	mov	bx, si
	jmp	short .f
.found:
	mov	si, e_name
	mov	di, fcbname
	mov	cx, 8
.b:	lodsb
	or	al, al
	jz	.ext
	cmp	bx, 0
	je	.bput
	cmp	si, bx			; reached the last dot
	je	.ext
	cmp	al, '.'
	jne	.bput
	mov	al, '_'
.bput:	jcxz	.b
	stosb
	dec	cx
	jmp	short .b
.ext:
	or	bx, bx
	jz	.done
	mov	si, bx
	mov	di, fcbname + 8
	mov	cx, 3
.e:	lodsb
	or	al, al
	jz	.done
	stosb
	loop	.e
.done:	ret

; Does fcbname match the FCB pattern at SI ('?' = any)? ZF = yes.
match:
	mov	di, fcbname
	mov	cx, 11
.l:	lodsb
	cmp	al, '?'
	je	.n
	cmp	al, [di]
	jne	.no
.n:	inc	di
	loop	.l
	xor	al, al			; ZF
	ret
.no:	or	cx, cx			; cx > 0: NZ
	ret

; Scan the directory at SI for the entry whose 8.3 name is comp.
; CF = not found. Leaves the directory closed.
find_in:
	call	dir_open
	jc	.nf
.l:	call	dir_next
	jc	.nf
	call	make83
	mov	si, comp
	call	match
	jne	.l
	call	ae_close
	clc
	ret
.nf:	stc
	ret

; --------------------------------------------------------------------------
; Searches under way, when their directory changes
; --------------------------------------------------------------------------
; Under GS Transporter an entry's number is its place in the folder: when a
; file goes, those after it move up by one, and DEL *.TXT (find, delete, find
; the next) would jump over every other file. A new one moves them down.
; AEPC shows ProDOS's own directory blocks, where a deleted entry leaves its
; place empty: nothing to do there.

; Entry AX of the directory at SI is gone (DX = 1) or new (DX = -1).
; Keeps SI.
srch_fix:
	mov	[sf_idx], ax
	mov	bx, srchs
	mov	cx, NSEARCH
.l:	call	srch_same
	jne	.n
	mov	ax, [bx+SLAST]
	sub	ax, [bx+SADJ]		; the next entry it will look at
	cmp	[sf_idx], ax
	jae	.n
	add	[bx+SADJ], dx
.n:	add	bx, SSIZE
	loop	.l
	ret

; Is the context at BX in use, for the directory at SI? ZF = yes
srch_same:
	cmp	word [bx], 0
	je	.no
	push	si
	lea	di, [bx+2]
.c:	lodsb
	cmp	al, [di]
	jne	.r
	inc	di
	or	al, al
	jnz	.c
.r:	pop	si
	ret
.no:	or	bx, bx			; NZ
	ret

; Cut ppath before its last name: BX = the '/' made a 0
cut_ppath:
	mov	si, ppath
cut_si:					; (the path at SI)
.f:	lodsb
	cmp	al, '/'
	jne	.n
	lea	bx, [si-1]
.n:	or	al, al
	jnz	.f
	mov	byte [bx], 0
	ret

; The entry at ppath, number e_index, has been destroyed.
srch_gone:
	cmp	byte [pctgs], 0
	je	.r
	call	cut_ppath
	push	bx
	mov	si, ppath
	mov	ax, [e_index]
	mov	dx, 1
	call	srch_fix
	pop	bx
	mov	byte [bx], '/'
.r:	ret

; The entry at ppath (comp = its name) has just been made; [sf_old] = the
; number it had in that directory before. Its new number takes a scan, done
; only when a search is under way there. Keeps e_*.
srch_new:
	cmp	byte [pctgs], 0
	je	.r
	call	cut_ppath
	push	bx
	mov	si, ppath
	mov	bx, srchs
	mov	cx, NSEARCH
.l:	call	srch_same
	je	.live
	add	bx, SSIZE
	loop	.l
	jmp	short .out
.live:	mov	si, e_storage
	mov	di, e_save
	mov	cx, E_SIZE
	rep	movsb
	mov	si, ppath
	call	find_in
	mov	ax, 0FFFFh		; not found: beyond every search
	jc	.nf
	mov	ax, [e_index]
.nf:	cmp	ax, [sf_old]
	je	.same			; in its old place
	push	ax
	mov	si, ppath
	mov	ax, [sf_old]
	mov	dx, 1
	call	srch_fix
	pop	ax
	mov	dx, -1
	call	srch_fix
.same:	mov	si, e_save
	mov	di, e_storage
	mov	cx, E_SIZE
	rep	movsb
.out:	pop	bx
	mov	byte [bx], '/'
.r:	ret

; ProDOS date/time of e_mdate/e_mtime -> dosdate/dostime
cvt_date:
	mov	ax, [e_mdate]
	or	ax, ax
	jnz	.has
	mov	ax, [e_cdate]
	mov	bx, [e_ctime]
	mov	[e_mtime], bx
.has:	mov	bx, ax
	and	bx, 01FFh		; month, day
	mov	cl, 9
	shr	ax, cl			; year 0-99
	cmp	ax, 40
	jae	.y19
	add	ax, 20			; 2000-2039 -> 20-59
	jmp	short .y
.y19:	sub	ax, 80			; 1980-1999 -> 0-19
	jnc	.y
	xor	ax, ax
.y:	shl	ax, cl
	or	ax, bx
	mov	[dosdate], ax
	mov	ax, [e_mtime]		; lo = minute, hi = hour
	mov	bl, al
	xor	bh, bh
	mov	cl, 5
	shl	bx, cl
	mov	al, ah
	xor	ah, ah
	mov	cl, 11
	shl	ax, cl
	or	ax, bx
	mov	[dostime], ax
	ret

; DOS attribute of the entry in e_* -> AL
dos_attr:
	mov	al, 20h			; archive
	cmp	byte [e_type], 0Fh
	jne	.f
	mov	al, 10h
.f:	test	byte [e_access], 2	; write enabled?
	jnz	.w
	or	al, 1
.w:	ret

; --------------------------------------------------------------------------
; Paths
; --------------------------------------------------------------------------

; The DOS path component at SI (ends at '\' or 0) -> comp (FCB form).
; SI past the '\' (or on the 0).
get_comp:
	mov	di, comp
	mov	cx, 11
	mov	al, ' '
	rep	stosb
	mov	di, comp
	mov	cx, 8
.b:	lodsb
	cmp	al, '.'
	je	.dot
	cmp	al, '\'
	je	.end
	or	al, al
	jz	.end0
	jcxz	.b
	stosb
	dec	cx
	jmp	short .b
.dot:	mov	di, comp + 8
	mov	cx, 3
.e:	lodsb
	cmp	al, '\'
	je	.end
	or	al, al
	jz	.end0
	jcxz	.e
	stosb
	dec	cx
	jmp	short .e
.end0:	dec	si
.end:	ret

; SDA fn1 -> dpath
copy_fn1:
	push	ds
	lds	si, [sda]
	add	si, 9Eh
	mov	di, dpath
	mov	cx, 128
	rep	movsb
	pop	ds
	mov	byte [dpath+128], 0
	ret

; Append '/' and the ProDOS name in e_name to ppath.
append_ename:
	mov	si, e_name
append_si:
	mov	di, ppath
	xor	al, al
	mov	cx, PATHLEN
	repne	scasb
	dec	di
	mov	al, '/'
	stosb
.l:	lodsb
	stosb
	or	al, al
	jnz	.l
	ret

; A ProDOS name for the 8.3 name in comp -> pdname ("READ ME.TXT" style
; characters ProDOS doesn't take become '.', a leading digit gets an 'X').
make_pdname:
	mov	di, pdname
	mov	si, comp
	mov	al, [si]
	cmp	al, 'A'
	jb	.x
	cmp	al, 'Z'
	jbe	.go
.x:	mov	al, 'X'
	stosb
.go:	mov	cx, 8
.b:	lodsb
	cmp	al, ' '
	je	.bend
	call	pdchar
	stosb
	loop	.b
	jmp	short .ext
.bend:	dec	cx
	add	si, cx
.ext:	cmp	byte [comp+8], ' '
	je	.done
	mov	al, '.'
	stosb
	mov	si, comp + 8
	mov	cx, 3
.e:	lodsb
	cmp	al, ' '
	je	.done
	call	pdchar
	stosb
	loop	.e
.done:	xor	al, al
	stosb
	ret
pdchar:
	cmp	al, '0'
	jb	.dot
	cmp	al, '9'
	jbe	.ok
	cmp	al, 'A'
	jb	.dot
	cmp	al, 'Z'
	jbe	.ok
.dot:	mov	al, '.'
.ok:	ret

; Resolve the DOS path in dpath ("E:\DIR\FILE.TXT").
; ppath = ProDOS path of the last component, e_* its entry.
; CF clear: found. CF set: AL = 0 the last component is missing (ppath =
; its directory, comp = its name), AL = 3 a directory on the way is missing.
; DX = 1 for the root itself.
resolve:
	mov	si, root
	mov	di, ppath
	mov	cx, PATHLEN
	rep	movsb
	mov	si, dpath + 3		; past "E:\"
	xor	dx, dx
	cmp	byte [si], 0
	jne	.next
	mov	byte [e_type], 0Fh
	mov	byte [e_access], 0C3h
	mov	word [e_eof], 0
	mov	word [e_eof+2], 0
	mov	word [e_mdate], 0
	mov	word [e_cdate], 0
	mov	word [e_ctime], 0
	mov	dx, 1
	clc
	ret
.next:
	call	get_comp
	push	si
	mov	si, ppath
	call	find_in
	pop	si
	jc	.missing
	push	si
	call	append_ename
	pop	si
	cmp	byte [si], 0
	je	.found
	cmp	byte [e_type], 0Fh
	je	.next
	jmp	short .nodir
.found:
	xor	dx, dx
	clc
	ret
.missing:
	cmp	byte [si], 0
	jne	.nodir
	xor	al, al
	stc
	ret
.nodir:
	mov	al, 3
	stc
	ret

; --------------------------------------------------------------------------
; Open files
; --------------------------------------------------------------------------

; BX = files[] entry of index AL
fptr:
	push	ax
	push	dx
	xor	ah, ah
	mov	bx, FSIZE
	mul	bx
	mov	bx, ax
	add	bx, files
	pop	dx
	pop	ax
	ret

; Put the driver's mark of file AL at DOS position DX:CX (its path in
; files[]). With [sk_write] set, the position is the file's end: a re-open
; then runs to the ProDOS end of file. CF on error.
seek_to:
	cmp	byte [pctgs], 0
	je	.old
	; PCT.GS: open the file if it is not, then SET_MARK (binary files)
	mov	[.idx], al
	mov	[.lo], cx
	mov	[.hi], dx
	cmp	al, [ao_idx]
	je	.isopen
	call	fptr
	lea	si, [bx+6]
	push	bx
	call	ae_open
	pop	bx
	or	al, al
	jnz	.err
	mov	al, [.idx]
	mov	[ao_idx], al
	mov	al, [bx+5]
	mov	[ao_xlat], al
.isopen:
	mov	al, [.idx]
	mov	cx, [.lo]
	mov	dx, [.hi]
	cmp	byte [ao_xlat], 0
	jne	.old			; text: the sequential way
	cmp	dx, [ao_pos+2]
	jne	.mark
	cmp	cx, [ao_pos]
	je	.done
.mark:	mov	byte [blk], 0CEh
	mov	[blk+1], dl
	mov	[blk+2], ch
	mov	[blk+3], cl
	call	aecall
	or	al, al
	jnz	.err
	mov	[ao_pos], cx
	mov	[ao_pos+2], dx
	jmp	.done
.old:
	mov	[.idx], al
	mov	[.lo], cx
	mov	[.hi], dx
	cmp	al, [ao_idx]
	jne	.reopen
	cmp	dx, [ao_pos+2]
	ja	.skip
	jb	.reopen
	cmp	cx, [ao_pos]
	je	.done
	jae	.skip
.reopen:
	call	fptr
	lea	si, [bx+6]
	push	bx
	call	ae_open
	pop	bx
	or	al, al
	jnz	.err
	mov	al, [.idx]
	mov	[ao_idx], al
	mov	al, [bx+5]
	mov	[ao_xlat], al
	cmp	byte [sk_write], 0
	je	.skip
	; to the end: raw reads until nothing is left
.toend:	mov	ah, 0CAh
	mov	cx, 512
	mov	bl, [scr_lin+2]
	mov	dh, [scr_lin+1]
	mov	dl, [scr_lin]
	call	ae_rw
	jc	.err
	or	ax, ax
	jnz	.toend
	mov	ax, [.lo]
	mov	[ao_pos], ax
	mov	ax, [.hi]
	mov	[ao_pos+2], ax
	jmp	short .done
.skip:
	mov	ax, [.lo]
	mov	dx, [.hi]
	sub	ax, [ao_pos]
	sbb	dx, [ao_pos+2]
	or	dx, dx
	jnz	.chunk
	or	ax, ax
	jz	.done
	cmp	ax, 512
	jbe	.n
.chunk:	mov	ax, 512
.n:	mov	cx, ax
	cmp	byte [ao_xlat], 0
	je	.raw
	mov	byte [xr_store], 0
	call	xread
	jmp	short .got
.raw:	mov	ah, 0CAh
	mov	bl, [scr_lin+2]
	mov	dh, [scr_lin+1]
	mov	dl, [scr_lin]
	call	ae_rw
	jc	.err
.got:	or	ax, ax
	jz	.err			; past the end
	add	[ao_pos], ax
	adc	word [ao_pos+2], 0
	jmp	short .skip
.done:	clc
	ret
.err:	stc
	ret
.idx	db	0
.lo	dw	0
.hi	dw	0
sk_write	db	0

; Read CX bytes of the open ProDOS text file as DOS text (CR -> CR LF):
; to ES:DI if [xr_store], else just past them. AX = bytes produced.
xread:
	xor	bx, bx
.l:	jcxz	.done
	cmp	byte [ao_lf], 0
	je	.nolf
	mov	byte [ao_lf], 0
	mov	al, 0Ah
	call	.put
	jmp	short .l
.nolf:	cmp	word [xb_cnt], 0
	jne	.have
	push	bx
	push	cx
	push	di
	push	es
	push	cs
	pop	es
	mov	ah, 0CAh
	mov	cx, 512
	mov	bl, [xbuf_lin+2]
	mov	dh, [xbuf_lin+1]
	mov	dl, [xbuf_lin]
	call	ae_rw
	pop	es
	pop	di
	pop	cx
	pop	bx
	jc	.done
	or	ax, ax
	jz	.done
	mov	[xb_cnt], ax
	mov	word [xb_ptr], xbuf
.have:	mov	si, [xb_ptr]
	mov	al, [si]
	inc	word [xb_ptr]
	dec	word [xb_cnt]
	call	.put
	cmp	al, 0Dh
	jne	.l
	mov	byte [ao_lf], 1
	jmp	short .l
.put:	cmp	byte [xr_store], 0
	je	.ns
	stosb
.ns:	inc	bx
	dec	cx
	ret
.done:	mov	ax, bx
	ret

; The ProDOS text file of the files[] entry at BX: its size as DOS will
; read it (each CR becomes CR LF) -> e_eof. Reads it once to the end.
text_size:
	lea	si, [bx+6]
	call	ae_open
	or	al, al
	jnz	.err
	mov	byte [ao_idx], 0FDh	; ours, closed below
	xor	cx, cx			; CRs
	mov	word [e_eof], 0
	mov	word [e_eof+2], 0
.l:	push	cx
	mov	ah, 0CAh
	mov	cx, 512
	mov	bl, [xbuf_lin+2]
	mov	dh, [xbuf_lin+1]
	mov	dl, [xbuf_lin]
	call	ae_rw
	pop	cx
	jc	.end
	or	ax, ax
	jz	.end
	add	[e_eof], ax
	adc	word [e_eof+2], 0
	push	cx
	mov	cx, ax
	mov	si, xbuf
	xor	dx, dx
.c:	lodsb
	cmp	al, 0Dh
	jne	.nc
	inc	dx
.nc:	loop	.c
	pop	cx
	add	cx, dx
	jmp	short .l
.end:	add	[e_eof], cx
	adc	word [e_eof+2], 0
.err:	call	ae_close
	ret

; A free files[] index in AL, CF if none
falloc:
	xor	al, al
.l:	call	fptr
	cmp	byte [bx], 0
	je	.ok
	inc	al
	cmp	al, NFILES
	jb	.l
	stc
	ret
.ok:	clc
	ret

; Fill the SFT at r_es:r_di for files[AL] (e_* = its entry).
; DX = open mode for the low byte.
fill_sft:
	push	ax
	call	fptr
	mov	byte [bx], 1
	mov	si, ppath
	lea	di, [bx+6]
	mov	cx, PATHLEN
	rep	movsb
	mov	byte [bx+5], 0
	cmp	byte [e_type], 04h	; ProDOS text: DOS sees CR LF
	jne	.notext
	mov	byte [bx+5], 1
	mov	ax, [e_eof]
	or	ax, [e_eof+2]
	jz	.notext
	push	dx
	push	bx
	call	text_size
	pop	bx
	pop	dx
.notext:
	mov	ax, [e_eof]
	mov	[bx+1], ax
	mov	ax, [e_eof+2]
	mov	[bx+3], ax
	call	cvt_date
	call	dos_attr
	mov	es, [r_es]
	mov	di, [r_di]
	mov	[es:di+4], al		; attribute
	mov	ax, [es:di+2]		; open mode
	and	ax, 0FF00h
	or	al, dl
	mov	[es:di+2], ax
	mov	al, [drive]
	xor	ah, ah
	or	ax, 8040h
	mov	[es:di+5], ax		; device info: remote, not written
	mov	word [es:di+7], 0
	mov	word [es:di+9], 0
	pop	ax
	xor	ah, ah
	mov	[es:di+0Bh], ax		; "start sector" = our index
	mov	ax, [dostime]
	mov	[es:di+0Dh], ax
	mov	ax, [dosdate]
	mov	[es:di+0Fh], ax
	mov	ax, [e_eof]
	mov	[es:di+11h], ax
	mov	ax, [e_eof+2]
	mov	[es:di+13h], ax
	xor	ax, ax
	mov	[es:di+15h], ax		; position
	mov	[es:di+17h], ax
	dec	ax
	mov	[es:di+19h], ax
	mov	[es:di+1Bh], ax
	mov	word [es:di+1Dh], 0
	mov	byte [es:di+1Fh], 0FFh
	; FCB name
	push	es
	push	di
	push	cs
	pop	es
	call	make83
	pop	di
	pop	es
	add	di, 20h
	mov	si, fcbname
	mov	cx, 11
	rep	movsb
	push	cs
	pop	es
	ret

; --------------------------------------------------------------------------
; Functions
; --------------------------------------------------------------------------

f_chdir:
	call	copy_fn1
	call	resolve
	jc	.nf
	cmp	byte [e_type], 0Fh
	je	.ok
.nf:	mov	ax, 3
	jmp	fail
.ok:	ret

f_rmdir:
	call	copy_fn1
	call	resolve
	jc	f_chdir.nf
	or	dx, dx
	jnz	.den			; not the root
	cmp	byte [e_type], 0Fh
	jne	f_chdir.nf
	call	ae_close
	mov	byte [blk], 0C1h
	mov	di, 1
	mov	si, ppath
	call	putpath
	call	aecall
	or	al, al
	jnz	.den
	jmp	srch_gone
.den:	jmp	f_denied

; MD (PCT.GS): CREATE with type $0F makes a ProDOS folder
f_mkdir:
	cmp	byte [pctgs], 0
	jne	.go
	jmp	f_denied
.go:	call	ae_close
	call	copy_fn1
	call	resolve
	jnc	.den			; it is there already
	or	al, al
	jnz	.nf
	call	make_pdname
	mov	si, pdname
	call	append_si
	mov	byte [blk], 0C0h
	mov	byte [blk+1], 0Fh
	mov	word [blk+2], 0
	mov	word [blk+4], 0
	mov	di, 6
	mov	si, ppath
	call	putpath
	call	aecall
	or	al, al
	jnz	.den
	mov	word [sf_old], 0FFFFh
	jmp	srch_new
.nf:	mov	ax, 3
	jmp	fail
.den:	jmp	f_denied

; REN (PCT.GS): RENAME, old and new ProDOS paths (no wildcards)
f_rename:
	cmp	byte [pctgs], 0
	jne	.go
	jmp	f_denied
.go:	call	ae_close
	push	cs
	pop	es
	call	copy_fn1
	call	resolve
	jc	.nf
	or	dx, dx
	jnz	.den			; not the root
	push	cs
	pop	es
	mov	ax, [e_index]
	mov	[.old], ax
	mov	si, ppath		; the old path
	mov	di, scratch
	mov	cx, PATHLEN
	rep	movsb
	push	ds			; SDA fn2 -> dpath
	lds	si, [sda]
	add	si, 11Eh
	mov	di, dpath
	mov	cx, 128
	rep	movsb
	pop	ds
	mov	byte [dpath+128], 0
	call	resolve
	jnc	.den			; the new name is taken
	or	al, al
	jnz	.nf3
	call	make_pdname
	mov	si, pdname
	call	append_si
	mov	byte [blk], 0C2h
	mov	di, 1
	mov	si, scratch
	call	putpath
	mov	si, ppath
	call	putpath
	call	aecall
	or	al, al
	jnz	.den
	mov	si, scratch		; from one directory to another?
	call	cut_si
	call	cut_ppath
	push	bx
	mov	si, scratch
	mov	di, ppath
.cmp:	lodsb
	cmp	al, [di]
	jne	.cd
	inc	di
	or	al, al
	jnz	.cmp
.cd:	pop	bx
	mov	byte [bx], '/'
	mov	ax, [.old]
	je	.one			; (the flags are still the comparison's)
	mov	si, scratch		; gone from the first,
	mov	dx, 1
	call	srch_fix
	mov	ax, 0FFFFh		; new in the second
.one:	mov	[sf_old], ax
	jmp	srch_new
.old	dw	0
.nf:	mov	ax, 2
	jmp	fail
.nf3:	mov	ax, 3
	jmp	fail
.den:	jmp	f_denied

f_close:
	mov	es, [r_es]
	mov	di, [r_di]
	cmp	word [es:di], 0
	je	.c
	dec	word [es:di]
.c:	mov	al, [es:di+0Bh]
	mov	dx, [es:di]		; handles left
	push	cs
	pop	es
	cmp	al, [ao_idx]
	jne	.nc
	push	ax
	push	dx
	call	ae_close		; ProDOS writes its buffer on CLOSE
	pop	dx
	pop	ax
.nc:	or	dx, dx
	jnz	.keep
	cmp	al, NFILES
	jae	.keep
	call	fptr
	mov	byte [bx], 0
.keep:	ret

f_commit:
	mov	es, [r_es]
	mov	di, [r_di]
	mov	al, [es:di+0Bh]
	push	cs
	pop	es
	cmp	al, [ao_idx]
	jne	.r
	call	ae_close		; ProDOS writes its buffer on CLOSE
.r:	ret

f_read:
	mov	es, [r_es]
	mov	di, [r_di]
	test	byte [es:di+2], 1	; write only?
	jz	.ok1
	push	cs
	pop	es
	jmp	f_denied
.ok1:	mov	al, [es:di+0Bh]
	mov	cx, [es:di+15h]
	mov	dx, [es:di+17h]
	push	cs
	pop	es
	cmp	word [r_cx], 0
	je	.zero
	mov	byte [sk_write], 0
	call	seek_to
	jc	.err
	; the DTA
	lds	si, [sda]
	les	si, [si+0Ch]
	push	cs
	pop	ds
	cmp	byte [ao_xlat], 0
	je	.raw
	mov	di, si
	mov	cx, [r_cx]
	mov	byte [xr_store], 1
	call	xread
	push	cs
	pop	es
	jmp	short .got
.raw:	call	lin
	push	cs
	pop	es
	mov	cx, [r_cx]
	mov	ah, 0CAh
	call	ae_rw
	jc	.err
.got:	add	[ao_pos], ax
	adc	word [ao_pos+2], 0
	mov	[r_cx], ax
	mov	es, [r_es]
	mov	di, [r_di]
	add	[es:di+15h], ax
	adc	word [es:di+17h], 0
	push	cs
	pop	es
.zero:	ret
.err:	mov	word [r_cx], 0
	mov	ax, 5
	jmp	fail

f_write:
	mov	es, [r_es]
	mov	di, [r_di]
	test	byte [es:di+2], 3	; read only?
	jnz	.ok1
	push	cs
	pop	es
	jmp	f_denied
.ok1:	cmp	word [r_cx], 0		; 0 bytes: the size is set
	jne	.some
	jmp	.zero
.some:	mov	al, [es:di+0Bh]
	mov	cx, [es:di+15h]
	mov	dx, [es:di+17h]
	; under PCT.GS a binary file is written anywhere; else at its end only
	cmp	byte [pctgs], 0
	je	.endonly
	call	fptr
	cmp	byte [bx+5], 0
	je	.anywhere
.endonly:				; (the size here is the file's own: the
	mov	al, [es:di+0Bh]		; one in the SFT may be only asked for,
	call	fptr			; see .zero)
	cmp	cx, [bx+1]
	jne	fw_no
	cmp	dx, [bx+3]
	jne	fw_no
.anywhere:
	push	cs
	pop	es
	mov	byte [sk_write], 1
	call	seek_to
	jc	fw_err
	lds	si, [sda]
	les	si, [si+0Ch]
	push	cs
	pop	ds
	cmp	byte [ao_xlat], 0
	je	.raw
	call	xwrite
	jc	fw_err
	jmp	short .got
.raw:	call	lin
	push	cs
	pop	es
	mov	cx, [r_cx]
	mov	ah, 0CBh
	call	ae_rw
	jc	fw_err
.got:	add	[ao_pos], ax
	adc	word [ao_pos+2], 0
	mov	[r_cx], ax
	mov	es, [r_es]
	mov	di, [r_di]
	add	[es:di+15h], ax
	adc	word [es:di+17h], 0
	mov	cx, [es:di+15h]
	mov	dx, [es:di+17h]
	and	word [es:di+5], 0FFBFh	; written
	mov	al, [es:di+0Bh]		; past the end: the size grows
	call	fptr
	cmp	dx, [bx+3]
	jb	.own
	ja	.own1
	cmp	cx, [bx+1]
	jbe	.own
.own1:	mov	[bx+1], cx
	mov	[bx+3], dx
.own:	cmp	dx, [es:di+13h]
	jb	.nogrow
	ja	.grow
	cmp	cx, [es:di+11h]
	jbe	.nogrow
.grow:	mov	[es:di+11h], cx
	mov	[es:di+13h], dx
	mov	al, [es:di+0Bh]
	push	cs
	pop	es
	call	fptr
	mov	[bx+1], cx
	mov	[bx+3], dx
.nogrow:
	push	cs
	pop	es
	ret
	; 0 bytes: the file ends here (PCT.GS, binary files)
.zero:	push	cs
	pop	es
	cmp	byte [pctgs], 0
	je	.ask
	mov	es, [r_es]
	mov	di, [r_di]
	mov	al, [es:di+0Bh]
	mov	cx, [es:di+15h]
	mov	dx, [es:di+17h]
	push	cs
	pop	es
	call	fptr
	cmp	byte [bx+5], 0
	jne	.ask
	mov	[.zi], al
	mov	byte [sk_write], 0
	push	cx
	push	dx
	xor	cx, cx			; (the file open, at its start: a mark
	xor	dx, dx			; past the end is refused)
	call	seek_to
	pop	dx
	pop	cx
	jc	.ze
	mov	byte [blk], 0D0h
	mov	[blk+1], dl
	mov	[blk+2], ch
	mov	[blk+3], cl
	call	aecall
	or	al, al
	jnz	.ze
	mov	al, [.zi]
	call	fptr
	mov	[bx+1], cx
	mov	[bx+3], dx
	mov	es, [r_es]
	mov	di, [r_di]
	mov	[es:di+11h], cx
	mov	[es:di+13h], dx
	push	cs
	pop	es
.zr:	ret
	; text files, and AEPC: a size cannot be set. One asked for in advance
	; (FreeDOS's COPY does, then goes back and writes) is only remembered in
	; the SFT; the file grows as it is written
.ask:	mov	es, [r_es]
	mov	di, [r_di]
	mov	cx, [es:di+15h]
	mov	dx, [es:di+17h]
	mov	al, [es:di+0Bh]		; shorter than it is: refused
	call	fptr
	cmp	dx, [bx+3]
	jb	.no
	ja	.a1
	cmp	cx, [bx+1]
	jb	.no
.a1:	cmp	dx, [es:di+13h]
	jb	.az
	ja	.as
	cmp	cx, [es:di+11h]
	jbe	.az
.as:	mov	[es:di+11h], cx
	mov	[es:di+13h], dx
.az:	push	cs
	pop	es
	ret
.ze:	jmp	fw_err
.no:	jmp	fw_no
.zi	db	0

; Write [r_cx] DOS text bytes from ES:SI to the open ProDOS text file:
; CR LF -> CR, a lone LF -> CR. AX = [r_cx] (all of them taken), CF on error.
xwrite:
	mov	cx, [r_cx]
	mov	di, scratch
.l:	jcxz	.flush
	mov	al, [es:si]
	inc	si
	dec	cx
	cmp	al, 0Ah
	jne	.put
	cmp	byte [ao_lastcr], 0
	mov	byte [ao_lastcr], 0
	jne	.l			; CR LF: the CR is enough
	mov	al, 0Dh
.put:	mov	byte [ao_lastcr], 0
	cmp	al, 0Dh
	jne	.st
	mov	byte [ao_lastcr], 1
.st:	mov	[di], al
	inc	di
	cmp	di, scratch + 512
	jb	.l
	call	.out
	jc	.e
	jmp	short .l
.flush:	call	.out
	jc	.e
	mov	ax, [r_cx]
	clc
.e:	push	cs
	pop	es
	ret
.out:	push	cx
	push	si
	push	es
	mov	cx, di
	sub	cx, scratch
	jcxz	.o0
	mov	ah, 0CBh
	mov	bl, [scr_lin+2]
	mov	dh, [scr_lin+1]
	mov	dl, [scr_lin]
	push	cs
	pop	es
	call	ae_rw
	jmp	short .o1
.o0:	clc
.o1:	pop	es
	pop	si
	pop	cx
	mov	di, scratch
	ret

fw_no:	push	cs
	pop	es
	mov	word [r_cx], 0
	jmp	f_denied
fw_err:	mov	word [r_cx], 0
	mov	ax, 1Dh			; write fault
	jmp	fail

f_space:
	call	ae_close
	mov	byte [blk], 0C4h
	mov	di, 1
	mov	si, volname
	call	putpath
	call	aecall
	or	al, al
	jnz	.err
	mov	word [r_ax], 1		; sectors per cluster
	mov	ax, [blk+2]		; aux type = total blocks
	mov	[r_bx], ax
	mov	word [r_cx], 512
	sub	ax, [blk+4]		; - blocks used
	mov	[r_dx], ax
	ret
.err:	mov	ax, 15h			; drive not ready
	jmp	fail

f_getattr:
	call	copy_fn1
	call	resolve
	jnc	.ok
	mov	ah, 0
	cmp	al, 3
	je	.f
	mov	al, 2
.f:	jmp	fail
.ok:	call	cvt_date
	call	dos_attr
	xor	ah, ah
	mov	[r_ax], ax
	mov	ax, [dostime]
	mov	[r_cx], ax
	mov	ax, [dosdate]
	mov	[r_dx], ax
	mov	ax, [e_eof]
	mov	[r_di], ax
	mov	ax, [e_eof+2]
	mov	[r_bx], ax
	ret

; DELETE, wildcards allowed (SDA FCB name at 22Bh)
f_delete:
	call	copy_fn1
	; the directory: fn1 up to its last '\'
	call	split_last
	jc	.nf
	mov	word [.count], 0
	; collect and destroy matches one at a time (rescanning, since
	; DESTROY changes the directory under the scan)
.again:
	mov	si, ppath
	call	dir_open
	jc	.nf
.l:	call	dir_next
	jc	.end
	cmp	byte [e_type], 0Fh
	je	.l
	call	make83
	mov	si, tmpl
	call	match
	jne	.l
	call	ae_close
	; destroy ppath/e_name
	mov	si, ppath
	mov	di, scratch
	mov	cx, PATHLEN
	push	ds
	pop	es
	rep	movsb
	call	append_ename
	mov	byte [blk], 0C1h
	mov	di, 1
	mov	si, ppath
	call	putpath
	call	aecall
	push	ax
	or	al, al
	jnz	.notgone
	call	srch_gone
.notgone:
	mov	si, scratch
	mov	di, ppath
	mov	cx, PATHLEN
	rep	movsb
	pop	ax
	or	al, al
	jnz	.den
	inc	word [.count]
	jmp	short .again
.end:	cmp	word [.count], 0
	je	.nf
	ret
.nf:	mov	ax, 2
	jmp	fail
.den:	jmp	f_denied
.count	dw	0

; dpath = "E:\DIR\NAME": ppath = the directory, tmpl = the FCB form of
; NAME with '*' expanded to '?'. CF if the directory is missing.
split_last:
	mov	si, dpath
	mov	bx, si
.f:	lodsb
	or	al, al
	jz	.fd
	cmp	al, '\'
	jne	.f
	mov	bx, si
	jmp	short .f
.fd:	mov	si, bx
	push	bx
	call	get_comp
	pop	bx
	; tmpl = comp, a '*' fills the rest of its part with '?'
	mov	si, comp
	mov	di, tmpl
	mov	cx, 11
	rep	movsb
	mov	di, tmpl
	mov	cx, 8
	call	.star
	mov	di, tmpl + 8
	mov	cx, 3
	call	.star
	; the directory: cut dpath before the name
	cmp	bx, dpath + 3
	jne	.sub
	mov	byte [bx], 0		; "E:\"
	jmp	short .res
.sub:	mov	byte [bx-1], 0		; "E:\DIR"
.res:	call	resolve
	jc	.bad
	cmp	byte [e_type], 0Fh
	jne	.bad
	clc
	ret
.bad:	stc
	ret
.star:	cmp	byte [di], '*'
	je	.fill
	inc	di
	loop	.star
	ret
.fill:	mov	al, '?'
	rep	stosb
	ret

f_open:
	call	copy_fn1
	call	resolve
	jnc	.found
	mov	ah, 0
	cmp	al, 3
	je	.f
	mov	al, 2
.f:	jmp	fail
.found:	cmp	byte [e_type], 0Fh
	je	.den
	or	dx, dx
	jnz	.den
	call	falloc
	jc	.many
	mov	dl, [stkword]
	and	dl, 7Fh
	jmp	fill_sft
.den:	jmp	f_denied
.many:	mov	ax, 4
	jmp	fail

; create (or replace) the file named by fn1; AL = 0 or the DOS error
do_create:
	call	copy_fn1
	call	resolve
	jnc	.exists
	or	al, al
	jnz	.err			; path not found
	; ppath = the directory, comp = the name
	call	make_pdname
	mov	si, pdname
	push	si
	mov	di, e_name
	mov	cx, 16
	rep	movsb
	pop	si
	call	append_si
	mov	word [sf_old], 0FFFFh
	jmp	short .make
.exists:
	or	dx, dx
	jnz	.den
	cmp	byte [e_type], 0Fh
	je	.den
	mov	ax, [e_index]
	mov	[sf_old], ax
	call	ae_close
	mov	byte [blk], 0C1h
	mov	di, 1
	mov	si, ppath
	call	putpath
	call	aecall
	or	al, al
	jnz	.den
.make:
	call	ae_close
	mov	byte [blk], 0C0h
	; file type: TXT for .TXT and .BAT, BIN otherwise
	mov	al, 06h
	cmp	word [comp+8], 'TX'
	jne	.t2
	cmp	byte [comp+10], 'T'
	je	.txt
.t2:	cmp	word [comp+8], 'BA'
	jne	.ft
	cmp	byte [comp+10], 'T'
	jne	.ft
.txt:	mov	al, 04h
.ft:	mov	[blk+1], al
	mov	[e_type], al
	; today, from the SDA: day 30h, month 31h, year-1980 32h
	push	ds
	lds	si, [sda]
	mov	al, [si+32h]
	add	al, 80
	cmp	al, 100
	jb	.y
	sub	al, 100
.y:	mov	ah, al
	mov	bl, [si+31h]
	mov	bh, [si+30h]
	pop	ds
	; ProDOS date: yyyyyyym mmmddddd
	xor	dx, dx
	mov	dl, ah
	mov	cl, 9
	shl	dx, cl
	xor	ax, ax
	mov	al, bl
	mov	cl, 5
	shl	ax, cl
	or	dx, ax
	mov	al, bh
	xor	ah, ah
	or	dx, ax
	mov	[blk+2], dx
	mov	[e_mdate], dx
	mov	[e_cdate], dx
	mov	word [blk+4], 0
	mov	word [e_mtime], 0
	mov	di, 6
	mov	si, ppath
	call	putpath
	call	aecall
	or	al, al
	jnz	.den
	mov	word [e_eof], 0
	mov	word [e_eof+2], 0
	mov	byte [e_access], 0E3h
	call	srch_new
	xor	al, al
	ret
.den:	mov	al, 5
	ret
.err:	mov	al, 3
	ret

f_create:
	call	falloc
	jc	.many
	push	ax
	call	do_create
	or	al, al
	pop	bx
	jnz	.f
	mov	al, bl
	mov	dl, 2			; read/write
	jmp	fill_sft
.f:	xor	ah, ah
	jmp	fail
.many:	mov	ax, 4
	jmp	fail

; DOS 4+ extended open: action at SDA 2DDh, mode at 2E1h
f_spopen:
	call	copy_fn1
	push	ds
	lds	si, [sda]
	mov	ax, [si+2DDh]
	mov	dx, [si+2E1h]
	pop	ds
	mov	[.act], ax
	and	dl, 7Fh
	mov	[.mode], dl
	call	resolve
	jnc	.exists
	or	al, al
	jnz	.pnf
	test	byte [.act], 10h	; create if missing
	jz	.fnf
	call	falloc
	jc	.many
	push	ax
	call	do_create
	pop	bx
	or	al, al
	jnz	.err
	mov	word [r_cx], 2
	mov	al, bl
	mov	dl, [.mode]
	jmp	fill_sft
.exists:
	cmp	byte [e_type], 0Fh
	je	.den
	or	dx, dx
	jnz	.den
	mov	al, [.act]
	and	al, 0Fh
	cmp	al, 1
	je	.open
	cmp	al, 2
	je	.replace
	mov	ax, 50h			; file exists
	jmp	fail
.open:	call	falloc
	jc	.many
	mov	word [r_cx], 1
	mov	dl, [.mode]
	jmp	fill_sft
.replace:
	call	falloc
	jc	.many
	push	ax
	call	do_create
	pop	bx
	or	al, al
	jnz	.err
	mov	word [r_cx], 3
	mov	al, bl
	mov	dl, [.mode]
	jmp	fill_sft
.err:	xor	ah, ah
	jmp	fail
.den:	jmp	f_denied
.fnf:	mov	ax, 2
	jmp	fail
.pnf:	mov	ax, 3
	jmp	fail
.many:	mov	ax, 4
	jmp	fail
.act	dw	0
.mode	db	0

f_seekend:
	mov	es, [r_es]
	mov	di, [r_di]
	mov	ax, [es:di+11h]
	mov	dx, [es:di+13h]
	push	cs
	pop	es
	add	ax, [r_dx]
	adc	dx, [r_cx]
	mov	[r_ax], ax
	mov	[r_dx], dx
	ret

; FINDFIRST: SDA fn1 = "E:\DIR\TEMPLATE", SDA 24Dh = attributes, DTA = the
; search block to fill. FINDNEXT: ES:DI = the search block.
f_ffirst:
	call	copy_fn1
	call	split_last
	jnc	.dirok
	mov	ax, 3
	jmp	fail
.dirok:
	push	ds
	lds	si, [sda]
	mov	al, [si+24Dh]
	pop	ds
	mov	[srch_attr], al
	; a search context for this directory
	inc	word [srch_stamp]
	jnz	.st
	inc	word [srch_stamp]
.st:	mov	ax, [srch_stamp]
	mov	bx, ax
	and	bx, NSEARCH - 1
	mov	[.slot], bx
	mov	cx, SSIZE
	mov	ax, bx
	mul	cx
	mov	di, ax
	add	di, srchs
	mov	ax, [srch_stamp]
	stosw
	mov	si, ppath
	mov	cx, PATHLEN
	rep	movsb
	xor	ax, ax			; SLAST, SADJ
	stosw
	stosw
	; the search block in the DTA
	push	ds
	lds	si, [sda]
	les	di, [si+0Ch]
	pop	ds
	mov	al, [drive]
	or	al, 80h
	stosb
	mov	si, tmpl
	mov	cx, 11
	rep	movsb
	mov	al, [srch_attr]
	stosb
	xor	ax, ax
	stosw				; entry number: 0
	mov	ax, [.slot]
	stosw				; "cluster": the slot
	mov	ax, [srch_stamp]
	stosw				; reserved: the stamp
	push	cs
	pop	es
	; volume label only?
	cmp	byte [srch_attr], 8
	je	f_fnext.none
	push	ds
	lds	si, [sda]
	les	di, [si+0Ch]
	pop	ds
	jmp	short f_fnext.search
.slot	dw	0

f_fnext:
	mov	es, [r_es]
	mov	di, [r_di]
.search:			; ES:DI = the search block
	mov	[.blk], di
	mov	[.blks], es
	mov	bx, [es:di+0Fh]		; slot
	cmp	bx, NSEARCH
	jae	.none
	mov	ax, SSIZE
	mul	bx
	mov	si, ax
	add	si, srchs
	mov	ax, [es:di+11h]		; stamp
	cmp	ax, [si]
	jne	.none
	mov	[.ctx], si
	add	si, 2
	; template and attributes
	push	si
	lea	si, [di+1]
	mov	di, tmpl
	push	ds
	push	es
	pop	ds
	push	cs
	pop	es
	mov	cx, 11
	rep	movsb
	lodsb
	pop	ds
	mov	[srch_attr], al
	pop	si
	mov	es, [.blks]
	mov	di, [.blk]
	mov	ax, [es:di+0Dh]
	mov	bx, [.ctx]
	sub	ax, [bx+SADJ]
	mov	[want_idx], ax
	push	cs
	pop	es
	call	dir_open
	jc	.none
.l:	call	dir_next
	jc	.last
	mov	ax, [e_index]
	cmp	ax, [want_idx]
	jb	.l
	; directories only if asked for
	cmp	byte [e_type], 0Fh
	jne	.att
	test	byte [srch_attr], 10h
	jz	.l
.att:	call	make83
	mov	si, tmpl
	call	match
	jne	.l
	call	ae_close
	; found: the SDA's directory entry (1B3h)
	call	cvt_date
	push	ds
	lds	si, [sda]
	lea	di, [si+1B3h]
	push	ds
	pop	es
	pop	ds
	mov	si, fcbname
	mov	cx, 11
	rep	movsb
	call	dos_attr
	stosb
	xor	ax, ax
	mov	cx, 5
	rep	stosw
	mov	ax, [dostime]
	stosw
	mov	ax, [dosdate]
	stosw
	xor	ax, ax
	stosw
	mov	ax, [e_eof]
	stosw
	mov	ax, [e_eof+2]
	stosw
	; next time, start after this entry
	mov	es, [.blks]
	mov	di, [.blk]
	mov	ax, [e_index]
	inc	ax
	mov	[es:di+0Dh], ax
	mov	bx, [.ctx]
	mov	[bx+SLAST], ax
	mov	word [bx+SADJ], 0
	push	cs
	pop	es
	ret
.last:	mov	bx, [.ctx]		; this search is over
	mov	word [bx], 0
.none:
	push	cs
	pop	es
	mov	ax, 12h			; no more files
	cmp	byte [func], 1Bh
	jne	.nf
	mov	ax, 2			; findfirst: file not found
.nf:	jmp	fail
.blk	dw	0
.blks	dw	0
.ctx	dw	0

		times 512 dw 0
stacktop:

; --------------------------------------------------------------------------
; Install (not resident)
; --------------------------------------------------------------------------

install:
	cld
	mov	dx, banner
	mov	ah, 9
	int	21h
	; DOS 4+
	mov	ah, 30h
	int	21h
	cmp	al, 4
	jae	.dosok
	mov	dx, e_dos
	jmp	die
.dosok:
	; /? anywhere: the help; /Q anywhere: no notes
	mov	si, 81h
.sw:	lodsb
	cmp	al, 0Dh
	je	.swend
	cmp	al, '/'
	jne	.sw
	mov	ah, [si]
	cmp	ah, '?'
	jne	.swq
	mov	dx, usage
	mov	ah, 9
	int	21h
	mov	dx, notes
	mov	ah, 9
	int	21h
	mov	ax, 4C00h
	int	21h
.swq:	and	ah, 0DFh
	cmp	ah, 'S'
	je	.share
	cmp	ah, 'Q'
	jne	.sw
	mov	al, [si+1]		; "/Q" alone, not a volume "/QUEUE"
	cmp	al, ' '
	je	.q
	cmp	al, 0Dh
	jne	.sw
.q:	mov	byte [.quiet], 1
	mov	byte [si-1], ' '	; so the path parser skips it
	mov	byte [si], ' '
	jmp	short .sw
	; /S: the folder of the SHARE line of GST.CONFIG (GS Transporter's
	; command A1). None there: nothing to do, no message
.share:	mov	al, [si+1]		; "/S" alone, not a volume "/SHARED"
	cmp	al, ' '
	je	.sh1
	cmp	al, 0Dh
	jne	.sw
.sh1:	mov	si, blk
	mov	di, blk_lin
	call	setlin
	mov	byte [blk], 0A1h
	mov	byte [blk+1], 0
	call	aecall
	mov	dx, e_nogs
	or	al, al
	jnz	.shdie
	cmp	byte [blk+1], 0
	jne	.sh2
	mov	ax, 4C00h
	int	21h
.shdie:	jmp	die
.sh2:	mov	byte [.quiet], 1
	mov	byte [.spaces], 1
	mov	si, blk+1		; as if it had been typed
	mov	di, 81h
.sh3:	lodsb
	or	al, al
	jz	.sh4
	stosb
	jmp	short .sh3
.sh4:	mov	al, 0Dh
	stosb
.swend:
	; arguments: /PATH [X:]
	mov	si, 81h
.sk:	lodsb
	cmp	al, ' '
	je	.sk
	cmp	al, 9
	je	.sk
	cmp	al, '/'
	je	.path
	cmp	al, 0Dh
	jne	.bad
	mov	dx, about		; no arguments: what it is and how to use it
	mov	ah, 9
	int	21h
	mov	dx, usage
	mov	ah, 9
	int	21h
	mov	ax, 4C00h
	int	21h
.bad:	mov	dx, usage
	jmp	die
.path:	mov	di, root
.p:	cmp	al, 'a'
	jb	.pu
	cmp	al, 'z'
	ja	.pu
	sub	al, 20h
.pu:	stosb
	lodsb
	cmp	al, 0Dh
	je	.pend
	cmp	al, ' '
	jne	.pl
	cmp	byte [.spaces], 0	; (in the SHARE line a name may have
	je	.pend			; spaces: only " X:" at the end counts)
	cmp	word [si+1], 0D3Ah
	je	.pend
.pl:	cmp	di, root + PATHLEN - 20
	jb	.p
	mov	dx, e_long
	jmp	die
.pend:	cmp	byte [di-1], '/'
	jne	.pz
	dec	di
.pz:	mov	byte [di], 0
	mov	ax, di
	sub	ax, root
	mov	[rootlen], ax
	; the volume: /NAME up to the second '/'
	push	si
	mov	si, root
	mov	di, volname
	movsb
.v:	lodsb
	cmp	al, '/'
	je	.vend
	or	al, al
	jz	.vend
	stosb
	jmp	short .v
.vend:	mov	byte [di], 0
	pop	si
	; drive letter (default: the first free one from E:)
	dec	si
.sk2:	lodsb
	cmp	al, ' '
	je	.sk2
	cmp	al, 0Dh
	je	.auto
	and	al, 0DFh
	sub	al, 'A'
	cmp	al, 25
	ja	.auto
	mov	[drive], al
	mov	byte [.fixed], 1
.auto:
	; linear addresses of our buffers
	mov	si, blk
	mov	di, blk_lin
	call	setlin
	mov	si, dirbuf
	mov	di, dir_lin
	call	setlin
	mov	si, scratch
	mov	di, scr_lin
	call	setlin
	mov	si, xbuf
	mov	di, xbuf_lin
	call	setlin
	; does the card answer, and is the directory there?
	mov	si, root
	call	dir_open
	jnc	.there
	mov	dx, e_dir
	jmp	die
.there:	call	ae_close
	; the SDA
	push	ds
	mov	ax, 5D06h
	int	21h
	mov	ax, ds
	pop	ds
	mov	[sda], si
	mov	[sda+2], ax
	; the CDS of our drive
	mov	ah, 52h
	int	21h			; ES:BX = list of lists
	mov	al, [es:bx+21h]		; LASTDRIVE
	mov	[.last], al
	les	bx, [es:bx+16h]		; CDS array
	mov	[.cds], bx
	mov	[.cds+2], es
	cmp	byte [.fixed], 0
	jne	.try
	mov	byte [drive], 4		; E:
.try:	mov	al, [drive]
	cmp	al, [.last]
	jae	.nodrv
	mov	ah, 58h
	mul	ah
	les	bx, [.cds]
	add	bx, ax
	cmp	word [es:bx+43h], 0	; unused?
	je	.free
	cmp	byte [.fixed], 0
	jne	.used
	inc	byte [drive]
	jmp	short .try
.used:	mov	dx, e_used
	jmp	die
.nodrv:	mov	dx, e_last
	jmp	die
.free:
	mov	word [es:bx+43h], 0C000h	; network + physical
	mov	al, [drive]
	add	al, 'A'
	mov	[es:bx], al
	mov	byte [es:bx+1], ':'
	mov	byte [es:bx+2], '\'
	mov	byte [es:bx+3], 0
	mov	word [es:bx+4Fh], 2	; backslash offset
	mov	al, [drive]
	add	al, 'A'
	mov	[msg_drv], al
	; PCT.GS? (AEPC answers $F2 to this command)
	mov	byte [blk], 0A0h
	call	aecall
	or	al, al
	jnz	.nogs
	mov	byte [pctgs], 1
.nogs:
	; hook INT 2Fh
	mov	ax, 352Fh
	int	21h
	mov	[old2f], bx
	mov	[old2f+2], es
	mov	dx, int2f
	mov	ax, 252Fh
	int	21h
	mov	dx, msg_ok
	mov	ah, 9
	int	21h
	mov	si, root
.pr:	lodsb
	or	al, al
	jz	.prd
	mov	dl, al
	mov	ah, 2
	int	21h
	jmp	short .pr
.prd:	mov	dx, crlf
	mov	ah, 9
	int	21h
	cmp	byte [.quiet], 0
	jne	.stay
	mov	dx, notes
	cmp	byte [pctgs], 0
	je	.nt
	mov	dx, notes_gs
.nt:	mov	ah, 9
	int	21h
.stay:
	; free the environment, stay resident
	mov	es, [2Ch]
	mov	ah, 49h
	int	21h
	mov	dx, install + 15
	mov	cl, 4
	shr	dx, cl
	mov	ax, 3100h
	int	21h
.fixed	db	0
.spaces	db	0
.quiet	db	0
.last	db	0
.cds	dd	0

; SI = offset in our segment -> 3 bytes lo, mid, hi at DI
setlin:
	mov	ax, cs
	mov	dx, ax
	mov	cl, 4
	shl	dx, cl
	mov	bl, ah
	shr	bl, cl
	add	dx, si
	adc	bl, 0
	mov	[di], dl
	mov	[di+1], dh
	mov	[di+2], bl
	ret

die:
	mov	ah, 9
	int	21h
	mov	ax, 4C01h
	int	21h

banner	db	'PRODRIVE 1.3 - a ProDOS directory as a DOS drive, for the PC Transporter', 13, 10
	db	'(C) 2026 Michele Di Paola - MIT License - github.com/Micheledipaola/pct-tools', 13, 10, '$'
about	db	13, 10
	db	'PRODRIVE gives MS-DOS a drive letter for a ProDOS directory on the Apple', 13, 10
	db	'side: DIR, CD, TYPE, COPY in both directions, DEL and RD work on it. It', 13, 10
	db	'asks the PC Transporter',39,'s own driver (AEPC.SYSTEM) for the files, so it', 13, 10
	db	'stays resident in about 9 KB and needs MS-DOS 4 or later.', 13, 10, 13, 10, '$'
usage	db	'Usage: PRODRIVE /VOLUME/DIR [X:] [/Q]', 13, 10
	db	'       PRODRIVE /S   the folder in GS Transporter',39,'s settings (SHARE)', 13, 10
	db	'  /VOLUME/DIR  the ProDOS directory to show as a DOS drive', 13, 10
	db	'  X:           its drive letter (default: the first free one from E:)', 13, 10
	db	'  /Q           do not show the notes below when installing', 13, 10, 13, 10, '$'
notes	db	'Notes (limits of the PC Transporter',39,'s ProDOS driver):', 13, 10
	db	' - REN and MD are refused ("Access denied"): rename with COPY then DEL,', 13, 10
	db	'   make directories on the Apple side.', 13, 10
	db	' - Files are written only at their end: new files, COPY over a file and', 13, 10
	db	'   adding at the end work; changing bytes inside a file does not.', 13, 10
	db	' - Going back in a file, or using two files of the drive at once, is slow.', 13, 10
	db	' - Long ProDOS names show as 8.3: APPLEWORKS.SYSTEM is APPLEWOR.SYS.', 13, 10
	db	' - TXT files are converted (CR <-> CR LF); DIR shows their ProDOS size.', 13, 10
	db	'PRODRIVE /Q hides these notes, PRODRIVE /? shows them with the help.', 13, 10, '$'
notes_gs db	'Under GS Transporter: REN, MD, writing anywhere in a file, going back in it', 13, 10
	db	'work too (TXT files are still read and written in order). Notes:', 13, 10
	db	' - REN takes one file at a time (no wildcards).', 13, 10
	db	' - Long ProDOS names show as 8.3: APPLEWORKS.SYSTEM is APPLEWOR.SYS.', 13, 10
	db	' - TXT files are converted (CR <-> CR LF); DIR shows their ProDOS size.', 13, 10
	db	'PRODRIVE /Q hides these notes, PRODRIVE /? shows them with the help.', 13, 10, '$'
e_nogs	db	'PRODRIVE /S needs GS Transporter 0.8 or later.', 13, 10, '$'
e_dos	db	'Needs MS-DOS 4 or later.', 13, 10, '$'
e_long	db	'Path too long.', 13, 10, '$'
e_dir	db	'Cannot read that ProDOS directory (is the PC Transporter driver running?).', 13, 10, '$'
e_used	db	'That drive letter is in use.', 13, 10, '$'
e_last	db	'No free drive letter: raise LASTDRIVE in CONFIG.SYS.', 13, 10, '$'
msg_ok	db	'Drive '
msg_drv	db	'E: = $'
crlf	db	13, 10, '$'
