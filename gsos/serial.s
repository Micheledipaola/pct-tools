* ---------------- printer (LPT1) and serial port (COM1) ----------------
* LPT1 (3BC data, 3BD status, 3BE control): a byte goes out when the PC
* raises the strobe (3BE bit 0). It goes to a ring; the main loop writes
* it to a file (PRINTER path) or to the IIgs printer port (PRINTER PORT1
* baud). The status (3BD) reads "busy" while the ring is nearly full, so
* the BIOS waits. With PRINTER OFF it reads "not selected, error".
* COM1 (3F8-3FF): an 8250 on one of the IIgs serial ports (COM1 PORT2 =
* the modem port, COM1 PORT1 = the printer port): the PC's divisor sets
* the speed (115200 / divisor, as on a PC), data both ways through rings,
* IRQ 4 when a byte comes in (with OUT2 and IER bit 0) and when the
* transmitter is free (IER bit 1). The IIgs ports are the Z8530 SCC,
* driven directly and polled: channel A = port 1 (printer), channel B =
* port 2 (modem). Nothing else may use the port meanwhile (AppleTalk).

SCCCMD   = $E0C038              ; + 0 channel B, + 1 channel A
SCCDAT   = $E0C03A

* ---- port traps (mx %11) ----
         mx %11
lptwr    lda acc_port
         cmp #$BC
         bne :ctl
         lda acc_val
         sta lp_data
         rts
:ctl     cmp #$BE
         beq :strobe
         rts
:strobe  lda lp_ctl             ; strobe: bit 0 from 0 to 1
         and #$01
         bne :keep
         lda acc_val
         and #$01
         beq :keep
         lda lp_mode
         beq :keep
         cmp #1                 ; a file: CR LF -> CR, as IIgs text
         bne :put
         lda lp_data
         cmp #$0A
         bne :put
         lda lp_prev
         cmp #$0D
         beq :keep2
:put     lda lp_data
         ldx lp_in
         sta lpbuf,x
         inx
         cpx lp_out
         beq :keep              ; full (the PC should have waited)
         stx lp_in
:keep2   lda lp_data
         sta lp_prev
:keep    lda acc_val
         sta lp_ctl
* reads: data back, the status, the control bits
lptrd    lda acc_port
         cmp #$BC
         bne :s
         lda lp_data
         rts
:s       cmp #$BD
         beq lpsval
         cmp #$BE
         bne :ff
         lda lp_ctl
         ora #$E0
         rts
:ff      lda #$FF
         rts

* the status byte, also kept in the dual-ported RAM
lpstat   jsr lpsval
         stal DUALRAM+$3BD
         rts
lpsval   lda lp_mode
         bne :on
         lda #$C0               ; not selected, error: nothing there
         bra :w
:on      lda lp_out             ; free = out - in - 1
         clc
         sbc lp_in
         cmp #16
         lda #$D8               ; ready (bits 0-2 low: AE's INT 17h does
         bcs :w
         lda #$58               ; busy        not mask them off)
:w       rts

c1wr     lda c1_on
         bne :on
         rts
:on      lda acc_port
         sec
         sbc #$F8
         tax
         lda acc_val
         cpx #0
         beq :thr
         cpx #1
         beq :ier
         cpx #3
         beq :lcr
         cpx #4
         beq :mcr
         cpx #7
         beq :scr
         rts
:thr     bit c1_lcr
         bpl :tx
         sta c1_dll
         inc c1_baud
         rts
:tx      ldx c1_tin             ; to the transmit ring
         sta c1tx,x
         inx
         cpx c1_tout
         beq :tf
         stx c1_tin
:tf      stz c1_thre            ; the THRE interrupt comes again when free
         jmp c1thre
:ier     bit c1_lcr
         bmi :dlm
         and #$0F
         sta c1_ier
         jsr c1thre
         jmp c1rxirq
:dlm     sta c1_dlm
         inc c1_baud
         rts
