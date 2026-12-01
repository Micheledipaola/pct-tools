; G6.COM - CGA 640x200 test: a checkerboard of 8x8 squares and a frame;
; waits for a key, then back to 80-column text
        org 100h
        mov ax,6
        int 10h
        mov ax,0B800h
        mov es,ax
        xor bx,bx           ; line
line:   mov di,bx
        shr di,1
        mov ax,80
        mul di
        mov di,ax
        test bl,1
        jz even
        add di,8192
even:   mov al,bl           ; squares: alternate every 8 lines
        and al,8
        mov al,0F0h
        jz pat
        mov al,0Fh
pat:    mov cx,80
        rep stosb
        inc bx
        cmp bx,200
        jb line
        xor ah,ah
        int 16h
        mov ax,3
        int 10h
        int 20h
