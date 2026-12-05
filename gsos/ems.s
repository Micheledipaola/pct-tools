* ---------------- EMS: expanded memory in the IIgs's RAM (7.5) ----------------
* PCTEMS.SYS, the PC's driver (LIM EMS 3.2), keeps the handles; PCT.GS keeps
* the pages, 16 KB blocks from the Memory Manager (EMS n in PCT.CONFIG, n in
* KB). The page frame is card RAM 9C000-ABFFF: four 16 KB windows that the
* V30 sees, the first at the top of its 640 KB, the others in A0000-ABFFF
* below the BIOS. With EMS n LOW the frame is 90000-9FFFF. Mapping a page
* copies the window's old page back to the IIgs and the new one in: the
* card has no other memory to give. A page in two windows at once is copied
* back from the other window first; after that the two copies are separate.
* The driver talks through ports 2A8-2AF (only 2A8 stops the V30):
*   2A9      command: 0-3 map the page into window n; $10 INFO; $11 RESET
*            (all windows empty); $20-$23 window n empty without copying
*            back (its page has been freed)
*   2AA/2AB  the page, low and high ($FFFF = none)
*   OUT 2A8  runs it; the V30 waits for the main loop. INFO answers in
*            2AA-2AF: 'P' 'G', number of pages, frame segment.
* The BIOS counts 640 KB of memory. As soon as it has, PCT.GS writes the
* frame's start in 40:13 (624 KB, or 576 with LOW) so that DOS stays below.

EMSMAX   = 1024                 ; 16 MB (LIM 4.0 allows 32): an
                                ; AppleSqueezer's 14 MB fit

         mx %11
emswr    lda #1                 ; from the port trap: the main loop does it,
         sta ems_busy           ; with interrupts on between the blocks
         rts
         mx %00

* the main loop: is an EMS command waiting?
emsdo    lda ems_busy
         and #$00FF
         bne :go
         rts
:go      php
         sei
         jsr claim
         sep #$20
         mx %10
         ldal DUALRAM+$2A9
         sta ems_cmd
         ldal DUALRAM+$2AA
         sta ems_pg
         ldal DUALRAM+$2AB
         sta ems_pg+1
         rep #$20
         mx %00
         plp
         lda ems_cmd
         and #$00FF
         cmp #4
         bcs :n1
         asl
         sta ems_w
         jsr emsmap
         bra :ack
:n1      cmp #$10
         bne :n12
         jsr emsinfo
         bra :ack
:n12     cmp #$12               ; INFO2: the page count in 2AA-2AB (on a
         bne :n2                ; real card 2AC-2AD read FF)
         php
         sei
         jsr claim
         sep #$20
         mx %10
         lda ems_n
         stal DUALRAM+$2AA
         lda ems_n+1
         stal DUALRAM+$2AB
         rep #$20
         mx %00
         plp
         bra :ack
:n2      cmp #$11
         bne :n3
         ldx #6
         lda #$FFFF
:rs      sta ems_map,x
         dex
         dex
         bpl :rs
         bra :ack
:n3      sec                    ; $20-$23: forget the window's page
         sbc #$20
         cmp #4
         bcs :ack
         asl
         tax
         lda #$FFFF
         sta ems_map,x
:ack     php                    ; the V30 goes on
         sei
         jsr claim
         sep #$20
         mx %10
         stz ems_busy
         lda #$80
         stal PWAIT
         rep #$20
         mx %00
         plp
         rts

* INFO: 'PG', pages, frame segment in 2AA-2AF
emsinfo  php
         sei
         jsr claim
         sep #$20
         mx %10
         lda #'P'
         stal DUALRAM+$2AA
         lda #'G'
         stal DUALRAM+$2AB
         lda ems_n
         stal DUALRAM+$2AC
         lda ems_n+1
         stal DUALRAM+$2AD
         lda ems_seg
         stal DUALRAM+$2AE
         lda ems_seg+1
         stal DUALRAM+$2AF
         rep #$20
         mx %00
         plp
         rts

* page ems_pg into window ems_w (window * 2)
emsmap   lda ems_pg
         cmp #$FFFF
         beq :ok
         cmp ems_n
         bcc :ok
         lda #$FFFF             ; no such page: the window empties
         sta ems_pg
:ok      ldx ems_w
         lda ems_map,x
         cmp ems_pg
         beq :r                 ; there already
         cmp #$FFFF
         beq :in
         jsr emsaddr            ; the old page goes back to the IIgs
         jsr emsout
