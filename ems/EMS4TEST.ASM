; EMS4TEST.COM - checks the LIM 4.0 functions of an EMS driver: names (53h,
; 54h), move and exchange (57h), reallocation (51h), several pages at once
; (50h), the whole map (4Eh) and the windows' addresses (58h).
; (C) 2026 Michele Di Paola - MIT License
; nasm -f bin -o EMS4TEST.COM EMS4TEST.ASM
        cpu 8086
        org 100h
BUF1    equ 2000h
BUF2    equ 7000h
LEN     equ 20000

start:  mov ah, 46h
        int 67h
        mov dx, m_v
        call pr
        mov ah, 46h
        int 67h
        xor ah, ah
        call prhex
        call crlf
        mov ah, 41h
        int 67h
        mov [frame], bx
        mov ah, 42h
        int 67h
        mov [free0], bx
        ; a buffer with a pattern
        mov di, BUF1
        mov cx, LEN
        xor ax, ax
.f:     mov [di], al
        add al, 7
        inc di
        loop .f
        ; 1: allocate 2 pages, name, search
        mov byte [t], 1
        mov ah, 43h
        mov bx, 2
        int 67h
        call chk
        mov [hnd], dx
        mov [hndp1], dx
        mov [hndp2], dx
        mov [hndp3], dx
        mov [segp1], cs
        mov [segp2], cs
        mov [segp3], cs
        mov ax, 5301h
        mov si, name
        int 67h
        call chk
        mov ax, 5401h
        mov si, name
        int 67h
        call chk
        cmp dx, [hnd]
        call ok
        ; 2: move 20000 bytes memory -> EMS (page 0 offset 100h), back
        mov byte [t], 2
        mov si, desc1
        mov ax, 5700h
        int 67h
        call chk
        mov si, desc2
        mov ax, 5700h
        int 67h
        call chk
        mov si, BUF1
        mov di, BUF2
        mov cx, LEN
        push ds
        pop es
        repe cmpsb
        call ok
        ; 3: reallocate to 4 pages; page 3 written; page 0 still there
        mov byte [t], 3
        mov ah, 51h
        mov dx, [hnd]
        mov bx, 4
        int 67h
        call chk
        mov ax, 4403h                   ; page 3 into window 3
        mov bx, 3
        mov dx, [hnd]
        int 67h
        call chk
        mov ax, [frame]
        add ax, 0C00h
        mov es, ax
        xor di, di
        mov cx, 2000h
        mov ax, 0ABCDh
        rep stosw
        mov ax, 4402h                   ; page 0 into window 2
        xor bx, bx
        mov dx, [hnd]
        int 67h
        call chk
        mov ax, [frame]
        add ax, 800h
        mov es, ax
        mov di, 100h
        mov si, BUF1
        mov cx, 4000h-100h
        repe cmpsb
        call ok
        ; 4: 50h: pages 1 and 3 into windows 0 and 1; page 3 still ABCD
        mov byte [t], 4
        mov ax, 5000h
        mov cx, 2
        mov dx, [hnd]
        mov si, mlist
        int 67h
        call chk
        mov ax, [frame]
        add ax, 400h
        mov es, ax
        cmp word [es:3FFEh], 0ABCDh
        call ok
        ; 5: 4Eh: get the map, change it, set it back
        mov byte [t], 5
        push ds
        pop es
        mov di, map1
        mov ax, 4E00h
        int 67h
        call chk
        mov ax, 4400h                   ; window 0: page 2
        mov bx, 2
        mov dx, [hnd]
        int 67h
        call chk
        mov si, map1
        mov ax, 4E01h
        int 67h
        call chk
        mov ax, [frame]                 ; window 1 has page 3 again
        add ax, 400h
        mov es, ax
        cmp word [es:0], 0ABCDh
        call ok
        ; 6: 58h: four windows from the frame up
        mov byte [t], 6
        push ds
        pop es
        mov di, map1
        mov ax, 5800h
        int 67h
        call chk
        cmp cx, 4
        jne .b6
        mov ax, [frame]
        add ax, 0C00h
        cmp [map1+12], ax
        jne .b6
        cmp word [map1+14], 3
