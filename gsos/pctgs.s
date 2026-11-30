*
* PCT.GS - the PC Transporter under GS/OS
* Phase 1: find the card, load AEPCBIOS through GS/OS, start the V30.
*
* (C) 2026 Michele Di Paola - MIT License - github.com/Micheledipaola/pct-tools
* Assembled with Merlin 32 (link script pctgs_link.s), S16 application.
*
* Card registers (bank 0, slot $C800 space owned by the card's slot):
*   $CF00-02 pointer into card RAM, $CF03 data (counts up), $CF04 data
*   $CF30/$CF31 control clear/set: $10 V30 RESET, $20 V30 HALT, $80 IRQ
*   $CF32 wait/ack, $CC00 window
*
* See docs/AEPC_PROTOCOL.md for what the 6502 side must do.

 rel
 mx %00

* ---- equates ----
PTR0     = $00CF00
PTR1     = $00CF01
PTR2     = $00CF02
PDATA    = $00CF03
CTLCLR   = $00CF30
CTLSET   = $00CF31
PWAIT    = $00CF32
PSTAT33  = $00CF33
WINSEL   = $00CF37
WIN2     = $00CC00
CLRROM   = $00CFFF

TEXTPAGE = $E00400          ; 40-column text page 1 (bank $E0)

* GS/OS class 1 call: inline number and parameter block
GSOS     MAC
         jsl $E100A8
         dw ]1
         adrl ]2
         <<<

* toolbox call
TOOL     MAC
         ldx #]1
         jsl $E10000
         <<<

* ---- start ----
start    phk
         plb
         sta userid             ; GS/OS gives the user ID in A
         TOOL $0201             ; TLStartUp
         pha
         TOOL $0202             ; MMStartUp
         pla
         sta userid

         jsr scrinit
         ldx #m_title
         jsr puts
         jsr newline

* -- find the card --
         ldx #m_find
         jsr puts
         jsr findcard
         bcc :found
         ldx #m_nocard
         jsr puts
         jmp idle
:found   lda slot
         jsr puthex8
         jsr newline

* -- reset the V30, clear the routing table --
         jsr cardreset
         ldx #m_reset
         jsr puts
         jsr newline

* -- load the BIOS --
         ldx #m_bios
         jsr puts
         jsr loadbios
         bcc :biosok
         pha
         ldx #m_err
         jsr puts
         pla
         jsr puthex16
         jmp idle
:biosok  lda biosln
         jsr puthex16
         ldx #m_bytes
         jsr puts
         jsr newline

* -- run --
         jsr v30run
         ldx #m_run
         jsr puts
         jsr newline

idle     ldx #m_quit
         jsr puts
:wait    sep #$20
         ldal $00C000
         rep #$20
         bpl :wait
         sep #$20
         stal $00C010
         rep #$20
         jsr v30halt
         GSOS $2029;quitp        ; QuitGS
         brk $00

* ---- the card ----

* find the card: slots 7..1. C clear and slot set when found.
findcard php
         sei
         jsr :find
         bcs :nf
         plp
         clc
         rts
:nf      plp
         sec
         rts
:find    sep #$30
         mx %11
         lda #7
         sta slot
:next    lda slot
         ora #$C0
         sta :rom+2             ; touch $Cn00: the card takes $C800
         ldal CLRROM
:rom     ldal $00C000
         ldal PTR0
         tax
         ldal PTR1
         tay
         txa
         cmpl PTR0
         bne :no
:inc     inx
         ldal PDATA             ; reading the data counts the pointer up
         txa
         cmpl PTR0
         bne :no
         cpx #0
         bne :inc
         iny
         tya
         cmpl PTR1
         bne :no
         lda #3                 ; window RAM answers
         jsr :win
         bne :no
         lda #1
         jsr :win
         bne :no
         rep #$30
         mx %00
         clc
         rts
         mx %11
:no      dec slot
         bne :next
         rep #$30
         mx %00
         sec
         rts
         mx %11
:win     stal WINSEL
         lda #$A5
         stal WIN2
         cmpl WIN2
         bne :wr
         lsr
         stal WIN2
         cmpl WIN2
:wr      rts
         mx %00

* claim the $C800 space for the card's slot (other cards' firmware may
* have taken it since)
claim    php
         sep #$20
         lda slot
         ora #$C0
         sta :rom+2
         ldal CLRROM
:rom     ldal $00C000
         plp
         rts

* V30 halted and reset, card registers as AEPC sets them, routing
* table cleared (no port stops the V30: phase 1 has no IRQ handler)
cardreset php
         sei                    ; no interrupt may take $C800 meanwhile
         jsr claim
         sep #$30
         mx %11
         lda #$20
         stal CTLSET            ; HALT
         lda #$CB
         stal CTLCLR
         lda #$E4
         stal PWAIT
         ldal PSTAT33
         lda #$10
         stal CTLSET            ; RESET pulse
         stal CTLCLR
         lda #$0C
         stal CTLSET
         lda #$00               ; pointer = $0BF400
         stal PTR0
         lda #$F4
         stal PTR1
         lda #$0B
         stal PTR2
         ldx #0
         lda #0