:in      lda ems_pg
         cmp #$FFFF
         beq :set
         ldx #6                 ; the page in another window too: that copy
:al      cpx ems_w              ; is the newest, back to the IIgs first
         beq :an
         lda ems_map,x
         cmp ems_pg
         bne :an
         phx
         lda ems_w
         pha
         stx ems_w
         lda ems_pg
         jsr emsaddr
         jsr emsout
         pla
         sta ems_w
         plx
:an      dex
         dex
         bpl :al
         lda ems_pg
         jsr emsaddr
         jsr emsin
:set     ldx ems_w
         lda ems_pg
         sta ems_map,x
:r       rts

* page A, window ems_w -> ems_ig (its 16 KB in the IIgs), ems_cd (card RAM)
emsaddr  asl
         asl
         tax
         lda ems_tab,x
         sta ems_ig
         lda ems_tab+2,x
         sta ems_ig+2
         ldx ems_w
         lda emswofs,x
         clc
         adc ems_lin
         sta ems_cd
         lda ems_lin+2
         adc #0
         sta ems_cd+2
         lda #64
         sta ems_k
         rts
emswofs  dw $0000,$4000,$8000,$C000

* card -> IIgs, 64 blocks of 256 bytes, interrupts on between them
emsout   php
         sei
         jsr claim
         jsr emsptr
         mx %10
         ldy ems_ig
         lda ems_ig+2
         phb
         pha
         plb                    ; the data bank: the page's bank
         ldx #16
:l
         ldal PDATA
         sta: 0,y
         ldal PDATA
         sta: 1,y
         ldal PDATA
         sta: 2,y
         ldal PDATA
         sta: 3,y
         ldal PDATA
         sta: 4,y
         ldal PDATA
         sta: 5,y
         ldal PDATA
         sta: 6,y
         ldal PDATA
         sta: 7,y
         ldal PDATA
         sta: 8,y
         ldal PDATA
         sta: 9,y
         ldal PDATA
         sta: 10,y
         ldal PDATA
         sta: 11,y
         ldal PDATA
         sta: 12,y
         ldal PDATA
         sta: 13,y
         ldal PDATA
         sta: 14,y
         ldal PDATA
         sta: 15,y
         rep #$21
         mx %00
         tya
         adc #16
         tay
         sep #$20
         mx %10
         dex
         beq *+5
         jmp :l
         plb
         rep #$20
         mx %00
         plp
         jsr emsnext
         beq *+5
         jmp emsout
         rts

* IIgs -> card
emsin    php
         sei
         jsr claim
         jsr emsptr
         mx %10
         ldy ems_ig
         lda ems_ig+2
         phb
         pha
         plb                    ; the data bank: the page's bank
         ldx #16
:l
         lda: 0,y
         stal PDATA
         lda: 1,y
         stal PDATA
         lda: 2,y
         stal PDATA
         lda: 3,y
         stal PDATA
         lda: 4,y
         stal PDATA
         lda: 5,y
         stal PDATA
         lda: 6,y
         stal PDATA
         lda: 7,y
         stal PDATA
         lda: 8,y
         stal PDATA
         lda: 9,y
         stal PDATA
         lda: 10,y
         stal PDATA
         lda: 11,y
         stal PDATA
         lda: 12,y
         stal PDATA
         lda: 13,y
         stal PDATA
         lda: 14,y
         stal PDATA
         lda: 15,y
         stal PDATA
         rep #$21
         mx %00
         tya
         adc #16
         tay
         sep #$20
         mx %10
         dex
         beq *+5
         jmp :l
         plb
         rep #$20
         mx %00
         plp
         jsr emsnext
         beq *+5
         jmp emsin
         rts

* the card's pointer = ems_cd; returns with A 8 bits
emsptr   sep #$20
         mx %10
         lda ems_cd
         stal PTR0
         lda ems_cd+1
         stal PTR1
         lda ems_cd+2
         stal PTR2
         rts
         mx %00

* the next 256 bytes; Z set after the last block
emsnext  lda ems_cd
         clc
         adc #256
         sta ems_cd
         lda ems_cd+2
         adc #0
         sta ems_cd+2
         lda ems_ig             ; the page never crosses a bank
         clc
         adc #256
         sta ems_ig
         dec ems_k
         rts

