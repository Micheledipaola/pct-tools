	org	100h
	mov	ah, 3Ch			; create E:\R.BIN
	xor	cx, cx
	mov	dx, fname
	int	21h
	jc	err
	mov	bx, ax
	mov	ah, 40h			; 10 x 'A'
	mov	cx, 10
	mov	dx, data_a
	int	21h
	jc	err
	mov	ax, 4200h		; back to 3
	xor	cx, cx
	mov	dx, 3
	int	21h
	mov	ah, 40h			; "BB"
	mov	cx, 2
	mov	dx, data_b
	int	21h
	jc	err
	mov	ax, 4200h		; to 0, read 10
	xor	cx, cx
	xor	dx, dx
	int	21h
	mov	ah, 3Fh
	mov	cx, 10
	mov	dx, buf
	int	21h
	jc	err
	mov	ah, 40h			; show them
	mov	cx, 10
	mov	dx, buf
	push	bx
	mov	bx, 1
	int	21h
	pop	bx
	mov	dx, crlf
	mov	ah, 9
	int	21h
	mov	ax, 4200h		; truncate at 6
	xor	cx, cx
	mov	dx, 6
	int	21h
	mov	ah, 40h
	xor	cx, cx
	int	21h
	jc	err
	mov	ax, 4202h		; the size
	xor	cx, cx
	xor	dx, dx
	int	21h
	add	al, '0'
	mov	[sz], al
	mov	ah, 3Eh
	int	21h
	mov	dx, msz
	mov	ah, 9
	int	21h
	mov	ax, 4C00h
	int	21h
err:	mov	dx, merr
	mov	ah, 9
	int	21h
	mov	ax, 4C01h
	int	21h
fname	db	'E:\R.BIN', 0
data_a	db	'AAAAAAAAAA'
data_b	db	'BB'
crlf	db	13, 10, '$'
msz	db	'size '
sz	db	'?', 13, 10, '$'
merr	db	'RAND: DOS error', 13, 10, '$'
buf	times 16 db 0
