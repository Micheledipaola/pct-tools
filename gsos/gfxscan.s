* GS Transporter - the graphics screen, band by band. Part of pctgs.s (put).
* The 200 lines are 25 bands of 8. Each pass of the main loop looks at one
* band: every byte is read from the card and compared in the same step with
* the old copy, and drawn at once if it changed (12 cycles a byte when it
* did not). A band that changed, and the two beside it, are "hot": they are
* looked at again every tick, and only in the columns around the change, so
* the mouse pointer is followed closely (some 20 bytes a line instead of
* 80) while the rest of the screen is swept in turn. Interrupts are off for
* one line at a time.
* Before (0.6), the whole 16 KB were read, then compared, then drawn, before
* anything was seen: over a second at 2.8 MHz while the mouse moved.
         mx %00

GHEAT    = 20                   ; looks without a change until a band cools

GMARG    = 12                   ; columns (2 a byte) kept beside a change
GHOTS    = 6                    ; hot bands in one pass at most

gfxstep  lda gfull              ; a new mode: everything is drawn
         beq :nf
         stz gfull
         sep #$30
         mx %11
         ldx #24
         lda #1
:fa      sta gforce,x
         stz gheat,x
         dex
         bpl :fa
         rep #$30
         mx %00
         stz grr
         stz ghp
:nf      lda ghp                ; the hot bands, each once a tick
         cmp #25
         bcc :hg
         lda tnow
         cmp ghtick
         beq :sweep
         sta ghtick
         stz ghp
:hg      lda #GHOTS
         sta ghn
:hs      ldx ghp
         cpx #25
         bcs :sweep
         inc ghp
         lda gheat,x
         and #$00FF
         beq :hs
         sep #$20
         dec gheat,x
         rep #$20
         lda gcolr,x            ; its columns
         and #$00FF
         sta gwr
         lda gcoll,x
         and #$00FF
         sta gwl
         txa
         jsr gband
         dec ghn
         bne :hs
* the next band in turn; a new sweep every tint_g ticks at most
:sweep   lda grr
         cmp #25
         bcc :go
         lda tnow
         sec
         sbc tlast
         cmp tint_g
         bcs :new
         rts
:new     lda tnow
         sta tlast
         lda #0
:go      tax
         inx
         stx grr
         ldx #1                 ; the whole line
         stx gwl
         ldx #159
         stx gwr

* gband: A = band (0-24), gwl-gwr = columns (2 * byte + 1)
gband    sta gbn
         tax
         stz gdirty
         lda #160
         sta gmin
         stz gmax
         lda gforce,x
         and #$00FF
         sta gfc
         sep #$20
         stz gforce,x
         rep #$20
         txa                    ; card and old copy: band * 320, the odd
         xba                    ; lines 8192 further
         lsr
         lsr                    ; * 64
         sta gsrc
         asl
         asl
         clc
         adc gsrc               ; * 320
         sta gsrc
         asl                    ; screen: band * 1280, less 1 (the column
         asl                    ; comes as 2 * column + 1)
         dec a
         sta gshr
         lda gwl                ; into the unrolled code at the first
         dec a                  ; column, and out of it after the last
         sta gwt                ; (an RTS put there)
         lsr
         sta gwb
         lda gwt
         asl
         asl
         adc gwt
         asl                    ; (column - 1) * 10 = byte * 20
         adc #gcmp
         sta grj+1
         lda gwr
         inc a
         sta gwt
         asl
         asl
         adc gwt
         asl
         tax
         sep #$20
         lda gcmp,x
         sta gwo
         lda #$60
         sta gcmp,x
         rep #$20
         stx gwx
         lda #4
         sta gcnt
:l       lda gsrc
         jsr grow
         lda gshr
         clc
         adc #160
         sta gshr
         lda gsrc
         clc
         adc #8192
         jsr grow
         lda gshr
         clc
         adc #160
         sta gshr
         lda gsrc
         clc
         adc #80
         sta gsrc
         dec gcnt
         bne :l
         ldx gwx
         sep #$20
         lda gwo
         sta gcmp,x
         rep #$20
         lda gdirty
         bne :hot
         rts
