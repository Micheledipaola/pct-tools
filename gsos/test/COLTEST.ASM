; COLTEST.COM - colour text, then CGA composite (test for PCT.GS 7.6)
        cpu 8086
        org 100h
        mov ax, 0003h
        int 10h
        mov ax, 0B800h
        mov es, ax
        xor di, di
        xor bx, bx              ; rows 0-15: foreground = row,
.r:     xor si, si              ; background = column / 10
.c:     mov ax, si
        mov dl, 26
        div dl
        mov dl, ah
        add dl, 'A'
        mov ax, si
        mov dh, 10
        div dh
        mov cl, 4
        shl al, cl
        or al, bl
        mov ah, al
        mov al, dl
        stosw
        inc si
        cmp si, 80
        jb .c
        inc bx
        cmp bx, 16
        jb .r
        mov si, ui              ; rows 16-24: an application's screen
.u:     lodsb
        or al, al
        jz .ud
        mov ah, al
        mov cx, 80
.ul:    lodsb
        or al, al
        jz .pad
        stosw
        loop .ul
        jmp .u
.pad:   mov al, ' '
        rep stosw
        jmp .u
.ud:    mov ah, 0
        int 16h
        mov ax, 0006h           ; 640 x 200, then the colour burst on
        int 10h
        mov dx, 3D8h
        mov al, 1Ah
        out dx, al
        xor di, di
        call fill
        mov di, 2000h
        call fill
        mov ah, 0
        int 16h
        mov ax, 0003h
        int 10h
        mov ax, 4C00h
        int 21h
; 100 lines of 16 bands (5 bytes each, both nibbles = the band number)
fill:   mov bx, 100
.l:     xor si, si
.c:     mov ax, si
        mov dl, 5
        div dl
        mov ah, al
        mov cl, 4
        shl al, cl
        or al, ah
        stosb
        inc si
        cmp si, 80
        jb .c
        dec bx
        jnz .l
        ret
ui      db 1Fh, ' File  Edit  Search  Options                         PCT.GS colour test', 0
        db 17h, ' Plain grey on blue, as most editors use it.', 0
        db 1Eh, ' Yellow on blue for keywords.', 0
        db 30h, ' Black on cyan: the highlighted bar.', 0
        db 17h, ' ', 0
        db 4Fh, ' White on red: an error line.', 0
        db 0F4h, ' Blinking red on grey (or a light background with blink off)', 0
        db 0Ah, ' Light green on black.', 0
        db 70h, ' F1 Help  F2 Save  Alt-X Quit', 0
        db 0