:lcr     sta c1_lcr
         rts
:mcr     and #$1F
         sta c1_mcr
         jsr c1thre
         jmp c1rxirq
:scr     sta c1_scr
         rts

* THRE interrupt if enabled and the transmit ring has room
c1thre   lda c1_ier
         and #$02
         beq :r
         lda c1_tout
         clc
         sbc c1_tin
         cmp #8
         bcc :r
         lda #1
         sta c1_thre
         jmp c1irq
:r       rts

* data-ready interrupt if enabled and something has come in
c1rxirq  lda c1_ier
         and #$01
         beq :r
         lda c1_rin
         cmp c1_rout
         beq :r
         jmp c1irq
:r       rts

* IRQ 4, if the PC opened OUT2 (MCR bit 3) as PC programs do
c1irq    lda c1_mcr
         and #$08
         beq :r
         lda pic_irr
         ora #$10
         sta pic_irr
:r       rts

c1rd     lda c1_on
         bne :on
         lda #$FF               ; no UART
         rts
:on      lda acc_port
         sec
         sbc #$F8
         tax
         cpx #0
         beq :rbr
         cpx #1
         beq :ier
         cpx #2
         beq :iir
         cpx #3
         beq :lcr
         cpx #4
         beq :mcr
         cpx #5
         beq :lsr
         cpx #6
         bne *+5
         jmp :msr
         lda c1_scr
         rts
:rbr     bit c1_lcr
         bpl :rx
         lda c1_dll
         rts
:rx      ldx c1_rout
         cpx c1_rin
         beq :none
         lda c1rx,x
         sta c1_last
         inx
         stx c1_rout
         jsr c1rxirq            ; more waiting: IRQ 4 again
         lda c1_last
         rts
:none    lda c1_last
         rts
:ier     bit c1_lcr
         bpl :ie
         lda c1_dlm
         rts
:ie      lda c1_ier
         rts
:iir     lda c1_ier             ; received data first
         and #$01
         beq :i2
         lda c1_rin
         cmp c1_rout
         beq :i2
         lda #$04
         rts
:i2      lda c1_thre
         beq :i3
         stz c1_thre
         lda c1_ier
         and #$02
         beq :i3
         lda #$02
         rts
:i3      lda #$01
         rts
:lcr     lda c1_lcr
         rts
:mcr     lda c1_mcr
         rts
:lsr     lda #$60               ; transmitter free unless the ring is full
         sta c1_tmp
         lda c1_tout
         clc
         sbc c1_tin
         bne :l1
         stz c1_tmp
:l1      lda c1_rin
         cmp c1_rout
         beq :l2
         lda c1_tmp
         ora #$01               ; data ready
         rts
:l2      lda c1_tmp
         rts
:msr     lda #$B0               ; CTS, DSR, DCD
         rts
         mx %00

* ---- main loop ----
sersvc   jsr lpsvc
         jmp c1svc

* the printer ring: to the file or to the printer port
lpsvc    lda lp_in
         cmp lp_out
         bne :data
         lda lp_open            ; idle 5 s: close the file, so that it
         beq :r                 ; is complete if the IIgs is turned off
         lda tnow
         sec
         sbc lp_tick
         cmp #300
         bcc :r
         jmp lpclose
:r       rts
:data    lda tnow
         sta lp_tick
         lda lp_mode
         cmp #2
         beq :port
         lda lp_open            ; a file
         bne :wr
         jsr lpopen
         bcc :wr
         stz lp_mode            ; it cannot be opened: printer off
         jmp lpstat16
:wr      sep #$30               ; the ring -> the 32 KB buffer
         ldx lp_out
         ldy #0
:cp      cpx lp_in
         beq :cd
         lda lpbuf,x
         sta [4],y
         inx
         iny
         bra :cp