.b6:    call ok
        ; 7: exchange 100 bytes: memory <-> EMS page 0 offset 100h
        mov byte [t], 7
        mov di, BUF2
        mov cx, 100
        mov al, 55h
        push ds
        pop es
        rep stosb
        mov si, desc3
        mov ax, 5701h
        int 67h
        call chk
        mov si, BUF1                    ; BUF2 now has the pattern
        mov di, BUF2
        mov cx, 100
        repe cmpsb
        call ok
        ; 9: 4Fh: save windows 0 and 1, change them, restore; 5001h by segment
        mov byte [t], 9
        mov ax, [frame]
        mov [plist+2], ax
        add ax, 400h
        mov [plist+4], ax
        mov [slist+2], ax               ; 5001h: page 0 at window 1's segment
        push ds
        pop es
        mov si, plist
        mov di, psave
        mov ax, 4F00h
        int 67h
        call chk
        mov ax, 5001h
        mov cx, 1
        mov dx, [hnd]
        mov si, slist
        int 67h
        call chk
        mov ax, [frame]                 ; window 1 now has page 0 (pattern)
        add ax, 400h
        mov es, ax
        mov al, [es:100h]
        cmp al, [BUF1]
        jne .b9
        mov si, psave
        mov ax, 4F01h
        int 67h
        call chk
        cmp word [es:0], 0ABCDh         ; page 3 back in window 1
.b9:    call ok
        ; 10: shrink to 1 page: page 1 is gone, page 0 still there
        mov byte [t], 0Ah
        mov ah, 51h
        mov dx, [hnd]
        mov bx, 1
        int 67h
        call chk
        mov ax, 4401h
        mov bx, 1
        mov dx, [hnd]
        int 67h
        cmp ah, 8Ah
        jne .b10
        mov ax, 4401h
        xor bx, bx
        mov dx, [hnd]
        int 67h
        call chk
        mov ax, [frame]
        add ax, 400h
        mov es, ax
        mov al, [es:100h]
        cmp al, [BUF1]
.b10:   call ok
        ; 8: free
        mov byte [t], 8
        mov ah, 45h
        mov dx, [hnd]
        int 67h
        call chk
        mov ah, 42h                     ; as many free pages as at the start
        int 67h
        cmp bx, [free0]
        call ok
        mov dx, m_all
        cmp byte [nbad], 0
        je .end
        mov dx, m_some
.end:   call pr
        mov ax, 4C00h
        int 21h

; AH = 0 or the test fails
chk:    or ah, ah
        jz .r
        push ax
        mov dx, m_t
        call pr
        mov al, [t]
        xor ah, ah
        call prhex
        mov dx, m_err
        call pr
        pop ax
        mov al, ah
        xor ah, ah
        call prhex
        call crlf
        mov ax, 4C01h
        int 21h
.r:     ret

; ZF set = test t passed
ok:     pushf
        mov dx, m_t
        call pr
        mov al, [t]
        xor ah, ah
        call prhex
        popf
        mov dx, m_pass
        je .p
        inc byte [nbad]
        mov dx, m_fail
.p:     call pr
        ret

pr:     mov ah, 9
        int 21h
        ret
crlf:   mov dx, m_crlf
        jmp pr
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

t       db 0
nbad    db 0
frame   dw 0
hnd     dw 0
free0   dw 0
name    db 'TESTNAME'
desc1   dd LEN                          ; memory BUF1 -> EMS page 0 + 100h
        db 0
        dw 0, BUF1
segp1   dw 0
        db 1
hndp1   dw 0
        dw 100h, 0
desc2   dd LEN                          ; EMS page 0 + 100h -> memory BUF2
        db 1
hndp2   dw 0
        dw 100h, 0
        db 0
        dw 0, BUF2
segp2   dw 0
desc3   dd 100                          ; exchange memory BUF2 <-> EMS
        db 0
        dw 0, BUF2
segp3   dw 0
        db 1
hndp3   dw 0
        dw 100h, 0
mlist   dw 1, 0, 3, 1
plist   dw 2, 0, 0
slist   dw 0, 0
psave   times 20 db 0
map1    times 16 db 0
m_v     db 'EMS version $'
m_t     db 'Test $'
m_err   db ': error $'
m_pass  db ': ok', 13, 10, '$'
m_fail  db ': FAILED', 13, 10, '$'
m_all   db 'EMS 4.0 tests: all OK', 13, 10, '$'
m_some  db 'EMS 4.0 tests: some FAILED', 13, 10, '$'
m_crlf  db 13, 10, '$'
