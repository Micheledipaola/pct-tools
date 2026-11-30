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

* -- hard disk --
         ldx #m_hd
         jsr puts
         jsr hdopen
         bcc :hdok
         pha
         ldx #m_err
         jsr puts
         pla
         jsr puthex16
         jsr newline
         bra :run
:hdok    lda hdcyl
         jsr puthex16
         ldx #m_cyl
         jsr puts
         jsr newline
         jsr geometry
:run     jsr routing

* -- run --
         jsr v30run
         ldx #m_run
         jsr puts
         jsr newline
         ldx #m_quit
         jsr puts
         jsr newline

* main loop: serve the V30's port accesses and the disk until a key
mainloop jsr service
         lda hdcmd
         beq :key
         jsr hddo
:key     sep #$20
         ldal $00C000
         rep #$20
         bpl mainloop
         sep #$20
         stal $00C010
         rep #$20
         jsr v30halt
         GSOS $2014;hdclosep     ; CloseGS
         GSOS $2029;quitp        ; QuitGS
         brk $00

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
         sta hdrwbuf
         lda 6
         sta hdrwbuf+2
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


* ================================================================
* Phase 2: port service (polled), DMA 8237, hard disk port 022
* ================================================================

PORTLO   = $00CF34
PORTHI   = $00CF35
DUALRAM  = $00C800              ; the ports' bytes, $C800 + port

* routing table: which ports stop the V30 for the Apple
* byte at BF400 + (port & $3FE): low nibble even port, high odd port
* F = the Apple is told and computes reads (the IN runs again)
routing  php
         sei
         jsr claim
         sep #$30
         mx %11
         ldx #0
:tab     lda routetab,x         ; pairs: port (word), nibble byte
         sta rt_port
         lda routetab+1,x
         sta rt_port+1
         cmp #$FF               ; end of the table
         beq :done
         lda rt_port            ; pointer = $0BF400 + (port & $3FE)
         and #$FE
         stal PTR0
         lda rt_port+1
         and #$03
         clc
         adc #$F4
         stal PTR1
         lda #$0B
         stal PTR2
         lda routetab+2,x       ; both nibbles of the pair
         stal PDATA
         inx
         inx
         inx
         bra :tab
:done    rep #$30
         mx %00
         plp
         rts

* port pairs with their nibble byte ($FF = both ports F)
routetab dw $0000
         dfb $FF
         dw $0002
         dfb $FF
         dw $0004
         dfb $FF
         dw $0006
         dfb $FF
         dw $0008
         dfb $FF
         dw $000A
         dfb $FF
         dw $000C
         dfb $FF
         dw $000E
         dfb $FF
         dw $0022
         dfb $0F               ; 022 only (023 is polled in the RAM)
         dw $0080
         dfb $FF
         dw $0082
         dfb $FF
         dw $02C0
         dfb $0F               ; 2C0 only: the clock
         dw $FFFF
rt_port  dw 0

* one V30 port access, if the card is waiting for us
service  php
         sei
         jsr claim
         sep #$30
         mx %11
         ldal PWAIT
         bmi :wait
         rep #$30
         mx %00
         plp
         rts
         mx %11
:wait    ldal CTLSET            ; bit 7: the V30 reads, bit 6: 16 bits
         sta acc_flags
         ldal PORTLO
         sta acc_port
         ldal PORTHI
         and #$03
         sta acc_port+1
         jsr port1
         lda acc_flags
         and #$40
         beq :ack
         inc acc_port           ; 16-bit: the second byte
         bne :p2
         inc acc_port+1
:p2      jsr port1
:ack     lda #$80
         stal PWAIT             ; the V30 goes on
         rep #$30
         mx %00
         inc nacc
         plp
         rts
         mx %11

* one byte: acc_port, read if acc_flags bit 7 (mx %11)
port1    rep #$10
         mx %10
         ldx acc_port
         lda acc_flags
         bmi :rd
         ldal DUALRAM,x         ; the value the V30 wrote
         sta acc_val
         sep #$10
         mx %11
         jmp portwr
         mx %10
:rd      sep #$10
         mx %11
         jsr portrd             ; A = value for the V30
         rep #$10
         mx %10
         ldx acc_port
         stal DUALRAM,x
         sep #$10
         mx %11
         rts

* write acc_val to acc_port
portwr   lda acc_port+1
         bne :r
         lda acc_port
         cmp #$08
         bcc :dmach
         cmp #$0B
         beq :mode
         cmp #$0C
         beq :clrff
         cmp #$0D
         beq :clrff
         cmp #$22
         beq :hd
         cmp #$80
         bcc :r
         cmp #$84
         bcs :r
         and #$03               ; page registers: 81 ch2, 82 ch3, 83 ch1
         tax
         lda pagemap,x
         tax
         lda acc_val
         sta dmapage,x
:r       rts
:mode    lda acc_val
         and #$03
         tax
         lda acc_val
         sta dmamode,x
         rts
:clrff   stz dmaff
         rts
:hd      lda acc_val
         sta hdcmd
         rts
:dmach   jsr dmaidx
         lda acc_val
         sta dmaaddr,x
         jmp dmaflip

