; COGSTEST.COM - step-by-step test of a CoGS card through the Ether
; bridge (PCT.GS: ETHER n in PCT.CONFIG; AEPC: the ETHER driver).
; Prints the registers, flushes as the Technical Reference says, sends
; PING and NETINFO and shows the bytes that come back.
; (C) 2026 Michele Di Paola - MIT License
; nasm -f bin -o COGSTEST.COM COGSTEST.ASM
        cpu 8086
        org 100h
P_SLOT  equ 316h
C_DATA  equ 300h
C_STAT  equ 301h
C_RXLO  equ 302h
C_RXHI  equ 303h
C_CTL   equ 304h
C_ID    equ 305h
C_VER   equ 306h
C_SYNC  equ 30Ah

start:  mov dx, m_hello
        call puts
        mov dx, P_SLOT
        mov si, m_slot
        call show
        mov dx, C_ID
        mov si, m_id
        call show
        mov dx, C_VER
        mov si, m_ver
        call show
        mov dx, C_STAT
        mov si, m_stat
        call show
        mov dx, C_SYNC
        mov si, m_sync
        call show
        call count
        ; flush host->card and wait for SYNC to move
        mov dx, C_SYNC
        in al, dx
        mov [sync0], al
        mov dx, C_CTL
        mov al, 08h
        out dx, al
        xor cx, cx
.sw:    mov dx, C_SYNC
        in al, dx
        cmp al, [sync0]
        jne .sd
        inc cx
        cmp cx, 30000
        jb .sw
.sd:    mov [loops], cx
        push ax
        mov dx, m_flush
        call puts
        pop ax
        call hex8
        mov dx, m_after
        call puts
        mov ax, [loops]
        call hex16
        call crlf
        mov dx, C_CTL
        mov al, 04h
        out dx, al
        call count
        ; PING
        mov dx, m_ping
        call puts
        mov al, 00h
        call send3
        call reply
        ; NETINFO
        mov dx, m_net
        call puts
        mov al, 08h
        call send3
        call reply
        mov dx, m_done
        call puts
        mov ax, 4C00h
        int 21h

; AL = opcode: writes opcode, 0, 0 (no payload)
send3:  mov dx, C_DATA
        out dx, al
        xor al, al
        out dx, al
        out dx, al
        ret

; waits for bytes (STATUS bit 7), prints up to 40 of them and the count
reply:  xor cx, cx
.w:     mov dx, C_STAT
        in al, dx
        test al, 80h
        jnz .got
        inc cx
        cmp cx, 30000
        jb .w
        mov dx, m_none
        call puts
        call count
        ret
.got:   push cx
        mov dx, m_wait
        call puts
        pop ax
        call hex16
        call crlf
        mov byte [n], 0
.r:     mov dx, C_STAT
        in al, dx
        test al, 80h
        jz .e
        mov dx, C_DATA
        in al, dx
        call hex8
        mov dl, ' '
        mov ah, 2
        int 21h
        inc byte [n]
        cmp byte [n], 40
        jb .r
.e:     call crlf
        call count
        ret

; prints the RX count (RXLO then RXHI)
count:  mov dx, m_rx
        call puts
        mov dx, C_RXLO
        in al, dx
        mov bl, al
        mov dx, C_RXHI
        in al, dx
        mov ah, al
        mov al, bl
        call hex16
        call crlf
        ret

; DX = port, SI = label
show:   push dx
        mov dx, si
        call puts
        pop dx
        in al, dx
        call hex8
        call crlf
        ret

puts:   mov ah, 9
        int 21h
        ret
crlf:   mov dx, m_crlf
        jmp puts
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

sync0   db 0
n       db 0
loops   dw 0
m_hello db 'COGSTEST: the CoGS card through the Ether bridge', 13, 10, '$'
m_slot  db 'slot (316)      $'
m_id    db 'ID (305, A2)    $'
m_ver   db 'VERSION (306)   $'
m_stat  db 'STATUS (301)    $'
m_sync  db 'SYNC (30A)      $'
m_rx    db 'bytes queued    $'
m_flush db 'flush: SYNC now $'
m_after db ' after loops $'
m_ping  db 'PING (00 00 00), want 80 04 00 ...', 13, 10, '$'
m_net   db 'NETINFO (08 00 00), want 88 ...', 13, 10, '$'
m_wait  db 'reply after loops $'
m_none  db 'no reply', 13, 10, '$'
m_done  db 'done.', 13, 10, '$'
m_crlf  db 13, 10, '$'
