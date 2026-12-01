; G4.COM - CGA 320x200x4 test: four bands of colour 0-3, palette 1, and a
; diagonal; waits for a key, then back to 80-column text
        org 100h
        mov ax,4
        int 10h
        mov ah,0Bh          ; palette 1 (cyan, magenta, white)
        mov bx,0101h
        int 10h
        mov ax,0B800h
        mov es,ax
        xor di,di
        mov bx,0            ; line
line:   mov ax,bx           ; band = line / 50 -> colour byte
        mov cl,50
        div cl
        mov si,ax
        and si,3
        mov al,[pat+si]
        mov di,bx
        shr di,1
        mov cx,80
        push ax
        mov ax,di
        mul cx
        mov di,ax
        pop ax
        test bl,1
        jz even
        add di,8192
even:   mov cx,80
        rep stosb
        inc bx
        cmp bx,200
        jb line
        ; diagonal in colour 3 on the first 80 lines
        xor bx,bx
diag:   mov ah,0Ch
        mov al,3
        mov cx,bx
        mov dx,bx
        push bx
        mov bh,0
        int 10h
        pop bx
        inc bx
        cmp bx,200
        jb diag
        xor ah,ah
        int 16h
        mov ax,3
        int 10h
        int 20h
pat     db 00h,55h,0AAh,0FFh
