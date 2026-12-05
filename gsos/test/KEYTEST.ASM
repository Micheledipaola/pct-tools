; KEYTEST.COM - shows each key the PC gets: INT 16h scan code and
; character, and the shift flags (0040:0017). Esc twice quits.
; (C) 2026 Michele Di Paola - MIT License
; nasm -f bin -o KEYTEST.COM KEYTEST.ASM
        cpu 8086
        org 100h
        mov dx, m_hello
        mov ah, 9
        int 21h
.l:     mov ah, 0
        int 16h
        push ax
        mov dx, m_key
        mov ah, 9
        int 21h
        pop ax
        push ax
        call hex16
        mov dx, m_flags
        mov ah, 9
        int 21h
        push ds
        xor ax, ax
        mov ds, ax
        mov al, [417h]
        pop ds
        call hex8
        mov dx, m_crlf
        mov ah, 9
        int 21h
        pop ax
        cmp ax, 011Bh
        jne .n
        cmp byte [last], 1
        je .q
        mov byte [last], 1
        jmp .l
.n:     mov byte [last], 0
        jmp .l
.q:     mov ax, 4C00h
        int 21h
hex16:  push ax
        mov al, ah
        call hex8
        pop ax
hex8:   push ax
        mov cl, 4
        shr al, cl
        call .d
        pop ax
.d:     and al, 0Fh
        add al, '0'
        cmp al, '9'
        jbe .p
        add al, 7
.p:     mov dl, al
        mov ah, 2
        int 21h
        ret
last    db 0
m_hello db 'KEYTEST: press keys; Esc twice quits.', 13, 10
        db 'Alt+F should give 2100, Alt alone nothing here.', 13, 10, '$'
m_key   db 'key (scan,char) $'
m_flags db '  shift flags $'
m_crlf  db 13, 10, '$'
