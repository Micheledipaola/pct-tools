* GS Transporter - the mouse: the IIgs's ADB mouse given to the PC as a
* Mouse Systems serial mouse on COM2 (an 8250 at 2F8-2FF, IRQ 3) and as a
* Microsoft InPort bus mouse (23C-23F, IRQ 2), as AE's MOUSECOM and MOUSE
* drivers do under ProDOS. The PC's driver picks the one it knows.
* Part of pctgs.s (put); mx %00 unless said.
         mx %00

* ---------------- the mouse: a Mouse Systems mouse on COM2 ----------------
* As AE's MOUSECOM driver: the IIgs mouse is read relative to the centre
* of its range and put back there; a change becomes a 5-byte Mouse
* Systems packet ($87 less the buttons, X, Y up, 0, 0), handed to the PC
* by an 8250 at 2F8-2FE, one byte per IRQ 3.

MCENTER  = 512

mouseinit pea 0                 ; InitMouse: search for the mouse
         TOOL $1803
         pea 1                  ; SetMouse: on, no interrupts
         TOOL $1903
         pea 0                  ; ClampMouse 0-1023 both ways
         pea 1023
         pea 0
         pea 1023
         TOOL $1C03
         jsr mhome
         lda #5
         sta m_idx              ; no packet
         lda #1
         sta m_iir
         rts

mhome    pea MCENTER            ; PosMouse to the centre
         pea MCENTER
         TOOL $1E03
         rts

* every pass of the main loop: a packet being sent keeps IRQ 3 coming;
* otherwise, once a tick, the mouse is read
mousepoll lda m_idx
         cmp #5
         beq :read0
         sep #$20
         lda #1                 ; data ready
         sta m_dr
         lda m_ier              ; receive interrupt on, OUT2 on, none pending
         and #$01
         beq :r8
         lda m_mcr
         and #$08
         beq :r8
         lda m_iir
         cmp #1
         bne :r8
         lda #4
         sta m_iir
         lda pic_irr
         ora #$08
         sta pic_irr
:r8      rep #$20
         rts
:read0   lda ip_use             ; the bus mouse is in use: the movement is
         and #$00FF             ; its own, even with a serial driver loaded
         bne :rq
:read    lda m_mcr              ; no packets until the PC's driver has
         and #$0008             ; the 8250 on (OUT2 and the receive
         beq :rq                ; interrupt): the bus mouse may be the
         lda m_ier              ; one in use
         and #$0001
         bne :rd
:rq      rts
:rd      jsr mrd                ; the ADB mouse, then a packet if there
         lda m_ax               ; is news
         ora m_ay
         bne :mv
         sep #$20
         jsr mscbyte
         rep #$20
         and #$00FF
         cmp m_last
         bne :mv
         rts
:mv      lda m_ax               ; this packet: up to +-127, the rest waits
         jsr clamp8
         sta m_dx
         jsr sext8
         eor #$FFFF
         inc a
         clc
         adc m_ax
         sta m_ax
         lda m_ay
         jsr clamp8
         sta m_dy
         jsr sext8
         eor #$FFFF
         inc a
         clc
         adc m_ay
         sta m_ay
         sep #$20
         lda #0                 ; Mouse Systems: up is positive
         sec
         sbc m_dy
         sta m_dy
         jsr mscbyte            ; sync byte, buttons active low
         sta m_pkt
         stz m_press            ; a click shorter than a packet still counts
         lda m_dx
         sta m_pkt+1
         lda m_dy
         sta m_pkt+2
         stz m_pkt+3
         stz m_pkt+4
         lda m_pkt
         sta m_last
         rep #$20
         stz m_idx
         rts

* mscbyte (mx %11): a Mouse Systems packet's first byte: $87, less 4 for
* the left button, less 1 for the right one (pressed now or since the last
* packet)
         mx %11
mscbyte  lda m_btn
         ora m_press
         sta m_bb
         lda #$87
         lsr m_bb
         bcc :n1
         and #$FB
:n1      lsr m_bb
         bcc :n2
         and #$FE
:n2      rts
         mx %00

* the ADB mouse straight from the hardware: $C027 bit 7 = data, bit 1 =
* the Y byte is next; $C024 = 7-bit delta, bit 7 of the Y byte = button up.
* Called often; the deltas add up in m_ax, m_ay; a press stays in m_press
* until sent.
mrd      php
         sep #$30
         mx %11
         ldal $E0C027
         bpl :r
         and #$02
         bne :y
         ldal $E0C024           ; X
         jsr :d
         rep #$20
         mx %00
         clc
         adc m_ax
         sta m_ax
         sep #$20
         mx %11
         ldal $E0C027
         bpl :r
:y       ldal $E0C024           ; Y and the button
         pha
         jsr :d
         rep #$20
         mx %00
         clc
         adc m_ay
         sta m_ay
         sep #$20
         mx %11
         pla
         bmi :up
         lda m_btn              ; held: it stays the button it began as
         bne :r
         ldal $E0C025           ; with Open Apple held: the right button
         bmi :rt
         lda #1
         bra :bs
