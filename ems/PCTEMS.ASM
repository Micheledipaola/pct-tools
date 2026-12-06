; PCTEMS.SYS - expanded memory (LIM EMS 4.0) in the IIgs's RAM, for GS Transporter
; (C) 2026 Michele Di Paola - MIT License - github.com/Micheledipaola/pct-tools
;
; CONFIG.SYS:  DEVICE=C:\PCTEMS.SYS
; PCT.CONFIG:  EMS 2048          (KB of IIgs memory; EMS 2048 LOW moves the
;                                 page frame to 9000, see below)
;
; The pages live in the IIgs's memory. PCT.GS gives the page frame: four
; 16 KB windows of the card's RAM (9C00, A000, A400, A800; with LOW
; 9000-9C00). DOS then has 624 KB (576 with LOW). Mapping a page makes
; PCT.GS copy the window's old page back to the IIgs and the new one in.
;
; Up to 16 MB (1024 pages). The resident part grows by 2 bytes a page.
;
; Functions 40h-54h, 57h-5Ah and 5Ch of LIM 4.0. Not there: 55h/56h (map
; and jump/call: 84h) and the operating-system functions 59h/00, 5Bh, 5Dh
; (A4h, access denied). One handle (0) belongs to the system, 1-63 are
; for programs.
;
; Ports (PCT.GS): 2A9 command (0-3 map into window n, 10h INFO, 11h RESET,
; 12h INFO2, 20h-23h window n empty, no copy back), 2AA/2AB page (FFFF =
; none), OUT 2A8 runs it. INFO answers 'P' 'G' in 2AA-2AB and the frame
; segment in 2AE-2AF; INFO2 the page count in 2AA-2AB.
;
; nasm -f bin -o PCTEMS.SYS PCTEMS.ASM

        cpu 8086
        org 0