* main loop: the BIOS has just put 640 KB in 40:13 -> the frame's start
emsmem   lda ems_n
         beq :r
         php
         sei
         jsr claim
         sep #$20
         mx %10
         lda #$13
         stal PTR0
         lda #$04
         stal PTR1
         lda #$00
         stal PTR2
         ldal PDATA
         xba
         ldal PDATA
         rep #$20
         mx %00
         xba
         cmp #640
         bne :d
         sep #$20
         mx %10
         lda #$13
         stal PTR0
         lda ems_dk
         stal PDATA
         lda ems_dk+1
         stal PDATA
:d       rep #$20
         mx %00
         plp
:r       rts

* start-up: the pages from the Memory Manager
emsinit  lda #$FFFF
         sta ems_map
         sta ems_map+2
         sta ems_map+4
         sta ems_map+6
         stz ems_n
         lda #$9000             ; the page frame: 9000-9FFF, inside the
:s       sta ems_seg            ; card's 640 KB (a real card has no RAM
                                ; at A000; LOW is now the only way)
         asl                    ; linear address = segment * 16
         asl
         asl
         asl
         sta ems_lin
         lda ems_seg
         xba
         lsr
         lsr
         lsr
         lsr
         and #$000F
         sta ems_lin+2
         lda ems_seg            ; DOS's memory in KB = segment / 64
         lsr
         lsr
         lsr
         lsr
         lsr
         lsr
         sta ems_dk
         lda ems_kb
         cmp #$FFFF             ; EMS AUTO: from the free memory
         bne :k
         jsr emsauto
:k       lsr
         lsr
         lsr
         lsr
         cmp #EMSMAX+1
         bcc :w
         lda #EMSMAX
:w       sta ems_want
         cmp #0                 ; EMS off: no pages, DOS keeps 640 KB
         bne :al
         rts
:al      pha
         pha
         pea 0
         pea $4000
         lda userid
         pha
         pea $C018              ; locked, fixed, one bank, not special
         pea 0
         pea 0
         TOOL $0902             ; NewHandle
         pla
         sta 0
         pla
         sta 2
         bcs :full
         lda ems_n
         asl
         asl
         tax
         ldy #2
         lda [0],y
         sta ems_tab+2,x
         lda [0]
         sta ems_tab,x
         inc ems_n
         lda ems_n
         cmp ems_want
         bcc :al
:full    ldx #m_ems
         jsr puts
         lda ems_n
         asl
         asl
         asl
         asl
         jsr putdec
         ldx #m_ems2
         jsr puts
         lda ems_seg
         jsr puthex16
         jsr newline
         rts

* A in decimal on the start-up screen
putdec   ldx #0
:d       sta pd_n
         stz pd_q
:div     lda pd_n
         cmp #10
         bcc :dd
         sbc #10
         sta pd_n
         inc pd_q
         bra :div
:dd      pha
         inx
         lda pd_q
         bne :d
:o       pla
         ora #'0'
         sep #$20
         mx %10
         phx
         jsr putc
         plx
         rep #$20
         mx %00
         dex
         bne :o
         rts

* A (KB) as "1024K" in ems_s, zero-ended, for the panel
emsdec   ldx #0
:d       sta pd_n
         stz pd_q
:div     lda pd_n
         cmp #10
         bcc :dd
         sbc #10
         sta pd_n
         inc pd_q
         bra :div
:dd      pha
         inx
         lda pd_q
         bne :d
         ldy #0
:o       pla
         ora #'0'
         sep #$20
         mx %10
         sta ems_s,y
         rep #$20
         mx %00
         iny
         dex
         bne :o
         sep #$20
         mx %10
         lda #'K'
         sta ems_s,y
         lda #0
         sta ems_s+1,y
         rep #$20
         mx %00
         rts

m_ems    asc 'EMS: '
         dfb 0
m_ems2   asc 'K in IIgs memory, page frame at $'
         dfb 0
ems_kb   dw 0                   ; from PCT.CONFIG (KB, 0 = off)
ems_low  dw 0                   ; 1: frame at 9000
ems_want dw 0
ems_n    dw 0                   ; pages
ems_seg  dw 0                   ; frame segment
ems_lin  adrl 0                 ; its card address
ems_dk   dw 0                   ; DOS's KB
ems_busy dw 0
ems_cmd  dw 0
ems_pg   dw 0
ems_w    dw 0
ems_k    dw 0
ems_ig   adrl 0
ems_cd   adrl 0
ems_map  ds 8                   ; the page in each window, $FFFF = none
ems_s    ds 8
ems_tab  ds EMSMAX*4            ; each page's address