* read of acc_port -> A
portrd   lda acc_port+1
         cmp #$02
         bne :lo
         lda acc_port
         cmp #$C0
         bne :ff
         jmp clock
:lo      lda acc_port+1
         bne :ff
         lda acc_port
         cmp #$08
         bcc :dmach
         cmp #$08
         beq :zero              ; status: nothing pending
         cmp #$22
         beq :hd
         cmp #$80
         bcc :ff
         cmp #$84
         bcs :ff
         and #$03
         tax
         lda pagemap,x
         tax
         lda dmapage,x
         rts
:hd      lda hdcmd
         rts
:zero    lda #0
         rts
:ff      lda #$FF
         rts
:dmach   jsr dmaidx
         lda dmaaddr,x
         pha
         jsr dmaflip
         pla
         rts

* port 2C0 read: date and time as AEPC gives them, but from the IIgs
* clock with the real century: the read returns the year's low byte,
* 2C1 year high, 2C2 month, 2C3 day, 2C4 hour, 2C5 minute
         mx %11
clock    rep #$30
         mx %00
         pha
         pha
         pha
         pha
         TOOL $0D03             ; ReadTimeHex
         pla                    ; second, minute
         sta tm_sm
         pla                    ; hour, year - 1900
         sta tm_hy
         pla                    ; day - 1, month - 1
         sta tm_dm
         pla                    ; weekday
         lda tm_hy
         xba
         and #$00FF
         clc
         adc #1900
         sta tm_year
         sep #$30
         mx %11
         lda tm_year+1
         stal DUALRAM+$2C1
         lda tm_dm+1
         inc
         stal DUALRAM+$2C2
         lda tm_dm
         inc
         stal DUALRAM+$2C3
         lda tm_hy
         stal DUALRAM+$2C4
         lda tm_sm+1
         stal DUALRAM+$2C5
         lda tm_year
         rts

* X = byte offset of the register acc_port names, for the flip-flop:
* address words at dmaaddr+2*ch, counts at dmacnt (= dmaaddr+8)+2*ch
dmaidx   lda acc_port
         and #$06
         sta dtmp
         lda acc_port
         and #$01
         beq :a
         lda #8
:a       clc
         adc dtmp
         adc dmaff
         tax
         rts
dmaflip  lda dmaff
         eor #1
         sta dmaff
         rts
         mx %00

* ---------------- hard disk ----------------

* open the volume file, size -> last cylinder (4 heads, 17 sectors)
hdopen   GSOS $2010;hdopenp     ; OpenGS
         bcs :err
         lda hdref
         sta hdeofref
         sta hdmarkref
         sta hdrwref
         sta hdcloseref
         GSOS $2019;hdeofp      ; GetEOFGS
         bcs :err
         lda hdeof+1            ; blocks = eof >> 9
         lsr
         sta hdblocks
         lda hdeof+3
         and #$01
         beq :b
         lda hdblocks
         ora #$8000
         sta hdblocks
:b       lda hdblocks           ; cylinders = blocks / 68
         ldx #0
:div     cmp #68
         bcc :d
         sbc #68
         inx
         bra :div
:d       dex
         stx hdcyl              ; last cylinder
         clc
         rts
:err     sec
         rts

* the BIOS reads the disk geometry at F000:FF99-FFAE (card RAM AFF99)
geometry sep #$20
         lda hdcyl+1            ; bits 8-9 of the cylinder into bits 6-7
         and #$03
         asl
         asl
         asl
         asl
         asl
         asl
         sta geoblk+4
         lda hdcyl
         sta geoblk+5
         rep #$20
         php
         sei
         jsr claim
         sep #$30
         mx %11
         lda #$99
         stal PTR0
         lda #$FF
         stal PTR1
         lda #$0A
         stal PTR2
         ldx #0
:w       lda geoblk,x
         stal PDATA
         inx
         cpx #22
         bne :w
         rep #$30
         mx %00
         plp
         rts

* run the pending command: drive 024, sector 025/026, count 027, data
* through DMA channel 3; status + 1 into 023 at the end
hddo     lda hdcmd
         and #$00FF
         sta hdop
         stz hdcmd
         php
         sei
         jsr claim
         ldal DUALRAM+$24
         and #$00FF
         sta hddrive
         ldal DUALRAM+$25
         sta hdlba
         ldal DUALRAM+$27
         and #$00FF
         sta hdcount
         plp
         lda dmaaddr+6          ; channel 3 address and page
         sta hdaddr
         lda dmapage+3
         and #$00FF
         sta hdaddr+2
         inc nhd
         lda #$0081             ; status $80 (timeout) + 1
         ldx hddrive
         beq :j1
         jmp :done
:j1
         lda hdop
         cmp #2
         bne :j2
         jmp :rw
:j2
         cmp #3
         bne :j3
         jmp :rw
:j3
         lda #1                 ; other commands: ok
         jmp :done
:rw      lda hdcount
         bne :k2276
         jmp :ok
:k2276
         cmp #64
         bcc :n
         lda #64
