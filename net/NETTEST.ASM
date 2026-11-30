; NETTEST.COM - check SLOTIO bridge: slot and W5100 registers
        org 100h
        mov dx,msg_slot
        call puts
        mov dx,316h
        in al,dx
        call hex8
        call crlf
        ; W5100 reset + autoinc/indirect
        mov dx,304h
        mov al,80h
        out dx,al
        mov al,03h
        out dx,al
        in al,dx
        push ax
        mov dx,msg_mode
        call puts
        pop ax
        call hex8
        call crlf
        ; read RTR (0017h..0018h), expect 07 D0
        mov dx,305h
        xor al,al
        out dx,al
        inc dx
        mov al,17h
        out dx,al
        mov dx,msg_rtr
        call puts
        mov dx,307h
        in al,dx
        call hex8
        mov dx,307h
        in al,dx
        call hex8
        call crlf
        ; block read of 4 bytes from 0017h via port 316 cmd 1
        mov dx,305h
        xor al,al
        out dx,al
        inc dx
        mov al,17h
        out dx,al
        ; linear address of buf
        mov ax,ds
        mov cl,4
        xor bx,bx
        mov bl,ah
        shr bl,cl          ; bl = high nibble of seg -> bits 16..19
        shl ax,cl
        add ax,buf
        adc bl,0
        mov dx,310h
        out dx,al
        inc dx
        mov al,ah
        out dx,al
        inc dx
        mov al,bl
        out dx,al
        inc dx
        mov al,4
        out dx,al
        inc dx
        xor al,al
        out dx,al
        inc dx
        mov al,7            ; register offset: data
        out dx,al
        mov dx,316h
        mov al,1
        out dx,al
        mov dx,msg_blk
        call puts
        mov si,buf
        mov cx,4
.l:     lodsb
        push cx
        call hex8
        pop cx
        loop .l
        call crlf
        int 20h
puts:   mov ah,9
        int 21h
        ret
crlf:   mov dx,nl
        jmp puts
hex8:   push ax
        mov cl,4
        shr al,cl
        call hexd
        pop ax
        and al,0fh
hexd:   add al,'0'
        cmp al,'9'
        jbe .o
        add al,7
.o:     mov dl,al
        mov ah,2
        int 21h
        ret
msg_slot db 'Slot: $'
msg_mode db 'W5100 mode: $'
msg_rtr  db 'RTR: $'
msg_blk  db 'Block: $'
nl db 13,10,'$'
buf times 8 db 0
