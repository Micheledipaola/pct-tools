* GS Transporter Tools - Card > Test the Card's RAM...: the PC Transporter's
* 768 KB, written and read back through its pointer and data registers
* ($CF00-$CF03), pass after pass until Esc. The screen is super hi-res 320
* mode with a drawing of the card (src/card.s, made by mkcard.py): its 24
* RAM chips turn yellow while tested, then green, or red for errors.
* The chips: 4464s (64K x 4). Card RAM 64K * r is row r of columns 0-1
* (low nibble in the left chip), from 384 KB on the same in columns 2-3 -
* as PCTRAM marks them.

A_RAMASK = 15
A_NOCARD = 16
NUNITS   = 24                   ; 32 KB each
RBG      = 1                    ; colours (palette 1, src/card.s)
RGOOD    = 10
RBAD     = 9
RTEST    = 11
RCHIP    = 6
RTEXT    = 0                    ; black on white, as the rest
RTITLE   = 0
RSILK    = 8

ramtest  lda #A_RAMASK
         jsr alert
         cmp #1
         beq :go
         rts
:go      jsr pctfind
         sta rslot
         bne :found
         lda #A_NOCARD
         jmp alert
:found   ldx #NUNITS*2-2        ; no errors yet
:z       stz uerr,x
         dex
         dex
         bpl :z
         stz rpass
         stz rstop
         lda #63
         sta dmax
         jsr scrnon
         jsr rreset
:pass    inc rpass
         stz rpat
:pat     lda #0                 ; write every unit, then read them back
         sta rrd
         jsr rstatus
         stz ru
:w       jsr uhilite
         jsr uwrite
         jsr ushow
         jsr rkey
         bcs :stop
         inc ru
         lda ru
         cmp #NUNITS
         bcc :w
         lda #1
         sta rrd
         jsr rstatus
         stz ru
:r       jsr uhilite
         jsr uread
         jsr ushow
         jsr rkey
         bcs :stop
         inc ru
         lda ru
         cmp #NUNITS
         bcc :r
         jsr rsumm
         inc rpat
         lda rpat
         cmp #5
         bcc :pat
         bra :pass
:stop    jsr rsumm
         lda #rbuf+128         ; "Stopped. Press a key."
         jsr rclr
         lda #$112B
         jsr dres
         lda #192
         jsr rline
:wait    jsr rkeyany
         bcc :wait
         jsr scrnoff
         lda #DV-1
         sta dmax
         rts

* ---- the card ----
rclaim   php                    ; the card takes $C800
         sep #$20
         lda rslot
         ora #$C0
         sta :rom+2
         stal $0007F8
         ldal $00CFFF
:rom     ldal $00C000
         plp
         rts
* the V30 halted and reset, the DRAM refresh on (as GS Transporter starts)
rreset   php
         sei
         jsr rclaim
         sep #$20
         lda #$20
         stal $00CF31           ; HALT
         lda #$CB
         stal $00CF30
         lda #$E4
         stal $00CF32
         ldal $00CF33
         lda #$10               ; a RESET pulse
         stal $00CF31
         stal $00CF30
         lda #$0C
         stal $00CF31
         lda #$74               ; the card's PIT counter 1: the refresh
         stal $00CF2B
         lda #$12
         stal $00CF29
         lda #$00
         stal $00CF29
         plp
         rts
         mx %11
* the pointer at unit ru: 32 KB * ru (8-bit)
rptr     lda #0
         stal $00CF00
         lda ru
         lsr a
         stal $00CF02
         lda #0
         ror a
         stal $00CF01
         rts
* the values of pattern rpat: addresses (each byte its own), or a constant
rsetup   lda ru                 ; the seed of the address pattern
         asl a
         asl a
         asl a
         asl a
         eor ru
         eor #$A5
         sta rseed
         ldy rpat
         lda pvals,y
         sta rcv
         rts
         mx %00
uwrite   php
         sei
         jsr rclaim
         sep #$30
         mx %11
         jsr rptr
         jsr rsetup
         ldx #128               ; pages
         lda rpat
         bne :cst
:ap      txa                    ; addresses: page ^ seed ^ low byte
         eor rseed
         sta rhv
         ldy #0