:cd      stx lp_out
         rep #$30
         tya
         and #$00FF
         sta lpw_req
         lda 4
         sta lpw_buf
         lda 6
         sta lpw_buf+2
         lda lp_ref
         sta lpw_ref
         GSOS $2013;lpwp        ; WriteGS
         jmp lpstat16
:port    ldx #1                 ; the printer port, up to 32 bytes now
         ldy #32
:pl      jsr scctxok
         bcc :pd
         sep #$20
         phx
         ldx lp_out
         lda lpbuf,x
         inc lp_out
         plx
         jsr sccput
         rep #$20
         dey
         beq :pd
         lda lp_in
         cmp lp_out
         bne :pl
:pd      jmp lpstat16

* lpstat from the main loop
lpstat16 php
         sei
         jsr claim
         sep #$30
         jsr lpstat
         rep #$30
         plp
         rts

* the file: created if it is not there, written at its end
lpopen   GSOS $2001;lpcrp       ; CreateGS (an error if it is there: fine)
         GSOS $2010;lpop        ; OpenGS
         bcs :r
         lda lpop_ref
         sta lp_ref
         sta lpe_ref
         sta lpm_ref
         sta lpc_ref
         GSOS $2019;lpep        ; GetEOFGS
         lda lpe_eof
         sta lpm_pos
         lda lpe_eof+2
         sta lpm_pos+2
         GSOS $2016;lpmp        ; SetMarkGS
         lda #1
         sta lp_open
         clc
:r       rts

lpclose  lda lp_open
         beq :r
         GSOS $2014;lpcp        ; CloseGS
         stz lp_open
:r       rts

* COM1: speed changes, received bytes in, ring bytes out
c1svc    lda c1_on
         bne :on
         rts
:on      ldx c1_ch
         lda c1_baud
         beq :rx
         stz c1_baud
         lda c1_dlm             ; time constant = divisor - 2
         and #$00FF
         xba
         sta c1_tmp
         lda c1_dll
         and #$00FF
         ora c1_tmp
         sec
         sbc #2
         bcs :tc
         lda #0
:tc      jsr sccinit
:rx      ldx c1_ch              ; everything the SCC holds
         ldy #8
:rl      jsr sccrxok
         bcc :tx
         jsr sccget             ; A = the byte (8-bit)
         sep #$30
         ldx c1_rin
         sta c1rx,x
         inx
         cpx c1_rout
         beq :full              ; ring full: the byte is lost
         stx c1_rin
:full    php
         sei
         jsr c1rxirq
         plp
         rep #$30
         ldx c1_ch
         dey
         bne :rl
:tx      ldx c1_ch
         ldy #16
:tl      lda c1_tin
         cmp c1_tout
         beq :td
         jsr scctxok
         bcc :td
         sep #$20
         phx
         ldx c1_tout
         lda c1tx,x
         inc c1_tout
         plx
         jsr sccput
         rep #$20
         dey
         bne :tl
:td      sep #$30               ; room again: the THRE interrupt
         php
         sei
         lda c1_thre
         bne :t1
         jsr c1thre
:t1      plp
         rep #$30
         rts

* ---- the Z8530 (X = 0 channel B / modem, 1 channel A / printer) ----
* each access with interrupts off: the register pointer is shared
* C set if the transmitter is empty
scctxok  php
         sei
         sep #$20
         lda #0
         stal SCCCMD,x
         ldal SCCCMD,x
         rep #$20
         plp
         and #$0004
         cmp #$0004
         rts

* C set if a byte has come in
sccrxok  php
         sei
         sep #$20
         lda #0
         stal SCCCMD,x
         ldal SCCCMD,x
         rep #$20
         plp
         and #$0001
         cmp #$0001
         rts

* A (8-bit, mx %10 caller) -> the channel's data register
         mx %10
sccput   stal SCCDAT,x
         rts
         mx %00

* the channel's data register -> A (8-bit, upper byte 0)
sccget   sep #$20
         ldal SCCDAT,x
         rep #$20
         and #$00FF
         rts