P_GO    equ 2A8h
P_CMD   equ 2A9h
P_LO    equ 2AAh
P_N     equ 2ACh
P_SEG   equ 2AEh
NH      equ 64                  ; handles 0-63
MAXP    equ 1024                ; pages (16 MB: an AppleSqueezer's 14 MB fit)
FREE    equ 0FFh

; the caller's registers, saved by int67 (BP points at them)
R_AX    equ 0
R_AH    equ 1
R_BX    equ 2
R_CX    equ 4
R_DX    equ 6
R_SI    equ 8
R_DI    equ 10
R_ES    equ 14
R_DS    equ 16

hdr:    dw 0FFFFh, 0FFFFh
        dw 8000h                ; a character device
        dw strat, intr
        db 'EMMXXXX0'           ; at 000Ah: programs look for it there

reqp    dd 0
npages  dw 0
nfree   dw 0
frame   dw 0
curmap  dw 0FFFFh, 0FFFFh, 0FFFFh, 0FFFFh   ; the page in each window

strat:  mov [cs:reqp], bx
        mov [cs:reqp+2], es
        retf

intr:   push ax
        push bx
        push es
        les bx, [cs:reqp]
        cmp byte [es:bx+2], 0
        jne .done
        call init
.done:  or word [es:bx+3], 0100h        ; done
        pop es
        pop bx
        pop ax
        retf

; ------------------------------------------------------------------
; INT 67h: registers saved; DS = ours; handlers read the caller's values
; from the frame and change them there; AH = 0 unless a handler sets it.
int67:  push ds
        push es
        push bp
        push di
        push si
        push dx
        push cx
        push bx
        push ax
        mov bp, sp
        push cs
        pop ds
        cld
        mov byte [bp+R_AH], 0
        mov bl, ah
        sub bl, 40h
        cmp bl, 5Dh-40h
        ja .bad
        xor bh, bh
        shl bx, 1
        mov bx, [ftab+bx]
        mov ax, [bp+R_AX]               ; AL as the caller gave it
        call bx
        jmp .r
.bad:   mov byte [bp+R_AH], 84h
.r:     pop ax
        pop bx
        pop cx
        pop dx
        pop si
        pop di
        pop bp
        pop es
        pop ds
        iret

ftab:   dw f40, f41, f42, f43, f44, f45, f46, f47, f48, fno, fno, f4b, f4c
        dw f4d, f4e, f4f, f50, f51, f52, f53, f54, fno, fno, f57, f58, f59
        dw f5a, fos, f5c, fos

fno:    mov byte [bp+R_AH], 84h         ; not there
        ret
fos:    mov byte [bp+R_AH], 0A4h        ; access denied (operating system)
        ret
err:    mov [bp+R_AH], al               ; status AL
        ret

f40:    ret
f41:    mov ax, [frame]
        mov [bp+R_BX], ax
        ret
f42:    mov ax, [nfree]
        mov [bp+R_BX], ax
        mov ax, [npages]
        mov [bp+R_DX], ax
        ret
f46:    mov byte [bp+R_AX], 40h         ; version 4.0
        ret
f5c:    ret                             ; prepare for warm boot: nothing

; ---- helpers ----
; handle DX open? CF set if not
chkh:   cmp dx, NH
        jae .no
        mov bx, dx
        cmp byte [hused+bx], 0
        je .no
        clc
        ret
.no:    stc
        ret

; logical page BX of handle DX -> CX = its page in the pool; CF if none
findpg: push si
        push ax
        xor si, si
        mov cx, si
.l:     cmp si, [npages]
        jae .no
        cmp [owner+si], dl
        jne .n
        mov ax, si
        shl si, 1
        cmp [lidx+si], bx
        mov si, ax
        jne .n
        mov cx, si
        pop ax
        pop si
        clc
        ret
.n:     inc si
        jmp .l
.no:    pop ax
        pop si
        stc
        ret

; window AL (0-3) <- pool page CX (FFFF: none)
hwmap:  push ax
        push bx
        push dx
        mov bl, al
        xor bh, bh
        shl bx, 1
        cmp [curmap+bx], cx
        je .r                           ; there already
        mov [curmap+bx], cx
        mov dx, P_LO
        push ax
        mov al, cl
        out dx, al
        inc dx
        mov al, ch
        out dx, al
        pop ax
        mov dx, P_CMD
        out dx, al
        mov dx, P_GO
        out dx, al                      ; PCT.GS copies; the V30 waits
.r:     pop dx
        pop bx
        pop ax
        ret

; window AL: empty; its page is not copied back (it has been freed)
hwdrop: push ax
        push bx
        push dx
        mov bl, al
        xor bh, bh
        shl bx, 1
        mov word [curmap+bx], 0FFFFh
        add al, 20h
        mov dx, P_CMD
        out dx, al
        mov dx, P_GO
        out dx, al
        pop dx
        pop bx
        pop ax
        ret

; windows that hold a page of handle DL with logical page >= BX: empty
dropw:  push ax
        push si
        push di
        xor ax, ax
        xor di, di
.w:     mov si, [curmap+di]
        cmp si, 0FFFFh
        je .n
        cmp [owner+si], dl
        jne .n
        shl si, 1
        cmp [lidx+si], bx
        jb .n
        call hwdrop
.n:     inc ax
        add di, 2
        cmp ax, 4
        jb .w
        pop di
        pop si
        pop ax
        ret

; give handle DL pages BX.. up to CX-1 (CX > BX, enough free)
grow:   push si
        push ax
        xor si, si
.l:     cmp bx, cx
        jae .r
        cmp byte [owner+si], FREE
        jne .n
        mov [owner+si], dl
        mov ax, si
        shl si, 1
        mov [lidx+si], bx
        mov si, ax
        inc bx
        dec word [nfree]
.n:     inc si
        jmp .l
.r:     pop ax
        pop si
        ret

; handle DL keeps logical pages below BX, the rest are freed
shrink: push si
        push ax
        call dropw
        xor si, si
.l:     cmp si, [npages]
        jae .r
        cmp [owner+si], dl
        jne .n
        mov ax, si
        shl si, 1
        cmp [lidx+si], bx
        mov si, ax
        jb .n
        mov byte [owner+si], FREE
        inc word [nfree]
.n:     inc si
        jmp .l
.r:     pop ax
        pop si
        ret

; segment AX -> window AL (CF if not a window's start)
segwin: sub ax, [frame]
        jb .no
        test ax, 3FFh
        jnz .no
        mov cl, 10
        shr ax, cl
        cmp ax, 4
        jae .no
        clc
        ret
.no:    stc
        ret

; ---- 43h / 5Ah: allocate BX pages -> DX handle ----
f43:    mov bx, [bp+R_BX]
        mov al, 89h
        or bx, bx
        jz err
        jmp alloc
f5a:    cmp al, 1
        ja f52bad
        mov bx, [bp+R_BX]
alloc:  mov al, 87h
        cmp bx, [npages]
        ja err
        mov al, 88h
        cmp bx, [nfree]
        ja err
        mov al, 85h
        mov si, 1
.h:     cmp byte [hused+si], 0
        je .got
        inc si
        cmp si, NH
        jb .h
        jmp err
.got:   mov byte [hused+si], 1
        mov byte [hsaved+si], 0
        mov dx, si
        mov [bp+R_DX], dx
        call clrname
        mov cx, bx
        shl si, 1
        mov [hpages+si], cx
        xor bx, bx
        jmp grow

; handle DX: name all zeros
clrname: push di
        push ax
        push es
        push ds
        pop es
        mov di, dx
        mov cl, 3
        shl di, cl
        add di, hname
        xor ax, ax
        stosw
        stosw
        stosw
        stosw
        pop es
        pop ax
        pop di
        ret

; ---- 44h: window AL <- logical page BX of handle DX ----
f44:    mov dx, [bp+R_DX]
        mov bx, [bp+R_BX]
        mov ah, al
        mov al, 8Bh
        cmp ah, 3
        ja err
        mov al, 83h
        push bx
        call chkh
        pop bx
        jc err
        mov al, ah
        call mapone
        jc err
        ret

; window AL <- logical page BX (FFFF none) of handle DX; CF + AL error
mapone: mov cx, 0FFFFh
        cmp bx, cx
        je .map
        push si
        mov si, dx
        shl si, 1
        cmp bx, [hpages+si]
        pop si
        jae .bad
        call findpg
        jc .bad
.map:   call hwmap
        clc
        ret
.bad:   mov al, 8Ah
        stc
        ret

; ---- 45h: free handle DX ----
f45:    mov dx, [bp+R_DX]
        mov al, 83h
        call chkh
        jc err
        mov al, 86h
        cmp byte [hsaved+bx], 0
        jne err
        xor bx, bx
        call shrink
        mov si, dx
        shl si, 1
        mov word [hpages+si], 0
        call clrname
        or dx, dx                       ; handle 0 stays open
        jz .r
        mov si, dx
        mov byte [hused+si], 0
.r:     ret

; ---- 47h / 48h: save / restore the windows for handle DX ----
f47:    mov dx, [bp+R_DX]
        mov al, 83h
        call chkh
        jc err
        mov al, 8Dh
        cmp byte [hsaved+bx], 0
        jne err
        mov byte [hsaved+bx], 1
        mov di, bx
        mov cl, 3
        shl di, cl
        add di, hsave
        mov si, curmap
        push ds
        pop es
        movsw
        movsw
        movsw
        movsw
        ret
f48:    mov dx, [bp+R_DX]
        mov al, 83h
        call chkh
        jc err
        mov al, 8Eh
        cmp byte [hsaved+bx], 0
        je err
        mov byte [hsaved+bx], 0
        mov si, bx
        mov cl, 3
        shl si, cl
        add si, hsave
        xor al, al
.c:     mov cx, [si]
        call hwmap
        add si, 2
        inc al
        cmp al, 4
        jb .c
        ret

; ---- 4Bh: open handles -> BX ----
f4b:    call nopen
        mov [bp+R_BX], cx
        ret
nopen:  xor cx, cx
        xor si, si
.l:     cmp byte [hused+si], 0
        je .n
        inc cx
.n:     inc si
        cmp si, NH
        jb .l
        ret

; ---- 4Ch: pages of handle DX -> BX ----
f4c:    mov dx, [bp+R_DX]
        mov al, 83h
        call chkh
        jc err
        shl bx, 1
        mov ax, [hpages+bx]
        mov [bp+R_BX], ax
        ret

; ---- 4Dh: each open handle and its pages -> ES:DI, BX = number ----
f4d:    mov di, [bp+R_DI]
        xor cx, cx
        xor si, si
.l:     cmp byte [hused+si], 0
        je .n
        mov ax, si
        stosw
        mov bx, si
        shl bx, 1
        mov ax, [hpages+bx]
        stosw
        inc cx
.n:     inc si
        cmp si, NH
        jb .l
        mov [bp+R_BX], cx
        ret

; ---- 4Eh: the whole map. 0 get (ES:DI), 1 set (DS:SI), 2 both, 3 size ----
f4e:    cmp al, 3
        jne .n3
        mov byte [bp+R_AX], 8
        ret
.n3:    cmp al, 2
        ja f52bad
        cmp al, 1
        je .set
        push ax
        mov di, [bp+R_DI]
        mov si, curmap
        movsw
        movsw
        movsw
        movsw
        pop ax
        or al, al
        jz .r
.set:   mov es, [bp+R_DS]               ; check, then map
        mov si, [bp+R_SI]
        mov cx, 4
.v:     mov ax, [es:si]
        cmp ax, 0FFFFh
        je .vn
        cmp ax, [npages]
        jae .bad
.vn:    add si, 2
        loop .v
        mov si, [bp+R_SI]
        xor al, al
.s:     mov cx, [es:si]
        call hwmap
        add si, 2
        inc al
        cmp al, 4
        jb .s
.r:     ret
.bad:   mov al, 0A3h
        jmp err

; ---- 4Fh: partial map. 0 get, 1 set, 2 size ----
; get: DS:SI = count, segments; ES:DI <- count, then segment + page each
f4f:    cmp al, 2
        jne .n2
        mov al, 0A3h                    ; more than 4 windows: wrong
        cmp word [bp+R_BX], 4
        ja err
        mov ax, [bp+R_BX]
        shl ax, 1
        shl ax, 1
        add al, 2
        mov [bp+R_AX], al
        ret
.n2:    cmp al, 1
        ja f52bad
        je .set
        push ds
        mov ds, [bp+R_DS]
        mov si, [bp+R_SI]
        mov di, [bp+R_DI]
        lodsw
        mov cx, ax
        pop ds
        mov al, 0A3h
        cmp cx, 4
        ja err
        mov ax, cx
        stosw
        jcxz .r
.g:     push ds
        mov ds, [bp+R_DS]
        lodsw
        pop ds
        push cx
        push ax
        call segwin
        pop dx
        pop cx
        jc .bseg
        xchg ax, dx                     ; the segment, then the page
        stosw
        mov bx, dx
        xor bh, bh
        shl bx, 1
        mov ax, [curmap+bx]
        stosw
        loop .g
.r:     ret
.bseg:  mov al, 8Bh
        jmp err
.set:   mov es, [bp+R_DS]
        mov si, [bp+R_SI]
        mov cx, [es:si]
        add si, 2
        mov al, 0A3h
        cmp cx, 4
        ja err
        jcxz .r
.s:     mov ax, [es:si]
        push cx
        call segwin
        pop cx
        jc .bseg
        mov dx, [es:si+2]
        push cx
        mov cx, dx
        call hwmap
        pop cx
        add si, 4
        loop .s
        ret

; ---- 50h: map several pages of handle DX. CX pairs at DS:SI:
; 0 (logical page, window), 1 (logical page, segment) ----
f50:    cmp al, 1
        ja f52bad
        mov ah, al
        mov dx, [bp+R_DX]
        mov al, 83h
        call chkh
        jc err
        mov cx, [bp+R_CX]
        mov es, [bp+R_DS]
        mov si, [bp+R_SI]
        jcxz .r
.l:     mov bx, [es:si]
        mov di, [es:si+2]
        push cx
        cmp ah, 1
        jne .win
        push bx
        mov bx, ax
        mov ax, di
        call segwin
        mov di, ax
        mov ax, bx
        pop bx
        jc .bseg
        jmp .go
.win:   cmp di, 3
        ja .bseg
.go:    push ax
        mov ax, di
        call mapone
        pop cx                          ; (AH back from the stack)
        mov ah, ch
        pop cx
        jc err
        add si, 4
        loop .l
.r:     ret
.bseg:  pop cx
        mov al, 8Bh
        jmp err

; ---- 51h: handle DX gets BX pages -> BX ----
f51:    mov dx, [bp+R_DX]
        mov al, 83h
        call chkh
        jc err
        mov si, dx
        shl si, 1
        mov cx, [bp+R_BX]
        mov bx, [hpages+si]
        mov al, 87h
        cmp cx, [npages]
        ja err
        cmp cx, bx
        jb .less
        mov ax, cx
        sub ax, bx
        cmp ax, [nfree]
        mov al, 88h
        ja err
        mov [hpages+si], cx
        call grow
        ret
.less:  mov [hpages+si], cx
        mov bx, cx
        call shrink
        ret

; ---- 52h: attribute. 0 get (0 volatile), 1 set (only 0), 2 capability ----
f52:    cmp al, 2
        ja f52bad
        je .cap
        mov dx, [bp+R_DX]
        push ax
        mov al, 83h
        call chkh
        pop ax
        jc .e83
        cmp al, 1
        je .set
.cap:   mov byte [bp+R_AX], 0
        ret
.set:   cmp byte [bp+R_BX], 0
        je .r
        mov al, 91h                     ; non-volatile: not supported
        jmp err
.r:     ret
.e83:   mov al, 83h
        jmp err
f52bad: mov al, 8Fh                     ; no such subfunction
        jmp err

; ---- 53h: handle name. 0 get -> ES:DI, 1 set from DS:SI ----
f53:    cmp al, 1
        ja f52bad
        mov dx, [bp+R_DX]
        push ax
        mov al, 83h
        call chkh
        pop ax
        jc f52.e83
        mov bx, dx
        mov cl, 3
        shl bx, cl
        add bx, hname
        cmp al, 1
        je .set
        mov si, bx
        mov di, [bp+R_DI]
        movsw
        movsw
        movsw
        movsw
        ret
.set:   mov es, [bp+R_DS]               ; a name in use by another: A1h
        mov si, [bp+R_SI]
        call namefind
        jc .free
        cmp ax, dx
        je .free
        mov al, 0A1h
        jmp err
.free:  push ds                         ; copy DS':SI -> our name
        push es
        pop ds
        pop es
        mov di, bx
        movsw
        movsw
        movsw
        movsw
        push es
        pop ds
        ret

; the name at ES:SI: AX = the open handle with it (CF if none, or all zeros)
namefind: push cx
        push di
        push si
        mov ax, [es:si]
        or ax, [es:si+2]
        or ax, [es:si+4]
        or ax, [es:si+6]
        jz .no
        xor ax, ax
.l:     mov di, ax
        cmp byte [hused+di], 0
        je .n
        mov cl, 3
        shl di, cl
        add di, hname
        push si
        push ax
        mov cx, 4
.c:     mov ax, [es:si]
        cmp ax, [di]
        jne .ne
        add si, 2
        add di, 2
        loop .c
        pop ax                          ; all 4 words the same
        pop si
        jmp .hit
.ne:    pop ax
        pop si
.n:     inc ax
        cmp ax, NH
        jb .l
.no:    pop si
        pop di
        pop cx
        stc
        ret
.hit:   pop si
        pop di
        pop cx
        clc
        ret

; ---- 54h: 0 directory -> ES:DI (handle, name), AL = count;
; 1 handle with the name at DS:SI -> DX; 2 number of handles -> BX ----
f54:    cmp al, 2
        ja f52bad
        je .tot
        cmp al, 1
        je .srch
        mov di, [bp+R_DI]
        xor cx, cx
        xor si, si
.l:     cmp byte [hused+si], 0
        je .n
        mov ax, si
        stosw
        push si
        mov bx, si
        mov cl, 3
        shl bx, cl
        lea si, [hname+bx]
        movsw
        movsw
        movsw
        movsw
        pop si
        inc ch
.n:     inc si
        cmp si, NH
        jb .l
        mov [bp+R_AX], ch
        ret
.srch:  mov es, [bp+R_DS]
        mov si, [bp+R_SI]
        mov ax, [es:si]
        or ax, [es:si+2]
        or ax, [es:si+4]
        or ax, [es:si+6]
        mov al, 0A1h
        jz err
        call namefind
        jnc .fnd
        mov al, 0A0h                    ; no handle has that name
        jmp err
.fnd:   mov [bp+R_DX], ax
        ret
.tot:   mov word [bp+R_BX], NH
        ret

; ---- 58h: 0 the windows -> ES:DI (segment, number), CX = 4; 1 CX = 4 ----
f58:    cmp al, 1
        ja f52bad
        mov word [bp+R_CX], 4
        je .r
        mov di, [bp+R_DI]
        mov ax, [frame]
        xor cx, cx
.l:     stosw
        xchg ax, cx
        stosw
        xchg ax, cx
        add ax, 400h
        inc cx
        cmp cx, 4
        jb .l
.r:     ret

; ---- 59h: 1 raw pages: BX free, DX all (0: operating system only) ----
f59:    cmp al, 1
        ja f52bad
        jne fos
        jmp f42

; ---- 57h: move (0) or exchange (1) a region; descriptor at DS:SI ----
;  +0 length (dword), +4 source type (0 memory, 1 EMS), +5 handle,
;  +7 offset, +9 segment or page; +11.. the same for the destination
f57:    cmp al, 1
        ja f52bad
        mov [mx_op], al
        mov es, [bp+R_DS]
        mov si, [bp+R_SI]
        mov ax, [es:si]
        mov dx, [es:si+2]
        mov [mx_len], ax
        mov [mx_len+2], dx
        mov al, 96h                     ; up to 1 MB
        cmp dx, 10h
        ja err
        jb .lok
        cmp word [mx_len], 0
        jne err
.lok:   mov di, mx_s                    ; both ends -> mx_s, mx_d
        call mxend
        jc err
        add si, 7
        mov di, mx_d
        call mxend
        jc err
        mov ax, [curmap]                ; windows 0 and 1 are borrowed
        mov [mx_w0], ax
        mov ax, [curmap+2]
        mov [mx_w1], ax
.loop:  mov ax, [mx_len]
        or ax, [mx_len+2]
        jnz .more
        jmp .done
.more:  mov cx, 4000h                   ; n = the least of what is left
        cmp word [mx_len+2], 0
        jne .c1
        cmp cx, [mx_len]
        jbe .c1
        mov cx, [mx_len]
.c1:    mov di, mx_s
        call mxroom
        mov di, mx_d
        call mxroom
        mov [mx_n], cx
        mov di, mx_s                    ; source -> DS:SI (via window 0)
        xor al, al
        call mxptr
        jc .bad
        mov [mx_sp], bx
        mov [mx_sp+2], es
        mov di, mx_d                    ; destination -> window 1, or the
        mov ax, [mx_s+1]                ; source's window if the same page
        cmp byte [mx_s], 1
        jne .w1
        cmp byte [mx_d], 1
        jne .w1
        cmp ax, [mx_d+1]
        jne .w1
        mov ax, [mx_s+5]
        cmp ax, [mx_d+5]
        jne .w1
        mov bx, [mx_d+3]
        mov es, [frame]
        jmp .w2
.w1:    mov al, 1
        call mxptr
        jc .bad
.w2:    mov di, bx
        mov cx, [mx_n]
        push ds
        lds si, [mx_sp]
        cmp byte [cs:mx_op], 0
        jne .xch
        rep movsb
        jmp .cd
.xch:   mov al, [si]
        xchg al, [es:di]
        mov [si], al
        inc si
        inc di
        loop .xch
.cd:    pop ds
        mov cx, [mx_n]
        mov di, mx_s
        call mxadv
        mov di, mx_d
        call mxadv
        sub [mx_len], cx
        sbb word [mx_len+2], 0
        jmp .loop
.bad:   push ax
        call .rest
        pop ax
        jmp err
.done:  call .rest
        ret
.rest:  xor al, al
        mov cx, [mx_w0]
        call hwmap
        mov al, 1
        mov cx, [mx_w1]
        call hwmap
        ret

; one end of the region at ES:SI+4 -> DS:DI (type, handle, offset, page/seg)
; checked: CF + AL error
mxend:  mov al, [es:si+4]
        mov [di], al
        mov ax, [es:si+5]
        mov [di+1], ax
        mov ax, [es:si+7]
        mov [di+3], ax
        mov ax, [es:si+9]
        mov [di+5], ax
        cmp byte [di], 1
        ja .type
        je .ems
        mov ax, [di+3]                  ; memory: offset below 16
        mov dx, ax
        and word [di+3], 0Fh
        mov cl, 4
        shr dx, cl
        add [di+5], dx
        clc
        ret
.ems:   mov dx, [di+1]                  ; EMS: handle, offset, page
        mov al, 83h
        call chkh
        jc .e
        mov al, 95h
        cmp word [di+3], 3FFFh
        ja .e
        shl bx, 1
        mov ax, [hpages+bx]
        cmp [di+5], ax
        mov al, 8Ah
        jae .e
.ok:    clc
        ret
.type:  mov al, 98h
.e:     stc
        ret

; CX = the least of CX and the room left in this end's page (EMS)
mxroom: cmp byte [di], 1
        jne .r
        mov ax, 4000h
        sub ax, [di+3]
        cmp cx, ax
        jbe .r
        mov cx, ax
.r:     ret

; this end -> ES:BX; an EMS end is mapped into window AL. CF + AL error
mxptr:  cmp byte [di], 1
        je .ems
        mov ax, [di+3]                  ; memory: segment:offset normalized
        mov bx, ax
        and bx, 0Fh
        mov cl, 4
        shr ax, cl
        add ax, [di+5]
        mov es, ax
        clc
        ret
.ems:   push dx
        mov dx, [di+1]
        mov bx, [di+5]
        call mapone
        pop dx
        jc .r
        mov ah, al
        mov al, 0
        xchg al, ah                     ; AX = window
        mov cl, 10
        shl ax, cl
        add ax, [frame]
        mov es, ax
        mov bx, [di+3]
        clc
.r:     ret

; this end moves on by CX bytes
mxadv:  mov ax, [di+3]
        add ax, cx
        cmp byte [di], 1
        jne .mem
        cmp ax, 4000h
        jb .s
        sub ax, 4000h
        inc word [di+5]
.s:     mov [di+3], ax
        ret
.mem:   mov [di+3], ax                  ; normalized again by mxptr
        mov ax, [di+3]
        mov bx, ax
        and word [di+3], 0Fh
        push cx
        mov cl, 4
        shr bx, cl
        pop cx
        add [di+5], bx
        ret

mx_op   db 0
mx_len  dw 0, 0
mx_n    dw 0
mx_sp   dw 0, 0
mx_w0   dw 0
mx_w1   dw 0
mx_s    db 0, 0, 0, 0, 0, 0, 0
mx_d    db 0, 0, 0, 0, 0, 0, 0

hused   db 1                            ; handle 0: the system's, always open
        times NH-1 db 0
hsaved  times NH db 0
hpages  times NH dw 0
hsave   times NH*4 dw 0
hname   times NH*8 db 0
owner   times MAXP db FREE              ; each page's handle
; each page's number in its handle: 2 bytes a page, as many pages as
; PCT.GS has; it is the last thing that stays, over the INIT code
lidx:

; ------------------------------------------------------------------
; INIT (from here on given back to DOS)
init:   push cx
        push dx
        push si
        push di
        push ds
        push cs
        pop ds
        mov dx, m_hello
        mov ah, 9
        int 21h
        mov dx, P_LO                    ; INFO
        xor al, al
        out dx, al
        inc dx
        out dx, al
        mov dx, P_CMD
        mov al, 10h
        out dx, al
        mov dx, P_GO
        out dx, al
        mov dx, P_LO
        in al, dx
        cmp al, 'P'
        jne .nopc
        inc dx
        in al, dx
        cmp al, 'G'
        jne .nopc
        mov dx, P_SEG
        in al, dx
        mov ah, al
        inc dx
        in al, dx
        xchg al, ah
        mov [frame], ax
        mov dx, P_CMD                   ; INFO2: the page count in 2AA-2AB
        mov al, 12h                     ; (on a real card 2AC-2AD read FF)
        out dx, al
        mov dx, P_GO
        out dx, al
        mov dx, P_LO
        in al, dx
        mov cl, al
        inc dx
        in al, dx
        mov ch, al
        mov dx, m_noems
        jcxz .fail
        cmp cx, MAXP
        jbe .n
        mov cx, MAXP
.n:     mov [npages], cx
        mov [nfree], cx
        int 12h                         ; DOS's memory must end below
        mov cl, 6
        shl ax, cl
        mov dx, m_over
        cmp ax, [frame]
        ja .fail
        mov dx, P_CMD                   ; RESET: all windows empty
        mov al, 11h
        out dx, al
        mov dx, P_GO
        out dx, al
        xor ax, ax                      ; INT 67h
        mov es, ax
        cli
        mov word [es:67h*4], int67
        mov [es:67h*4+2], cs
        sti
        mov ax, [npages]
        mov cl, 4
        shl ax, cl
        call prdec
        mov dx, m_ok
        mov ah, 9
        int 21h
        mov ax, [frame]
        call prhex
        mov dx, m_crlf
        mov ah, 9
        int 21h
        les bx, [reqp]
        mov ax, [npages]                ; what stays: up to lidx's end
        shl ax, 1
        add ax, lidx
        mov word [es:bx+14], ax
        mov [es:bx+16], cs
        mov word [es:bx+3], 0
        jmp .r
.nopc:  mov dx, m_nopc
.fail:  mov ah, 9
        int 21h
        mov si, m_name2                 ; no longer EMMXXXX0
        mov di, hdr+10
        push cs
        pop es
        mov cx, 8
        cld
        rep movsb
        les bx, [reqp]
        mov word [es:bx+14], int67      ; only the header and its entries stay
        mov [es:bx+16], cs
        mov word [es:bx+3], 0
.r:     pop ds
        pop di
        pop si
        pop dx
        pop cx
        ret

; AX in decimal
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

; AX in hex, 4 digits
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

m_hello db 'PCTEMS 1.0 - expanded memory (LIM EMS 4.0) for GS Transporter', 13, 10
        db '(C) 2026 Michele Di Paola - MIT License', 13, 10, '$'
m_ok    db 'K of expanded memory in the IIgs, page frame at $'
m_crlf  db 13, 10, '$'
m_nopc  db 'PCTEMS: GS Transporter is not running here (or is older than 0.5): no EMS.', 13, 10, '$'
m_noems db 'PCTEMS: GS Transporter has no EMS memory. Put a line like EMS AUTO', 13, 10
        db 'in GST.CONFIG (or key 8 in the settings), then start GS Transporter again.', 13, 10, '$'
m_over  db 'PCTEMS: DOS uses the memory of the page frame: not installed.', 13, 10, '$'
m_name2 db 'PCTEMS$$'