:al      tya
         eor rhv
         stal $00CF03
         iny
         bne :al
         dex
         bne :ap
         bra :d
:cst     lda rcv
         ldy #0
:cl      stal $00CF03
         iny
         bne :cl
         dex
         bne :cl
:d       rep #$30
         mx %00
         plp
         rts
uread    php
         sei
         jsr rclaim
         sep #$30
         mx %11
         jsr rptr
         jsr rsetup
         stz rerr
         ldx #128
         lda rpat
         bne :cst
:ap      txa
         eor rseed
         sta rhv
         ldy #0
:al      tya
         eor rhv
         sta rexp
         ldal $00CF03
         eor rexp
         beq :an
         tsb rerr               ; the bits that came back wrong
:an      iny
         bne :al
         dex
         bne :ap
         bra :d
:cst     ldy #0
:cl      ldal $00CF03
         cmp rcv
         beq :cn
         eor rcv
         tsb rerr
:cn      iny
         bne :cl
         dex
         bne :cl
:d       rep #$30
         mx %00
         lda ru                 ; the unit's errors, for good
         asl
         tax
         lda rerr
         and #$00FF
         ora uerr,x
         sta uerr,x
         plp
         rts

* ---- the screen ----
* scrnon: 320 mode, palette 1, the drawing; a QuickDraw port on it
scrnon   TOOL $9004             ; HideCursor
         ldx #0                 ; keep the SCBs and palette 1
:s       ldal $E19D00,x
         sta rscb,x
         inx
         inx
         cpx #200
         bcc :s
         ldx #0
:p       ldal $E19E20,x
         sta rpal,x
         inx
         inx
         cpx #32
         bcc :p
         jsr unpack             ; the drawing, then its colours
         ldx #0
:c       lda cardpal,x
         stal $E19E20,x
         inx
         inx
         cpx #32
         bcc :c
         ldx #0
         lda #$0101             ; every line: 320 mode, palette 1
:b       stal $E19D00,x
         inx
         inx
         cpx #200
         bcc :b
         pha
         pha
         TOOL $1C04             ; GetPort
         pla
         sta roldp
         pla
         sta roldp+2
         pha
         TOOL $1704             ; GetMasterSCB
         pla
         sta rmscb
         pea 0
         TOOL $1604             ; SetMasterSCB: 320 mode while the test runs
         lda pbank
         pha
         pea rport
         TOOL $1804             ; OpenPort
         lda pbank
         pha
         pea rloc
         TOOL $1D04             ; SetPortLoc: the screen, 320 mode
         lda pbank
         pha
         pea rport
         TOOL $1B04             ; SetPort again: QuickDraw takes the mode
         lda pbank
         pha
         pea rrect
         TOOL $1F04             ; SetPortRect
         lda pbank
         pha
         pea rrect
         TOOL $2604             ; ClipRect
         pea 0
         TOOL $9C04             ; SetTextMode: copy
         lda #rbuf              ; the title, in the middle of the bar
         jsr rclr
         lda #$1120
         jsr dres
         pha
         lda pbank
         pha
         pea rbuf
         TOOL $A904             ; StringWidth
         pla
         sta rtw
         lda #320
         sec
         sbc rtw
         lsr
         sta rtx
         sec                    ; white behind it
         sbc #6
         sta trect+2
         clc
         adc rtw
         adc #12
         sta trect+6
         lda #trect
         sta rcp
         lda #RBG
         jsr rpaint
         lda #RTITLE
         ldx #RBG
         jsr rcolors
         lda #rbuf
         ldx rtx
         ldy #10
         jsr rtext
         lda #m_pct             ; the board's silkscreen
         ldx #RSILK
         stx rfc
         ldx #2
         stx rbc
         jsr rcols2
         lda #m_pct
         ldx #208
         ldy #93
         jsr rtext
         jsr rlegend
         lda dmode              ; no map for the other kind of card
         cmp #3
         beq :e
         lda #rbuf+64
         jsr rclr
         lda #$112C
         jsr dres
         lda #RTEXT
         ldx #RBG
         jsr rcolors
         lda #rbuf+64
         ldx #8
         ldy #124
         jsr rtext