:clr     stal PDATA             ; 512 bytes = 1024 port nibbles
         stal PDATA
         dex
         bne :clr
         rep #$30
         mx %00
         plp
         rts

v30run   php
         sei
         jsr claim
         sep #$20
         lda #$20
         stal CTLCLR            ; HALT off: the V30 starts at FFFF:0000
         plp
         rts

v30halt  php
         sei
         jsr claim
         sep #$20
         lda #$20
         stal CTLSET
         plp
         rts

* load 9:AEPCBIOS so that it ends at the top of the V30's 1 MB:
* card RAM $0A0000 + $10000 - length (mirrored at F0000-FFFFF)
loadbios pha                    ; NewHandle(BIOSMAX, userID, locked+fixed)
         pha
         pea 0
         pea BIOSMAX
         lda userid
         pha
         pea $C018              ; locked, fixed, not special memory
         pea 0
         pea 0
         TOOL $0902             ; NewHandle
         pla
         sta 0                  ; direct page: handle
         pla
         sta 2
         bcc :k1
         jmp :err
:k1
         ldy #2                 ; dereference: pointer at dp 4-6
         lda [0],y
         sta 6
         sta readbuf+2
         lda [0]
         sta 4
         sta readbuf
         GSOS $2010;openp       ; OpenGS
         bcc :k2
         jmp :err
:k2
         lda openref
         sta readref
         sta closeref
         GSOS $2012;readp       ; ReadGS (requested BIOSMAX)
         php
         pha
         GSOS $2014;closep      ; CloseGS
         pla
         plp
         bcc :k3
         jmp :err
:k3
         lda readtx
         sta biosln
         beq :bad
         php
         sei                    ; no interrupt may take $C800 meanwhile
         jsr claim              ; GS/OS's disk I/O took $C800 meanwhile
         sep #$30
         mx %11
         lda #0
         sec
         sbc biosln
         stal PTR0
         lda #0
         sbc biosln+1
         stal PTR1
         lda #$0A
         stal PTR2
         rep #$30
         mx %00
         ldy #0
:copy    sep #$20
         lda [4],y
         stal PDATA
         rep #$20
         iny
         cpy biosln
         bne :copy
         plp
         clc
         rts
:bad     lda #$FFFF
:err2
:err     sec
         rts

* ---- text screen ----

scrinit  sep #$20
         lda #$00
         stal $00C029           ; NEWVIDEO: Super Hi-Res off
         stal $00C00C           ; 40 columns
         stal $00C051           ; text
         stal $00C054           ; page 1
         rep #$20
         ldx #0
         lda #$A0A0
:cl      stal TEXTPAGE,x
         inx
         inx
         cpx #$400
         bne :cl
         stz row
         stz col
         rts

* X = address of a zero-ended string in this bank
puts     sep #$20
:l       lda: 0,x
         beq :e
         phx
         jsr putc
         plx
         inx
         bra :l
:e       rep #$20
         rts

* A (8-bit) = character, 8-bit A on entry
         mx %10
putc     cmp #13
         beq :nl
         pha
         rep #$20
         lda row
         asl
         tax
         lda rowaddr,x
         clc
         adc col
         tax
         sep #$20
         pla
         ora #$80
         stal TEXTPAGE-$400,x
         inc col
         lda col
         cmp #40
         bcc :r
:nl      rep #$20
         jsr newline
         sep #$20
:r       rts
         mx %00

newline  stz col
         inc row
         lda row
         cmp #24
         bcc :r
         lda #23
         sta row
:r       rts

puthex16 pha
         xba
         jsr puthex8
         pla
puthex8  pha
         lsr
         lsr
         lsr
         lsr
         jsr :d
         pla
:d       and #$0F
         cmp #10
         bcc :n
         adc #6
:n       adc #'0'
         sep #$20
         jsr putc
         rep #$20
         rts

* ---- data ----
userid   dw 0
slot     dw 0
row      dw 0
col      dw 0
biosln   dw 0
rowaddr  dw $400,$480,$500,$580,$600,$680,$700,$780
         dw $428,$4A8,$528,$5A8,$628,$6A8,$728,$7A8
         dw $450,$4D0,$550,$5D0,$650,$6D0,$750,$7D0

quitp    dw 0
openp    dw 2
openref  dw 0
         adrl biosname
biosname strl '9:AEPCBIOS'
readp    dw 4
readref  dw 0
readbuf  adrl 0
         adrl BIOSMAX
readtx   adrl 0
closep   dw 1
closeref dw 0

m_title asc 'PCT.GS 0.1 - PC Transporter / GS/OS'
 dfb $00
m_find asc 'PC Transporter in slot '
 dfb $00
m_nocard asc 'none found.'
 dfb $0D
 dfb $00
m_reset asc 'V30 halted, reset, ports cleared.'
 dfb $00
m_bios asc 'AEPCBIOS loaded: $'
 dfb $00
m_bytes asc ' bytes'
 dfb $00
m_err asc 'cannot load 9:AEPCBIOS, error $'
 dfb $00
m_run asc 'V30 running the BIOS.'
 dfb $00
m_quit asc 'Press a key to stop the V30 and quit.'
 dfb $00

BIOSMAX  = 32768