:hot     lda gmin               ; it changed: hot in the columns around the
         sec                    ; change, and so are the bands beside it
         sbc #GMARG
         bpl :mn
         lda #1
:mn      sta gmin
         lda gmax
         clc
         adc #GMARG
         cmp #160
         bcc :mx
         lda #159
:mx      sta gmax
         ldx gbn
         sep #$20
         stz gheat,x            ; (its own columns: from now)
         rep #$20
         jsr gwarm
         ldx gbn
         inx
         jsr gwarm
         ldx gbn
         beq :r
         dex
         jsr gwarm
:r       rts

* gwarm: band X hot, its columns widened to gmin-gmax
gwarm    sep #$20
         lda gheat,x
         beq :new
         lda gmin
         cmp gcoll,x
         bcs :rt
         sta gcoll,x
:rt      lda gmax
         cmp gcolr,x
         bcc :h
         sta gcolr,x
         bra :h
:new     lda gmin
         sta gcoll,x
         lda gmax
         sta gcolr,x
:h       lda #GHEAT
         sta gheat,x
         rep #$20
         rts

* one line: A = its offset in the CGA's memory and in the old copy
grow     sta grx
         php
         sei
         jsr claim
         lda gfc                ; (all of a line: from its start)
         bne grg0
         lda gwb
grg1     clc
         adc grx
         sep #$20
         mx %10
         stal PTR0
         xba
         stal PTR1
         lda #$0B               ; card RAM B0000 = the PC's B8000
         stal PTR2
         ldx grx
         lda gfc
         bne grall
grj      jsr gcmp
         bra grd
         mx %00
grg0     lda #0
         bra grg1
         mx %10
grall    ldy #1                 ; all of it, changed or not
gra      ldal PDATA
gpa      stal $000000,x         ; (the old copy, set by gpatch)
         jsr gput
         rep #$20
         mx %00
         inc grx
         sep #$20
         mx %10
         ldx grx
         iny
         iny
         cpy #161
         bcc gra
grd      rep #$20
         mx %00
         plp
         rts

* gput (A 8 bits: the CGA byte, Y = 2 * column + 1): 2 bytes on the screen
         mx %10
gput     rep #$20
         mx %00
         and #$00FF
         asl
         tax
gtab     lda expw+512,x         ; (the mode's table, set by modeset)
         sta gb
         tya
         clc
         adc gshr
         tax
         lda gb
         stal SHR,x
         sty gdirty
         cpy gmin
         bcs :n1
         sty gmin
:n1      cpy gmax
         bcc :n2
         sty gmax
:n2
         sep #$20
         mx %10
         ldx grx
         rts

* gcmp: 80 bytes of the card against the old copy at X. 20 bytes of code
* each; the two addresses are the old copy's, set by gpatch
gcmp
]c       = 0
         LUP 80
         ldal PDATA
         cmpl $000000,x
         beq *+12
         stal $000000,x
         ldy #]c+1
         jsr gput
]c       = ]c+2
         --^
         rts
         mx %00

* gpatch: the old copy's address (dp 12) into the code above
gpatch   ldx #0
         lda 12
         sta gb
:l       lda gb
         sta gcmp+5,x
         sta gcmp+11,x
         sep #$20
         lda 14
         sta gcmp+7,x
         sta gcmp+13,x
         rep #$20
         inc gb
         txa
         clc
         adc #20
         tax
         cpx #1600
         bcc :l
         lda 12
         sta gpa+1
         sep #$20
         lda 14
         sta gpa+3
         rep #$20
         rts

ghn      dw 0
gwl      dw 1                   ; the columns to look at
gwr      dw 159
gwb      dw 0                   ; first byte
gwt      dw 0
gwx      dw 0                   ; where the RTS is, and what it replaced
gwo      dw 0
gmin     dw 0                   ; the columns that changed
gmax     dw 0
grr      dw 25                  ; next band of the sweep
ghp      dw 0                   ; where to look for the next hot one
ghtick   dw 0
gbn      dw 0
gdirty   dw 0
gfc      dw 0
grx      dw 0
gshr     dw 0
gheat    ds 26
gforce   ds 26
gcoll    ds 26
gcolr    ds 26