:n       sta hdn
         xba                    ; bytes = n * 512
         asl
         sta hdrwlen
         stz hdrwlen+2
         lda hdlba              ; mark = sector * 512
         xba
         asl
         and #$FE00
         sta hdmark
         lda hdlba              ; high word = sector >> 7
         asl
         xba
         and #$00FF
         sta hdmark+2
         GSOS $2016;hdmarkp     ; SetMarkGS
         bcc :j5
         jmp :ioerr
:j5
         lda hdop
         cmp #3
         beq :wr
         GSOS $2012;hdrwp       ; ReadGS
         bcc :j6
         jmp :ioerr
:j6
         jsr cardput
         bra :next
:wr      jsr cardget
         GSOS $2013;hdrwp       ; WriteGS
         bcc :j7
         jmp :ioerr
:j7
:next    lda hdrwlen            ; on to the next piece
         clc
         adc hdaddr
         sta hdaddr
         bcc :a
         inc hdaddr+2
:a       lda hdlba
         clc
         adc hdn
         sta hdlba
         lda hdcount
         sec
         sbc hdn
         sta hdcount
         jmp :rw
:ioerr   sta hdgserr            ; GS/OS error, for the status line
         lda hdlba
         sta hderrlba
         lda #$0005             ; status 4 (sector not found) + 1
         jmp :done
:ok      lda #1
:done    sta hdstat
         php
         sei
         jsr claim
         sep #$20
         lda hdstat
         stal DUALRAM+$23
         rep #$20
         plp
         jsr showstat
         rts

* copy hdrwlen bytes between the buffer (dp 4) and PC memory at hdaddr,
* 512 bytes per interrupt-off section
cardput  lda #0
         bra cardcopy
cardget  lda #1
cardcopy sta cdir
         stz coff
:sect    lda coff
         cmp hdrwlen
         bcs :r
         php
         sei
         jsr claim
         lda hdaddr             ; pointer = hdaddr + coff
         clc
         adc coff
         sep #$20
         stal PTR0
         xba
         stal PTR1
         lda hdaddr+2
         adc #0
         stal PTR2
         rep #$20
         ldy coff
         ldx #512
         lda cdir
         bne :get
         sep #$20
:p       lda [4],y
         stal PDATA
         iny
         dex
         bne :p
         bra :e
:get     sep #$20
:g       ldal PDATA
         sta [4],y
         iny
         dex
         bne :g
:e       rep #$20
         plp
         lda coff
         clc
         adc #512
         sta coff
         bra :sect
:r       rts

showstat lda #22
         sta row
         stz col
         ldx #m_stat
         jsr puts
         lda nacc
         jsr puthex16
         ldx #m_stat2
         jsr puts
         lda nhd
         jsr puthex16
         ldx #m_stat3
         jsr puts
         lda hdstat
         jsr puthex8
         ldx #m_stat4
         jsr puts
         lda hdgserr
         jsr puthex16
         ldx #m_stat5
         jsr puts
         lda hderrlba
         jsr puthex16
         rts

* ---- phase 2 data ----
acc_flags dw 0
acc_port dw 0
acc_val  dw 0
nacc     dw 0
nhd      dw 0
dtmp     dw 0
dmaff    dw 0
dmaaddr  dw 0,0,0,0
dmacnt   dw 0,0,0,0
dmapage  dfb 0,0,0,0
dmamode  dfb 0,0,0,0
pagemap  dfb 0,2,3,1            ; port 80-83 -> channel
hdcmd    dw 0
tm_sm    dw 0
tm_hy    dw 0
tm_dm    dw 0
tm_year  dw 0
hdop     dw 0
hddrive  dw 0
hdlba    dw 0
hdcount  dw 0
hdn      dw 0
hdaddr   adrl 0
hdstat   dw 0
hdgserr  dw 0
hderrlba dw 0
hdblocks dw 0
hdcyl    dw 0
cdir     dw 0
coff     dw 0
geoblk   hex 15010411
         hex 0000               ; last cylinder, BIOS format (set at run time)
         hex 00000000
         hex 03008080A0D0D0D0050202
         hex 02

hdopenp  dw 3
hdref    dw 0
         adrl hdname
         dw 3                   ; read and write
hdname   strl '/PRODOS32MB/MSDOSVOL'
hdeofp   dw 2
hdeofref dw 0
hdeof    adrl 0
hdmarkp  dw 3
hdmarkref dw 0
         dw 0                   ; from the start
hdmark   adrl 0
hdrwp    dw 4
hdrwref  dw 0
hdrwbuf  adrl 0
hdrwlen  adrl 0
         adrl 0
hdclosep dw 1
hdcloseref dw 0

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
m_hd asc 'MSDOSVOL: last cylinder $'
 dfb 0
m_cyl asc ' (4 heads, 17 sectors)'
 dfb 0
m_stat asc 'ports $'
 dfb 0
m_stat2 asc '  disk $'
 dfb 0
m_stat3 asc '  status $'
 dfb 0
m_stat4 asc ' err $'
 dfb 0
m_stat5 asc ' at $'
 dfb 0
m_quit asc 'Press a key to stop the V30 and quit.'
 dfb $00

BIOSMAX  = 32768
