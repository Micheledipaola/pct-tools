; EMSTEST.COM - writes a pattern into every free EMS page, through all four
; windows, then reads each page back through another window and checks it.
; (C) 2026 Michele Di Paola - MIT License
; nasm -f bin -o EMSTEST.COM EMSTEST.ASM
        cpu 8086
        org 100h
        mov ax, 3567h                   ; EMMXXXX0 at the INT 67h segment?
        int 21h
        mov di, 0Ah
        mov si, emmname
        mov cx, 8
        cld
        repe cmpsb
        je .ems
        mov dx, m_none
        jmp quit
.ems:   mov ah, 46h
        int 67h
        mov [ver], al
        mov ah, 41h
        int 67h
        mov [frame], bx
        mov ah, 42h
        int 67h
        mov [npg], bx
        mov ax, bx
        call prdec
        mov dx, m_free
        call pr
        mov ax, [frame]
        call prhex
        call crlf
        mov bx, [npg]
        or bx, bx
        jz .done0
        mov ah, 43h
        int 67h
        or ah, ah
        jnz err
        mov [hnd], dx
        ; write pass: page i through window i&3, words = i*257+j xor pattern
        xor si, si
.w:     cmp si, [npg]
        jae .wd
        mov ax, si
        and al, 3
        mov bx, si
        mov dx, [hnd]
        mov ah, 44h
        int 67h
        or ah, ah
        jnz err
        mov ax, si
        and ax, 3
        mov cl, 10
        shl ax, cl                      ; window * 400h paragraphs
        add ax, [frame]
        mov es, ax
        xor di, di
        mov cx, 2000h
        mov ax, si
        mov bx, 4321h
.wf:    stosw
        add ax, bx
        loop .wf
        mov al, 'w'
        call dot
        inc si
        jmp .w
.wd:    call crlf
        ; read pass: page i through window (i+1)&3
        xor si, si
.r:     cmp si, [npg]
        jae .rd
        mov ax, si
        inc ax
        and al, 3
        mov bx, si
        mov dx, [hnd]
        mov ah, 44h
        int 67h
        or ah, ah
        jnz err
        mov ax, si
        inc ax
        and ax, 3
        mov cl, 10
        shl ax, cl
        add ax, [frame]
        mov ds, ax
        xor di, di
        mov cx, 2000h
        mov ax, si
        mov bx, 4321h
.rf:    cmp [di], ax
        jne .bad
        add di, 2
        add ax, bx
        loop .rf
        push cs
        pop ds
        mov al, 'r'
        call dot
        jmp .rn
.bad:   push cs
        pop ds
        inc word [nbad]
        mov al, 'X'
        call dot
.rn:    inc si
        jmp .r
.rd:    call crlf
        mov dx, [hnd]
        mov ah, 45h
        int 67h
        or ah, ah
        jnz err
.done0: mov ax, [npg]
        call prdec
        mov dx, m_pages
        call pr
        mov ax, [nbad]
        call prdec
        mov dx, m_bad
        cmp word [nbad], 0
        jne quit
        mov dx, m_ok
quit:   call pr
        mov ax, 4C00h
        int 21h

err:    push ax
        mov dx, m_err
        call pr
        pop ax
        mov al, ah
        xor ah, ah
        call prhex
        call crlf
        mov ax, 4C01h
        int 21h

dot:    mov dl, al
        mov ah, 2
        int 21h
        ret
pr:     mov ah, 9
        int 21h
        ret
crlf:   mov dx, m_crlf
        jmp pr
prdec:  xor cx, cx
        mov bx, 10
.d:     xor dx, dx
        div bx
        push dx
        inc cx
        or ax, ax
        jnz .d
.o:     pop dx
        add dl, '0'
        mov ah, 2
        int 21h
        loop .o
        ret
prhex:  mov cx, 4
.l:     push cx
        mov cl, 4
        rol ax, cl
        push ax
        and al, 0Fh
        add al, '0'
        cmp al, '9'
        jbe .p
        add al, 7
.p:     mov dl, al
        mov ah, 2
        int 21h
        pop ax
        pop cx
        loop .l
        ret

emmname db 'EMMXXXX0'
m_none  db 'No EMS driver.', 13, 10, '$'
m_free  db ' free EMS pages, frame at $'
m_pages db ' pages tested, $'
m_bad   db ' bad.', 13, 10, '$'
m_ok    db ' bad: EMS OK', 13, 10, '$'
m_err   db 'EMS error $'
m_crlf  db 13, 10, '$'
ver     db 0
frame   dw 0
npg     dw 0
hnd     dw 0
nbad    dw 0