:e       lda #rbuf+128         ; "Esc stops the test."
         jsr rclr
         lda #$112A
         jsr dres
         lda #192
         jmp rline
scrnoff  lda pbank
         pha
         pea rport
         TOOL $1A04             ; ClosePort
         lda rmscb
         pha
         TOOL $1604             ; SetMasterSCB: as it was
         lda roldp+2
         pha
         lda roldp
         pha
         TOOL $1B04             ; SetPort: as before
         ldx #0
:s       lda rscb,x
         stal $E19D00,x
         inx
         inx
         cpx #200
         bcc :s
         ldx #0
:p       lda rpal,x
         stal $E19E20,x
         inx
         inx
         cpx #32
         bcc :p
         TOOL $9104             ; ShowCursor
         pea 0
         pea 0
         TOOL $390E             ; RefreshDesktop
         TOOL $2A0F             ; DrawMenuBar
         rts
* unpack: cardpix (runs) to $E1/2000
unpack   ldy #0
         ldx #0
:n       lda cardpix,y
         and #$00FF
         beq :r
         iny
         cmp #$80
         bcs :run
         sta rcnt
:lit     lda cardpix,y
         sep #$20
         stal $E12000,x
         rep #$20
         inx
         iny
         dec rcnt
         bne :lit
         bra :n
:run     and #$007F
         sta rcnt
         lda cardpix,y
         iny
         sep #$20
:rl      stal $E12000,x
         inx
         dec rcnt
         bne :rl
         rep #$20
         bra :n
:r       rts

* a unit's two chips: yellow (uhilite), or green / red (ushow)
uhilite  lda dmode
         cmp #3
         bne :r
         lda #RTEST
         sta rcl
         sta rcr
         jmp uchips
:r       rts
ushow    lda dmode
         cmp #3
         beq :m
         rts
:m       lda ru                 ; the two units of the same chips
         and #$FFFE
         asl
         tax
         lda uerr,x
         ora uerr+2,x
         ldx #RGOOD             ; low nibble: the left chip
         bit #$000F
         beq :l
         ldx #RBAD
:l       stx rcl
         ldx #RGOOD
         bit #$00F0
         beq :h
         ldx #RBAD
:h       stx rcr
         lda rpass              ; not yet read back: black again
         cmp #1
         bne uchips
         lda rpat
         bne uchips
         lda rrd
         bne uchips
         lda #RCHIP
         sta rcl
         sta rcr
uchips   lda ru                 ; chips ru & ~1 and the next: the left
         and #$FFFE             ; and right chip of the unit's row
         asl
         asl
         asl
         clc
         adc #cardchip
         sta rcp
         lda rcl
         jsr rpaint
         lda rcp
         clc
         adc #8
         sta rcp
         lda rcr
         jsr rpaint
:r       rts
rpaint   pha                    ; PaintRect (rect at rcp) in colour A
         TOOL $3704             ; SetSolidPenPat
         lda pbank
         pha
         lda rcp
         pha
         TOOL $5404             ; PaintRect
         rts

* the lines of text
rstatus  lda #rbuf         ; "Pass 2: checking addresses"
         jsr rclr
         lda #$1121
         jsr dres
         lda rpass
         jsr ddec
         lda #$1122
         ldx rrd
         beq :w
         lda #$1123
:w       jsr dres
         lda rpat
         bne :c
         lda #$1124
         jsr dres
         bra :o
:c       asl
         tax
         lda pnames-2,x
         jsr dcat
:o       lda #138
         jmp rline
rsumm    stz rkb                ; "Working memory: 768 KB"
         stz rnbad
         ldx #0
:u       lda uerr,x
         bne :b
         lda rkb
         clc
         adc #32
         sta rkb
:b       inx
         inx
         cpx #NUNITS*2
         bcc :u
         ldx #0                 ; chips with errors: two units share two
:c       lda uerr,x             ; chips (a nibble each)
         ora uerr+2,x
         bit #$000F
         beq :c2
         inc rnbad
:c2      bit #$00F0
         beq :c3
         inc rnbad