* set the channel up: 8 data bits, 1 stop, no parity, x16 clock from
* the baud rate generator (3.6864 MHz), A = time constant
sccinit  sta sc_tc
         stx sc_ch
         php
         sei
         sep #$20
         ldy #0
:l       lda scctab,y
         cmp #$FF
         beq :e
         stal SCCCMD,x
         iny
         lda scctab,y
         cmp #$FE               ; $FE / $FD: the time constant
         bne :v
         lda sc_tc
         bra :v2
:v       cmp #$FD
         bne :v2
         lda sc_tc+1
:v2      stal SCCCMD,x
         iny
         bra :l
:e       rep #$20
         plp
         rts
scctab   dfb 4,$44              ; x16, 1 stop, no parity
         dfb 3,$C0              ; receive 8 bits, off
         dfb 5,$E2              ; DTR, send 8 bits, RTS, off
         dfb 11,$50             ; clocks from the baud rate generator
         dfb 12,$FE
         dfb 13,$FD
         dfb 14,$00
         dfb 14,$01             ; generator on (from RTxC)
         dfb 3,$C1              ; receive on
         dfb 5,$EA              ; send on
         dfb 1,$00              ; no interrupts from this channel
         dfb 15,$00
         dfb $FF

* baud -> time constant (115200 / baud - 2); unknown: 9600
baudtc   ldx #0
:l       lda tctab,x
         beq :d
         cmp sc_baud
         beq :f
         inx
         inx
         inx
         inx
         bra :l
:f       lda tctab+2,x
         rts
:d       lda #10
         rts
tctab    dw 300,382,600,190,1200,94,2400,46,4800,22,9600,10
         dw 19200,4,38400,1,57600,0,0

* start: the status byte and the ports
serinit  jsr lpstat16
         lda lp_mode
         cmp #2
         bne :c
         lda lp_baud
         sta sc_baud
         jsr baudtc
         ldx #1
         jsr sccinit
:c       lda c1_on
         beq :r
         lda #10                ; 9600 until the PC sets its divisor
         ldx c1_ch
         jsr sccinit
:r       rts

* ---- data ----
lp_mode  dw 1                   ; 0 off, 1 file, 2 printer port
lp_baud  dw 9600
lp_data  dw 0
lp_ctl   dw 0
lp_in    dw 0
lp_out   dw 0
lp_prev  dw 0
lp_open  dw 0
lp_ref   dw 0
lp_tick  dw 0
lp_path  dw lpp_e-lpp_s
lpp_s    asc '1:LPT1.TXT'
lpp_e    ds 100
c1_on    dw 0
c1_ch    dw 0                   ; 0 port 2 (modem), 1 port 1 (printer)
c1_ier   dw 0
c1_lcr   dw 0
c1_mcr   dw 0
c1_dll   dw 12
c1_dlm   dw 0
c1_scr   dw 0
c1_thre  dw 0
c1_baud  dw 0
c1_last  dw 0
c1_tmp   dw 0
c1_rin   dw 0
c1_rout  dw 0
c1_tin   dw 0
c1_tout  dw 0
sc_tc    dw 0
sc_ch    dw 0
sc_baud  dw 0
lpcrp    dw 3                   ; CreateGS, a text file
         adrl lp_path
         dw $C3
         dw $04
lpop     dw 3                   ; OpenGS for writing
lpop_ref dw 0
         adrl lp_path
         dw 2
lpep     dw 2                   ; GetEOFGS
lpe_ref  dw 0
lpe_eof  adrl 0
lpmp     dw 3                   ; SetMarkGS
lpm_ref  dw 0
         dw 0
lpm_pos  adrl 0
lpwp     dw 4                   ; WriteGS
lpw_ref  dw 0
lpw_buf  adrl 0
lpw_req  adrl 0
         adrl 0
lpcp     dw 1                   ; CloseGS
lpc_ref  dw 0
lpbuf    ds 256
c1rx     ds 256
c1tx     ds 256