:rt      lda #2
:bs      sta m_btn
         tsb m_press
         bra :r
:up      stz m_btn
:r       plp
         rts
:d       and #$7F               ; 7-bit signed -> 16-bit; slow moves
         rep #$20               ; as they come (precise), quicker ones
         mx %00                 ; doubled (an ADB mouse counts half as
         and #$007F             ; finely as a PC mouse)
         cmp #$0040
         bcc :p
         ora #$FF80
         cmp #$FFFE             ; -2, -1
         bcs :sc
         asl
         bra :sc
:p       cmp #3                 ; 0, 1, 2
         bcc :sc
         asl
:sc      sep #$20
         mx %11
         rts
         mx %00

* mlate: just before the packet's second movement (bytes 3 and 4) goes to
* the PC, what the mouse did since the first one (bytes 1 and 2): a packet
* then carries two readings, as AE's MOUSECOM sends them
mlate    php
         rep #$30
         jsr mrd
         lda m_ax
         jsr clamp8
         sta m_pkt2
         jsr sext8
         eor #$FFFF
         inc a
         clc
         adc m_ax
         sta m_ax
         lda m_ay
         jsr clamp8
         sta m_pkt2+2
         jsr sext8
         eor #$FFFF
         inc a
         clc
         adc m_ay
         sta m_ay
         sep #$20
         lda m_pkt2
         sta m_pkt+3
         lda #0                 ; up is positive
         sec
         sbc m_pkt2+2
         sta m_pkt+4
         plp
         rts
         mx %00
m_pkt2   dw 0,0

* A = byte (-128..127 in the low 8 bits) -> signed 16 bits
sext8    and #$00FF
         cmp #$0080
         bcc :r
         ora #$FF00
:r       rts

m_ax     dw 0
m_ay     dw 0
m_btn    dw 0
m_press  dw 0
m_bb     dw 0

* while a packet is on its way: the bytes served in a tight loop instead
* of one per pass of the main loop (the PC's driver reads each on IRQ 4)
mfast    lda m_idx
         cmp #5
         bcs :r
         lda #60
         sta mf_n
:l       jsr mrd
         php
         sei
         jsr mousepoll
         jsr picdeliver
         plp
         jsr service
         lda m_idx
         cmp #5
         bcs :r
         dec mf_n
         bne :l
:r       rts
mf_n     dw 0

* A (signed 16 bits) -> -128..127, as a byte in A
clamp8   bmi :neg
         cmp #128
         bcc :r
         lda #127
         rts
:neg     cmp #$FF80
         bcs :r
         lda #$FF80
:r       and #$00FF
         rts

* the 8250 (mx %11): port in acc_port, value in acc_val
         mx %11
comwr    lda acc_port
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
         rts
:thr     bit m_lcr
         bpl :r
         sta m_dll
:r       rts
:ier     bit m_lcr
         bmi :dlm
         sta m_ier
         rts
:dlm     sta m_dlm
         rts
:lcr     sta m_lcr
         rts
:mcr     and #$1F
         sta m_mcr
         bne :irq
         stz m_ier              ; MCR 0: the mouse resets
         stz m_lcr
         lda #1
         sta m_iir
         lda #5
         sta m_idx
:irq     lda m_mcrold           ; as AE's driver: IRQ 3 when MCR goes
         cmp #$05               ; from 5 to 4, dropped when it goes from
         bne :n1                ; 4 to a value without bits 0 and 2
         lda m_mcr
         cmp #$04
         bne :n1
         lda pic_irr
         ora #$08
         sta pic_irr
:n1      lda m_mcrold
         cmp #$04
         bne :n2
         lda m_mcr
         and #$05
         bne :n2
         lda pic_irr
         and #$F7
         sta pic_irr
:n2      lda m_mcr
         sta m_mcrold
         rts

comrd    lda acc_port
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
         lda m_iir              ; MSR: CTS, DSR, DCD
         bne :msr
         lda #1
         sta m_iir
:msr     lda #$B0
         rts
:rbr     bit m_lcr
         bpl :data
         lda m_dll
         rts
:data    lda m_iir              ; the next byte of the packet
         cmp #4
         bne :d1
         lda #1
         sta m_iir
:d1      stz m_dr
         lda m_idx
         cmp #5
         bcs :end
         cmp #3
         bne :d2
         jsr mlate              ; the second movement: the latest one
         lda m_idx
:d2      tax
         lda m_pkt,x
         pha
         stz m_pkt,x
         inc m_idx
         pla
         rts
:end     lda #0
         rts
:ier     bit m_lcr
         bpl :ie
         lda m_dlm
         rts
:ie      lda m_ier
         rts
:iir     lda m_iir
         rts
:lcr     lda m_lcr              ; read back, as a real 8250: CuteMouse
         rts                    ; tests it (AE's driver gave $FF)
:mcr     lda m_mcr
         rts
:lsr     lda m_iir
         cmp #6
         bne :l1
         lda #1
         sta m_iir
:l1      lda m_dr
         ora #$60
         rts
         mx %00

m_idx    dw 5
m_iir    dw 1
m_ier    dw 0
m_lcr    dw 0
m_mcr    dw 0
m_mcrold dw 0
m_dll    dw 0
m_dlm    dw 0
m_dr     dw 0
m_tick   dw 0
ms_st   dw 0
m_dx     dw 0
m_dy     dw 0
m_last   dw $87
m_pkt    dfb $87,0,0,0,0,0

* ---------------- the mouse: a Microsoft InPort bus mouse ----------------
* As AE's MOUSE driver: 23C the address register (bit 7: reset), 23D the
* register it points at (0 status, 1 X, 2 Y, 7 mode), 23E the signature
* ($DE and $10 in turn), 23F nothing. The PC's driver sets the mode's hold
* bit, reads status, X and Y, and clears it. Here a reading is handed over
* only when the last one was taken (the status read) and hold is off, so
* no movement is lost; then IRQ 2. Status: bit 2 the left button, bit 0
* the right one (Open Apple), bits 5 and 3 their changes, bit 6 movement.

* the ports (mx %11): acc_port $3C-$3F, acc_val
         mx %11
ipwr     lda acc_port
         and #$03
         beq :adr
         cmp #1
         beq :dat
         rts
:adr     lda acc_val
         bpl :a
         ldx #7                 ; reset: all registers 0
:z       stz ip_reg,x
         dex
         bpl :z
         stz ip_pend
         stz ip_on
         stz ip_use
         stz ip_last
         lda #$10
         sta ip_id
:a       lda acc_val
         and #$07
         sta ip_adr
         rts
:dat     ldx ip_adr
         lda acc_val
         sta ip_reg,x
         lda ip_reg+7           ; the mode, as AE reads it
         cmp #$16               ; the driver's IRQ test: raised...
         bne :m1
         lda pic_irr
         ora #$04
         sta pic_irr
         rts
:m1      cmp #$10               ; ...and dropped
         bne :m2
         lda pic_irr
         and #$FB
         sta pic_irr
         stz ip_on
         rts
:m2      and #$18               ; interrupts on (timer or data)
         beq :nouse
         lda #1
         sta ip_use
         lda ip_reg+7
         and #$20               ; hold: the driver is reading
         bne :off
         lda #1
         sta ip_on
         rts
:nouse   stz ip_use
:off     stz ip_on
         rts
iprd     lda acc_port
         and #$03
         beq :adr
         cmp #1
         beq :dat
         cmp #2
         beq :id
         lda #0
         rts
:adr     lda ip_adr
         rts
:dat     ldx ip_adr
         bne :d
         stz ip_pend            ; the status: the reading is taken
:d       lda ip_reg,x
         rts
:id      lda ip_id              ; $DE, then $10, ...
         cmp #$DE
         beq :i1
         lda #$DE
         sta ip_id
         rts
:i1      lda #$10
         sta ip_id
         rts
         mx %00

* ippoll (every pass of the main loop): a new reading for the driver
ippoll   sep #$20
         lda ip_on
         beq :no
         lda ip_pend
         beq :go
:no      rep #$20
         rts
:go      rep #$20
         jsr mrd
         sep #$20
         lda m_btn              ; the buttons: 4 left, 1 right (pressed
         ora m_press            ; now or since the last reading)
         sta ip_t
         lda #0
         lsr ip_t
         bcc :n1
         ora #$04
:n1      lsr ip_t
         bcc :st
         ora #$01
:st      sta ip_b
         eor ip_last            ; the changes: state bit << 3
         asl a
         asl a
         asl a
         ora ip_b
         sta ip_st
         lda ip_b
         sta ip_last
         stz m_press
         rep #$20
         lda m_ax
         ora m_ay
         beq :nomv
         lda m_ax               ; X and Y (down is positive): +-127 now,
         jsr clamp8             ; the rest the next time
         sep #$20
         sta ip_reg+1
         rep #$20
         jsr sext8
         eor #$FFFF
         inc a
         clc
         adc m_ax
         sta m_ax
         lda m_ay
         jsr clamp8
         sep #$20
         sta ip_reg+2
         rep #$20
         jsr sext8
         eor #$FFFF
         inc a
         clc
         adc m_ay
         sta m_ay
         sep #$20
         lda ip_st
         ora #$40
         sta ip_st
         bra :give
:nomv    sep #$20
         stz ip_reg+1
         stz ip_reg+2
         lda ip_st
         and #$38               ; no movement, no button change: nothing
         bne :give
         rep #$20
         rts
         mx %10                 ; (here A is 8 bits)
:give    lda ip_st
         sta ip_reg
         lda #1
         sta ip_pend
         lda pic_irr            ; IRQ 2
         ora #$04
         sta pic_irr
:r8      rep #$20
         mx %00
         rts

ip_adr   dw 0
ip_reg   ds 8
ip_id    dw $10
ip_on    dw 0
ip_use   dw 0                   ; a driver has the bus mouse on
ip_pend  dw 0
ip_last  dw 0
ip_b     dw 0
ip_st    dw 0
ip_t     dw 0