:c3      inx
         inx
         inx
         inx
         cpx #NUNITS*2
         bcc :c
         lda #rbuf+64
         jsr rclr
         lda #$1125
         jsr dres
         lda rkb
         jsr ddec
         lda #$1131             ; " KB"
         jsr dres
         lda #150
         jsr rline
         lda #rbuf+64
         jsr rclr
         lda #$1126
         jsr dres
         lda rnbad
         jsr ddec
         lda #162
         jmp rline
* rlegend: a chip in each colour and its word
rlegend  ldx #0
:l       stx rlx
         lda leg,x              ; the rectangle
         sta lrect+2
         clc
         adc #10
         sta lrect+6
         lda #lrect
         sta rcp
         lda legc,x
         jsr rpaint
         lda #rbuf+64
         jsr rclr
         ldx rlx
         lda legs,x
         jsr dres
         lda #RTEXT
         ldx #RBG
         jsr rcolors
         ldx rlx
         lda leg,x
         clc
         adc #14
         tax
         lda #rbuf+64
         ldy #177
         jsr rtext
         ldx rlx
         inx
         inx
         cpx #6
         bcc :l
         rts
* rline: the text at dd on line A (a baseline), the line cleared first
rline    sta rly
         sec
         sbc #9
         sta lnrect
         clc
         adc #12
         sta lnrect+4
         lda #lnrect
         sta rcp
         lda #RBG
         jsr rpaint
         lda #RTEXT
         ldx #RBG
         jsr rcolors
         lda dd
         ldx #8
         ldy rly
         jmp rtext
rcolors  sta rfc
         stx rbc
rcols2   lda rfc
         pha
         TOOL $A004             ; SetForeColor
         lda rbc
         pha
         TOOL $A204             ; SetBackColor
         rts
rtext    sta rtp                ; the Pascal string at A, at X, Y
         phx
         phy
         TOOL $3A04             ; MoveTo
         lda pbank
         pha
         lda rtp
         pha
         TOOL $A504             ; DrawString
         rts
rclr     sta dd                 ; dd: an empty text at A
         tax
         stz: 0,x
         rts
* rkey: Esc pressed? C set: yes. rkeyany: any key or click
rkey     jsr rgetev
         bcc :n
         lda revt+2
         and #$00FF
         cmp #$1B
         beq :y
:n       clc
         rts
:y       sec
         rts
rkeyany  pha
         pea $002A              ; key down, auto key, mouse down
         bra rgev2
rgetev   pha
         pea $0028              ; key down, auto key
rgev2    lda pbank
         pha
         pea revt
         TOOL $0A06             ; GetNextEvent
         pla
         cmp #1                 ; C set: an event
         rts

* ---- data ----
rslot    dw 0
rpass    dw 0
rpat     dw 0
rrd      dw 0
ru       dw 0
rstop    dw 0
rerr     dw 0
rseed    dw 0
rcv      dw 0
rhv      dw 0
rexp     dw 0
rcnt     dw 0
rcl      dw 0
rcr      dw 0
rcp      dw 0
rkb      dw 0
rnbad    dw 0
rly      dw 0
rlx      dw 0
rfc      dw 0
rbc      dw 0
rtp      dw 0
rtw      dw 0
rtx      dw 0
trect    dw 1,0,12,0
roldp    adrl 0
rmscb    dw 0
uerr     ds NUNITS*2
pvals    dfb 0,$00,$FF,$55,$AA
pnames   dw p_00,p_ff,p_55,p_aa
p_00     str '$00'
p_ff     str '$FF'
p_55     str '$55'
p_aa     str '$AA'
revt     ds 16                  ; an event record
leg      dw 8,108,208           ; the legend: x of each chip
legc     dw RGOOD,RBAD,RTEST
legs     dw $1127,$1128,$1129
lrect    dw 170,0,176,0
lnrect   dw 0,4,0,316
rrect    dw 0,0,200,320
rloc     dw $0000               ; LocInfo: 320 mode, the screen
         adrl $E12000
         dw 160
         dw 0,0,200,320
rport    ds 170                 ; a GrafPort
rscb     ds 200
rpal     ds 32
rbuf     ds 64*3                ; three lines of text
