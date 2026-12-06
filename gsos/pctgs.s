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
         jsr drawbox
         ldx #m_title
         jsr puts
         jsr newline

* -- find the card --
         ldx #m_find
         jsr puts
         jsr dstep
         dw $01
         jsr findcard
         bcc :found
         ldx #m_nocard
         jsr puts
         jsr boxend
         jsr fcwhy
         jmp idle
:found   lda slot
         jsr putdig
         jsr boxend
         jsr dstep
         dw $02
         jsr ramaepc            ; files on the card's RAM disk? ask first

* -- reset the V30, clear the routing table --
         jsr dstep
         dw $03
         jsr cardreset
         ldx #m_reset
         jsr puts
         jsr newline

* -- load the BIOS --
         ldx #m_bios
         jsr puts
         jsr dstep
         dw $04
         jsr loadbios
         bcc :biosok
         pha
         ldx #m_err
         jsr puts
         pla
         jsr puthex16
         jsr newline
         ldx #m_biosh
         jsr puts
         jmp idle
:biosok  ldx #m_biosok
         jsr puts
         lda biosln
         jsr puthex16
         ldx #m_bytes
         jsr puts
         jsr newline

* -- settings, shared folders, network --
         jsr dstep
         dw $05
         jsr cfgread
         jsr dstep
         dw $06
         jsr fdinit
         jsr dstep
         dw $07
         jsr hwprobe
         jsr dstep
         dw $08
         jsr emsinit
         lda eth_slot
         beq :noeth
         ldx #m_eth
         jsr puts
         lda eth_slot
         jsr putdig
         jsr newline
:noeth
* -- hard disk --
         ldx #m_hd
         jsr puts
         jsr dstep
         dw $09
         jsr hdopen
         bcc :hdok
         pha
         ldx #m_hderr
         jsr puts
         pla
         jsr puthex16
         jsr newline
         bra :run
:hdok    ldx #m_cylh
         jsr puts
         lda hdcyl
         jsr putdec
         ldx #m_cyl
         jsr puts
         jsr newline
         jsr hdopen2            ; DISK2 in PCT.CONFIG: drive D:
         jsr dstep
         dw $0A
         jsr geometry
:run   jsr dstep
         dw $0B
         jsr scralloc
         jsr dstep
         dw $0C
         jsr mouseinit
         jsr dstep
         dw $0D
         jsr routing
         jsr dstep
         dw $0E
         jsr serinit
         jsr dstep
         dw $0F
         jsr irqon

* -- run --
         pha
         pha
         TOOL $2503             ; GetTick: the screen switches 2 s later
         pla
         sta tstart
         pla
         jsr dstep
         dw $10
         jsr v30run
         ldx #m_run
         jsr puts
         jsr newline
         ldx #m_quit
         jsr puts
         jsr newline

* main loop: serve the V30's port accesses, the disk, the keyboard and
* the PC's interrupts. Open Apple + Control + Q stops the V30 and quits.
mainloop   jsr dstep
         dw $80
         jsr service
         jsr mfast              ; a mouse packet on its way: send it now
         jsr dstep
         dw $81
         jsr emsdo
         jsr dstep
         dw $82
         jsr irqagain
         jsr dstep
         dw $83
         jsr emsmem
         jsr dstep
         dw $84
         jsr cgaretrace
         jsr dstep
         dw $85
         jsr screenupd
         lda hdcmd
         beq :key
         jsr dstep
         dw $86
         jsr hddo
:key   jsr dstep
         dw $87
         jsr dskflush
         jsr dstep
         dw $88
         jsr sersvc
         jsr dstep
         dw $89
         jsr fdcsvc
         jsr dstep
         dw $8A
         jsr mbpoll
         lda mb_quit
         bne :quit
         jsr dstep
         dw $8B
         jsr keyin
         bcs :quit
         jsr dstep
         dw $8C
         jsr aehotkey
         jsr modtap
         lda k_panel
         beq :feed
         stz k_panel
         jsr dstep
         dw $8D
         jsr panel
         bcs :quit
:feed
         php                    ; the interrupt handler shares the 8259 state
         sei
         jsr dstep
         dw $8E
         jsr kbdfeed
         jsr dstep
         dw $8F
         jsr mousepoll
         jsr dstep
         dw $90
         jsr picdeliver
         plp
         jsr dpass
         brl mainloop
:quit    jsr mbshut
         ldx #0
         stx fd_x
         jsr fdclose
         ldx #1
         stx fd_x
         jsr fdclose
         jsr lpclose
         jsr irqoff
         jsr v30halt
         sep #$20
         lda oldvideo           ; back to the screen we found
         stal $00C029
         rep #$20
         stz hdcloseref         ; CloseGS 0: every file (C:, D:)
         GSOS $2014;hdclosep     ; CloseGS
         GSOS $2029;quitp        ; QuitGS
         brk $00

idle     ldx #m_anykey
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

* RAMAEPC is AE's RAM disk in the card's memory (for ProDOS and GS/OS).
* Starting the PC wipes that memory, so, as Eric Shepherd's RAMAEPC
* Savior did for AEPC.SYSTEM, PCT.GS asks first when it holds files.
ramaepc  GSOS $2010;rae_op      ; OpenGS :RAMAEPC
         bcs :r                 ; not there
         lda rae_ref
         sta rae_dref
         sta rae_cref
         GSOS $201C;rae_dp      ; GetDirEntry, base 0: how many entries
         php
         GSOS $2014;rae_cp      ; CloseGS
         plp
         bcs :r
         lda rae_num
         beq :r
         ldx #m_rae1
         jsr puts
         lda rae_num
         jsr putdec
         ldx #m_rae2
         jsr puts
:k       sep #$20
         ldal $00C000
         bpl :k
         stal $00C010
         rep #$20
         and #$005F             ; upper case, no high bit
         cmp #'Y'
         beq :y
         GSOS $2029;quitp       ; anything else: back to the Finder
         brk $00
:y       jsr newline
:r       rts
rae_op   dw 2
rae_ref  dw 0
         adrl rae_path
rae_path dw 8
         asc ':RAMAEPC'
rae_dp   dw 7
rae_dref dw 0
         dw 0                   ; flags
         dw 0                   ; base
         dw 0                   ; displacement
         adrl rae_name
rae_num  dw 0                   ; entryNum: how many files
         dw 0                   ; file type
rae_name dw 36
         ds 34
rae_cp   dw 1
rae_cref dw 0
m_rae1   asc 'The RAM disk RAMAEPC, in the memory of the card, holds ',00
m_rae2   asc ' file(s). Starting the PC erases it. Start anyway (Y/N)? ',00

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
         ldx slot
         lda #'1'               ; why not: 1 pointer not readable
         sta fc_why,x
         ldal PTR0
         tax
         ldal PTR1
         tay
         txa
         cmpl PTR0
         bne :no
         phx
         ldx slot
         lda #'2'               ; 2 pointer does not count up
         sta fc_why,x
         plx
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
         ldx slot
         lda #'3'               ; 3 window RAM does not answer
         sta fc_why,x
         lda #$0A               ; window address, as AEPC sets it
         stal $00CF05
         stal $00CF06
         lda #3                 ; window RAM answers in one of two modes
         jsr :win
         beq :yes
         lda #1
         jsr :win
         bne :no
:yes     ldx slot
         lda #'+'
         sta fc_why,x
         lda #$0B               ; as AEPC: card byte $0BDC00 = 0
         stal $00CF05
         lda #$DC
         stal $00CF06
         lda #0
         stal WIN2
         rep #$30
         mx %00
         clc
         rts
         mx %11
:no      dec slot
         beq :nf2
         brl :next
:nf2     rep #$30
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

* why each slot was not the card, for the message: "7:1 6:3 ..."
fcwhy    ldx #7
:l       phx
         txa
         clc
         adc #'0'
         sep #$20
         jsr putc
         lda #':'
         jsr putc
         rep #$20
         plx
         phx
         lda fc_why,x
         sep #$20
         jsr putc
         lda #' '
         jsr putc
         rep #$20
         plx
         dex
         bne :l
         jmp newline
fc_why   asc '        '

* claim the $C800 space for the card's slot (other cards' firmware may
* have taken it since)
claim    php
         sep #$20
         lda slot
         ora #$C0
         sta :rom+2
         stal $0007F8           ; MSLOT: the card that owns $C800 now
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
         lda #$74               ; as AEPC: the card's PIT counter 1, mode 2,
         stal PCXPIT+3          ; count 18 = the DRAM refresh (without it
         lda #$12               ; the card's RAM forgets the BIOS; an
         stal PCXPIT+1          ; emulator does not notice)
         lda #$00
         stal PCXPIT+1
         lda #$00               ; pointer = $0BF400
         stal PTR0
         lda #$F4
         stal PTR1
         lda #$0B
         stal PTR2
         ldx #0                 ; the table is BF400 + (port & 3FE):
         lda #0                 ; 1024 bytes for ports 000-3FF. On a real
:clr     stal PDATA             ; card RAM starts random: clearing only
         stal PDATA             ; 512 left ports 200-3FF routed at random
         stal PDATA             ; (2AC-2AD read FF, the Ether block ports
         stal PDATA             ; 310-315 never reached the RAM)
         dex
         bne :clr
         lda #$00               ; as AEPC: the PC screen memory (card
         stal PTR0              ; $0B0000, 32 KB) = space, attribute $0F
         stal PTR1
         lda #$0B
         stal PTR2
         ldy #$40
:sc      lda #$20
         stal PDATA
         lda #$0F
         stal PDATA
         dex
         bne :sc
         dey
         bne :sc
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
         GSOS $2010;openp       ; OpenGS: next to the program,
         bcc :k2
         mx %00                 ; (A is 16-bit here; Merlin thinks not)
         lda #biosname2         ; or in the startup disk's GST folder
         sta openp+4            ; (START in SYSTEM finds it there)
         mx %10
         GSOS $2010;openp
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
         mx %00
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
         lda eth_slot           ; no network card: skip its ports
         bne :tab
         ldx #routetab-ethtab
:tab     lda ethtab,x           ; pairs: port (word), nibble byte
         sta rt_port
         lda ethtab+1,x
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
         lda ethtab+2,x         ; both nibbles of the pair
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
ethtab   dw $0300               ; Ether: 300-30F, 316 (only with a slot)
         dfb $FF
         dw $0302
         dfb $FF
         dw $0304
         dfb $FF
         dw $0306
         dfb $FF
         dw $0308
         dfb $FF
         dw $030A
         dfb $FF
         dw $030C
         dfb $FF
         dw $030E
         dfb $FF
         dw $0316
         dfb $0F
routetab dw $02A8               ; EMS: 2A8 stops the V30, 2A9-2AF RAM only
         dfb $0F
         dw $03F2               ; floppy: DOR, MSR/data, DIR/CCR
         dfb $FF
         dw $03F4
         dfb $FF
         dw $03F6
         dfb $FF
         dw $0062               ; 8255 switches
         dfb $0F
         dw $03BC               ; LPT1: data, status, control
         dfb $FF
         dw $03BE
         dfb $FF
         dw $03F8               ; COM1: the 8250
         dfb $FF
         dw $03FA
         dfb $FF
         dw $03FC
         dfb $FF
         dw $03FE
         dfb $FF
         dw $0000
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
         dw $0020
         dfb $FF               ; 8259
         dw $0040               ; 8253: relayed to the card's PIT
         dfb $FF
         dw $0042
         dfb $FF
         dw $0060               ; 061: speaker (060 stays in the RAM)
         dfb $20
         dw $0022
         dfb $0F               ; 022 only (023 is polled in the RAM)
         dw $0080
         dfb $FF
         dw $0082
         dfb $FF
         dw $02C0
         dfb $0F               ; 2C0 only: the clock
         dw $0030               ; AE's CGA port: mode set and 6845 writes
         dfb $22
         dw $02F8               ; COM2: the mouse's 8250
         dfb $FF
         dw $02FA
         dfb $FF
         dw $02FC
         dfb $FF
         dw $02FE
         dfb $0F
         dw $03D0               ; CGA: 6845 index (2) and data (E), as AEPC
         dfb $E2
         dw $03D2
         dfb $E2
         dw $03D4
         dfb $E2
         dw $03D6
         dfb $E2
         dw $03D8               ; mode, colour
         dfb $22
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
:tk      and #$20               ; the card timer ticked: IRQ 0
         beq :none
         lda #$20
         stal PWAIT
         lda pic_irr
         ora #$01
         sta pic_irr
:none    rep #$30
         mx %00
         plp
         rts
         mx %11
:wait    ldx ems_busy           ; EMS at work: the access waits for emsdo
         bne :tk
         ldal CTLSET            ; bit 7: the V30 reads, bit 6: 16 bits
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
:ack     lda ems_busy           ; an EMS command: emsdo answers it
         bne :none
         lda #$80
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
         cmp #$03
         bne :p2
         lda acc_port
         cmp #$F8
         bcc :nc1
         jmp c1wr
:nc1     cmp #$F2
         bcc :nfw
         jmp fdcwr
:nfw     cmp #$BC
         bcc :nlw
         cmp #$C0
         bcc :lpt
:nlw
         cmp #$17
         bcs :cga
         jmp ethwr
:lpt     jmp lptwr
:cga     jmp cgawr
:p2      cmp #$02
         bne :p0
         lda acc_port
         cmp #$A8
         bne *+5
         jmp emswr
         cmp #$F8
         bcc :r
         jmp comwr
:p0      lda acc_port+1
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
         cmp #$20
         beq :pic0
         cmp #$21
         beq :pic1
         cmp #$30
         beq :ae30
         cmp #$40
         bcc :n40
         cmp #$44
         bcc :pit
:n40     cmp #$61
         beq :spk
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
:pic0    jmp picw0
:pic1    jmp picw1
:ae30    jmp cga30
:pit     and #$03               ; 040-043 -> $CF28-$CF2B
         tax
         lda acc_val
         stal PCXPIT,x
         rts
:spk     jmp speaker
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
         beq :clk
         cmp #$F8
         bcs *+5
         jmp :ff
         jmp comrd
:clk     jmp clock
:lo      lda acc_port+1
         cmp #$03
         bne :lo2
         lda acc_port
         cmp #$F8
         bcc :nc1
         jmp c1rd
:nc1     cmp #$F2
         bcc :nfr
         jmp fdcrd
:nfr     cmp #$BC
         bcc :nlp
         cmp #$C0
         bcs :nlp
         jmp lptrd
:nlp     cmp #$17
         bcs :cga
         jmp ethrd
:cga     jmp cgard
:lo2     lda acc_port+1
         bne :ff
         lda acc_port
         cmp #$08
         bcc :dmach
         cmp #$08
         beq :zero              ; status: nothing pending
         cmp #$22
         beq :hd
         cmp #$20
         beq :pic0
         cmp #$21
         beq :pic1
         cmp #$40
         bcc :n40
         cmp #$43
         bcc :pit
         beq :ff
:n40     cmp #$62
         bne :n62
         jmp sw62
:n62     cmp #$61
         beq :spk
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
:pit     and #$03               ; the card's PIT counters
         tax
         ldal PCXPIT,x
         rts
:spk     lda spk_last
         rts
:pic0    lda pic_rdisr          ; OCW3 chose IRR or ISR
         beq :irr
         lda pic_isr
         rts
:irr     lda pic_irr
         rts
:pic1    lda pic_imr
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



* ---------------- CGA ports, relayed as AEPC does ----------------
* The card's CGA is written by the 6502 ($CF2C-$CF2F). Registers 0 and 2
* of the 6845 (horizontal timing) are the card's own: on a mode change
* they are set for it during the vertical sync. Video stays on.
         mx %11
cgawr    lda acc_port
         cmp #$D8
         beq :mode
         cmp #$D9
         beq :color
         cmp #$D0
         bcc :r
         cmp #$D8
         bcs :r
         and #$01
         bne :data
         lda acc_val            ; 6845 index
         sta crtc_idx
         stal CRTCIDX
:r       rts
:data    lda crtc_idx           ; 6845 data
         beq :r
         cmp #2
         beq :r
         lda acc_val
         stal CRTCDAT
         rts
:color   lda acc_val
         sta cga_color
         stal CGACOLOR
         rts
:mode    lda acc_val
         sta cga_pcmode
         ora #$08
         sta cga_m79
         eor cga_card
         and #$13
         beq :set
         rep #$10               ; wait for the next vertical sync
         mx %10
         ldx #$4000
:w1      ldal CTLSET
         and #$08
         beq :w2
         dex
         bne :w1
:w2      ldx #$4000
:w3      ldal CTLSET
         and #$08
         bne :sync
         dex
         bne :w3
:sync    sep #$10
         mx %11
         lda #0
         stal CGAMODE
         stal CRTCIDX
         lda cga_m79
         and #$13
         cmp #$01               ; 80-column text
         bne :narrow
         lda #$7E
         ldx #$52
         bra :tim
:narrow  lda #$3E
         ldx #$29
:tim     stal CRTCDAT           ; register 0
         lda #2
         stal CRTCIDX
         txa
         stal CRTCDAT           ; register 2
         lda crtc_idx
         stal CRTCIDX
:set     lda cga_m79
         sta cga_card
         stal CGAMODE
         rts

* reads: 6845 data from the card, the rest from the dual-ported RAM
cgard    lda acc_port
         cmp #$D8
         bcs :dual
         and #$01
         beq :dual
         ldal CRTCDAT
         rts
:dual    rep #$10
         mx %10
         ldx acc_port
         ldal DUALRAM,x
         sep #$10
         mx %11
         rts
         mx %00
cga_card dw 0


* port 030, AE's BIOS (INT 10h) asking the 6502 to program the CGA:
*   $FF: set mode (number in port 032): all 16 6845 registers from the
*        table, then the mode and colour registers
*   < $80: 6845 registers X and X+1 from ports 032, 033
*   other: 6845 registers $0C-$0F from ports 032-035
         mx %11
cga30    lda acc_val
         bpl :pair
         cmp #$FF
         beq :mode
         ldy #3                 ; registers $0F..$0C from 035..032
         ldx #$10
:four    dex
         txa
         stal CRTCIDX
         phx
         tyx
         ldal DUALRAM+$32,x
         plx
         stal CRTCDAT
         dey
         bpl :four
         stx crtc_idx
         rts
:pair    sta crtc_idx
         stal CRTCIDX
         ldal DUALRAM+$32
         stal CRTCDAT
         lda crtc_idx
         inc
         sta crtc_idx
         stal CRTCIDX
         ldal DUALRAM+$33
         stal CRTCDAT
         rts
:mode    ldal DUALRAM+$32       ; mode 0-6
         and #$07
         cmp #7
         bcc :m
         lda #3
:m       tay
         lda crtcend,y          ; last byte of the mode's 16 registers
         tax
         ldy #$0F
:reg     tya
         stal CRTCIDX
         lda crtctab,x
         stal CRTCDAT
         dex
         dey
         bpl :reg
         stz crtc_idx
         ldal DUALRAM+$32
         and #$07
         tay
         lda modereg,y
         sta cga_pcmode
         sta cga_card
         stal CGAMODE
         lda #$30
         cpy #6
         bcc :c
         lda #$3F
:c       sta cga_color
         stal CGACOLOR
         rts
         mx %00

* the card's 6845 values (from AEPC): 40-column text, 80-column text,
* graphics; and the mode register for BIOS modes 0-6
crtctab  hex 3E2829051F06191C0207060700000000
         hex 7E50520A1F06191C0207060700000000
         hex 3E2829057F0664700201060700000000
crtcend  hex 0F0F1F1F2F2F2F
modereg  hex 2C282D292A2E1E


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
         beq :read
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
:read    jsr mrd                ; the ADB mouse, then a packet if there
         lda m_ax               ; is news
         ora m_ay
         bne :mv
         sep #$20
         lda m_btn
         ora m_press
         rep #$20
         and #$00FF
         beq :b0
         lda #$83
         bra :b1
:b0      lda #$87
:b1      cmp m_last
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
         lda #$87               ; sync byte, buttons active low
         sta m_pkt
         lda m_btn
         ora m_press
         beq :btn
         lda #$83               ; left button down
         sta m_pkt
:btn     stz m_press            ; a click shorter than a packet still counts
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

* the ADB mouse straight from the hardware: $C027 bit 7 = data, bit 1 =
* the Y byte is next; $C024 = 7-bit delta, bit 7 of the Y byte = button up.
* Called often; the deltas add up (doubled: an ADB mouse counts half as
* finely as a PC mouse) in m_ax, m_ay; a press stays in m_press until sent.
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
         lda #1
         sta m_btn
         sta m_press
         bra :r
:up      stz m_btn
:r       plp
         rts
:d       and #$7F               ; 7-bit signed -> 16-bit, doubled
         rep #$20
         mx %00
         and #$007F
         cmp #$0040
         bcc :p
         ora #$FF80
:p       asl
         sep #$20
         mx %11
         rts
         mx %00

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
         tax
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
:lcr     lda #$FF
         rts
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


* port 061 (mx %11): bits 0 (timer 2 gate) and 1 (speaker) go to the
* card's control register as AEPC writes them (bit 1 inverted); a change
* of the speaker bit clicks the Apple speaker
         mx %11
speaker  lda acc_val
         eor spk_last
         sta spk_chg
         lda acc_val
         sta spk_last
         lda spk_chg
         and #$03
         beq :r
         lda acc_val
         and #$03
         eor #$02
         stal CTLSET
         eor #$03
         stal CTLCLR
         lda spk_chg
         and #$02
         beq :r
         lda spk_off
         bne :r
         ldal $00C030
:r       rts
         mx %00
spk_last dw 0
spk_chg  dw 0
PCXPIT   = $00CF28


* ---------------- the card's interrupt under GS/OS ----------------
* BindInt on VRN $17 (IRQ.OTHER). The handler serves the V30's routed
* port accesses and the card timer at once; the clock port (2C0) needs
* a toolbox call, so for it the card's IRQ is turned off and the main
* loop serves it, then turns the IRQ on again. The main loop also keeps
* polling the card, as a safety net.
* Rules (IIgs firmware reference): enter in 8-bit native mode with
* interrupts off; keep DBR, D, the speed, the stack and MSLOT ($07F8);
* return with RTL, carry clear when the interrupt was ours.

irqon    GSOS $2031;bindp       ; BindInt
         bcs :r
         lda bindnum
         sta unbindnum
         inc irq_bound
         php
         sei
         jsr claim
         sep #$20
         lda #$80               ; the card may interrupt the Apple
         stal CTLSET
         rep #$20
         plp
:r       rts

irqoff   lda irq_bound
         beq :r
         php
         sei
         jsr claim
         sep #$20
         lda #$80
         stal CTLCLR
         rep #$20
         plp
         GSOS $2032;unbindp     ; UnbindInt
         stz irq_bound
:r       rts

* main loop: the deferred access has been served -> IRQ on again
irqagain lda irq_held
         beq :r
         php
         sei
         jsr claim
         sep #$20
         ldal PWAIT
         bmi :still             ; not served yet
         lda #$80
         stal CTLSET
         rep #$20
         stz irq_held
         plp
         rts
:still   rep #$20
         plp
:r       rts

         mx %11
irqh     phb
         phd
         php
         phk
         plb
         rep #$30
         mx %00
         jsr irqserve
         sta irq_res
         sep #$30
         mx %11
         lda irq_res            ; read before DBR goes back
         plp
         pld
         plb
         lsr                    ; carry = not ours
         rtl
         mx %00

irqserve sep #$20
         ldal $0007F8           ; who had $C800
         sta irq_mslot
         rep #$20
         jsr claim
         lda irq_held           ; card IRQ off while an access is held:
         bne :not               ; then the interrupt is someone else's
         sep #$20
         ldal PWAIT
         and #$A0
         bne :ours
:not     rep #$20
         jsr irqmslot
         lda #1
         rts
:ours    rep #$20
         lda #8                 ; up to 8 accesses in one interrupt
         sta irq_n
:loop    sep #$20
         ldal PWAIT
         bpl :tick
         ldal PORTHI            ; the clock port waits for the main loop
         and #$03
         cmp #$02
         bne :serve
         ldal PORTLO
         cmp #$C0               ; the clock and EMS (2A8) wait for it
         beq :hold
         cmp #$A8
         bne :serve
:hold    lda #$80
         stal CTLCLR            ; IRQ off until the main loop has served it
         rep #$20
         inc irq_held
         bra :done
         mx %10
:tick    and #$20
         beq :done8
:serve   rep #$20
         mx %00
         jsr service
         jsr picdeliver
         dec irq_n
         bne :loop
         bra :done
:done8   rep #$20
:done    jsr irqmslot
         lda #0
         rts

* give $C800 back to the card that had it
irqmslot sep #$20
         ldal CLRROM
         lda irq_mslot
         stal $0007F8
         cmp #$C1
         bcc :r
         cmp #$C8
         bcs :r
         sta :rom+2
:rom     ldal $00C000
:r       rep #$20
         rts

bindp    dw 3
bindnum  dw 0
         dw $0017               ; VRN: other (slot) interrupts
         adrl irqh
unbindp  dw 1
unbindnum dw 0
irq_bound dw 0
irq_held dw 0
irq_res  dw 0
irq_n    dw 0
irq_mslot dw 0

* ---------------- 8259 interrupt controller ----------------
* (mx %11) port 020 write
         mx %11
picw0    lda acc_val
         bit #$10
         beq :ocw
         and #$01               ; ICW1: ICW4 follows?
         sta pic_icw4
         lda #1
         sta pic_step
         stz pic_isr
         stz pic_imr
         rts
:ocw     bit #$08
         beq :ocw2
         and #$03               ; OCW3: 2 = read IRR, 3 = read ISR
         cmp #$03
         beq :isr
         cmp #$02
         bne :r
         stz pic_rdisr
:r       rts
:isr     lda #1
         sta pic_rdisr
         rts
:ocw2    and #$E0
         cmp #$20               ; non-specific EOI: the highest in service
         beq :eoi
         cmp #$60               ; specific EOI
         bne :r
         lda acc_val
         and #$07
         tax
         lda bitmask,x
         eor #$FF
         and pic_isr
         sta pic_isr
         rts
:eoi     ldx #0
:e1      lda bitmask,x
         bit pic_isr
         bne :e2
         inx
         cpx #8
         bne :e1
         rts
:e2      eor #$FF
         and pic_isr
         sta pic_isr
         rts

* (mx %11) port 021 write: ICW2/ICW3/ICW4 during start-up, then the mask
picw1    lda pic_step
         beq :mask
         cmp #1
         bne :icw4
         lda acc_val            ; ICW2: vector base
         and #$F8
         sta pic_base
         lda #1
         sta pic_ready
         lda pic_icw4
         beq :end
         lda #2
         sta pic_step
         rts
:icw4    stz pic_step           ; ICW4 (single 8259: no ICW3)
         rts
:end     stz pic_step
         rts
:mask    lda acc_val
         sta pic_imr
         rts
         mx %00

* hand the V30 the highest pending, unmasked interrupt, one at a time:
* the vector goes to BFFFE, then $CF31 bit 6
picdeliver sep #$30
         mx %11
         lda pic_ready
         beq :r
         lda pic_isr            ; one at a time: wait for its EOI
         bne :r
         lda pic_imr
         eor #$FF
         and pic_irr
         beq :r
         ldx #0
:l       bit bitmask,x
         bne :got
         inx
         bra :l
:got     lda bitmask,x
         eor #$FF
         and pic_irr
         sta pic_irr
         lda bitmask,x
         sta pic_isr
         txa
         ora pic_base
         sta pic_vec
         rep #$30
         mx %00
         php
         sei
         jsr claim
         sep #$20
         lda #$FE
         stal PTR0
         lda #$FF
         stal PTR1
         lda #$0B
         stal PTR2
         lda pic_vec
         stal PDATA
         lda #$40
         stal CTLSET            ; interrupt the V30
         rep #$20
         plp
         rts
         mx %11
:r       rep #$30
         mx %00
         rts

* ---------------- keyboard ----------------
* a key on the IIgs -> XT scancodes (press, release) into the queue.
* C set: Open Apple + Control + Q, quit.
keyin    sep #$30
         mx %11
         ldal $00C000
         bmi :key
         rep #$30
         mx %00
         clc
         rts
         mx %11
:key     and #$7F
         sta k_asc
         ldal $00C025           ; modifiers: 0 shift, 1 control, 6 Option,
         sta k_mod              ; 7 Open Apple
         and #$C0               ; a key with Option or Open Apple down:
         beq :nk                ; no lone Alt when they go up
         lda #1
         sta tap_kill
:nk
         stal $00C010
         lda k_mod
         and #$82
         cmp #$82
         bne :fkey
         lda k_asc
         cmp #$11               ; Control-Q
         bne :fkey
         rep #$30
         mx %00
         sec
         rts
         mx %11
:fkey    lda k_mod              ; Open Apple + 1..0 = F1..F10
         and #$80
         beq :opt
         lda k_asc
         cmp #$1B               ; Open Apple-Esc: the settings panel
         bne :f0
         lda #1
         sta k_panel
         bra :done
:f0      cmp #'0'
         bne :f1
         lda #$44
         bra :one
:f1      cmp #'1'               ; Open Apple + another key = Alt + key
         bcc :f1x
         cmp #'9'+1
         bcs :f1x
         sec
         sbc #'1'-$3B
:one     jsr kpress
         bra :done
:f1x     bra :alt
:opt     lda k_mod              ; Option + key = Alt + key
         and #$40
         beq :ctl
:alt     lda #$38
         jsr kq_put
         jsr :plain
         lda #$B8
         jsr kq_put
         bra :done
:ctl     lda k_mod
         and #$02
         beq :norm
         lda k_asc
         cmp #$20
         bcs :norm
         ora #$60               ; Control-letter: the letter's key
         tax
         lda keytab,x
         and #$7F
         beq :done
         pha
         lda #$1D
         jsr kq_put
         pla
         jsr kpress
         lda #$9D
         jsr kq_put
         bra :done
:norm    jsr :plain
:done    rep #$30
         mx %00
         clc
         rts
         mx %11
:plain   ldx k_asc
         lda keytab,x
         beq :pr
         bmi *+5
         jmp kpress
         and #$7F               ; needs Shift
         pha
         lda #$2A
         jsr kq_put
         pla
         jsr kpress
         lda #$AA
         jmp kq_put
:pr      rts

* AE's own hotkey for its panel, kept for habit: Shift held down while
* Caps Lock goes on and off (two changes) -> the settings panel
         mx %00
aehotkey sep #$20
         ldal $00C025
         sta hk_mod
         rep #$20
         lda hk_mod
         and #$0001             ; Shift?
         bne :sh
         stz hk_n
         bra :last
:sh      lda hk_mod
         eor hk_last
         and #$0004             ; Caps Lock changed
         beq :last
         inc hk_n
         lda hk_n
         cmp #2
         bcc :last
         stz hk_n
         lda #1
         sta k_panel
:last    lda hk_mod
         sta hk_last
         rts
hk_mod   dw 0
hk_last  dw 0
hk_n     dw 0

* Open Apple or Option pressed and let go alone = Alt pressed and let go
* (Windows: the menu bar). (mx %00)
modtap   sep #$20
         ldal $00C025
         and #$C0
         sta tap_now
         rep #$20
         lda tap_now
         beq :up
         lda tap_last           ; down: arm when it goes down
         bne :x
         lda #1
         sta tap_arm
         bra :x
:up      lda tap_last           ; up: was it alone?
         beq :x
         lda tap_arm
         beq :xk
         lda tap_kill
         bne :xk
         stz tap_arm
         sep #$30
         mx %11
         lda #$38
         jsr kq_put
         lda #$B8
         jsr kq_put
         rep #$30
         mx %00
:x       lda tap_now
         sta tap_last
         rts
:xk      stz tap_arm            ; up after a key (Alt+F): nothing more
         stz tap_kill
         bra :x
tap_kill dw 0
tap_now  dw 0
tap_last dw 0
tap_arm  dw 0
         mx %11

* A = scancode: press and release
kpress   pha
         jsr kq_put
         pla
         ora #$80
* A -> keyboard queue (dropped when full)
kq_put   ldx kq_in
         sta kq,x
         inx
         txa
         and #$3F
         cmp kq_out
         beq :full
         sta kq_in
:full    rts
         mx %00

* next scancode to the PC when it has taken the last one: port 064, IRQ 1
kbdfeed  sep #$30
         mx %11
         lda kq_in
         cmp kq_out
         beq :r
         lda pic_ready
         beq :r
         lda pic_isr
         ora pic_irr
         and #$02
         bne :r
         ldx kq_out
         lda kq,x
         sta k_code
         inx
         txa
         and #$3F
         sta kq_out
         rep #$30
         mx %00
         php
         sei
         jsr claim
         sep #$20
         lda k_code
         stal DUALRAM+$64       ; AE's BIOS reads the scan code here,
         stal DUALRAM+$60       ; Windows's KEYBOARD.DRV in port 60
         lda pic_irr
         ora #$02
         sta pic_irr
         rep #$20
         plp
         rts
         mx %11
:r       rep #$30
         mx %00
         rts

bitmask  dfb $01,$02,$04,$08,$10,$20,$40,$80
pic_irr  dfb 0
pic_isr  dfb 0
pic_imr  dfb 0
pic_base dfb 0
pic_step dfb 0
pic_icw4 dfb 0
pic_ready dfb 0
pic_rdisr dfb 0
pic_vec  dfb 0
k_asc    dfb 0
k_mod    dfb 0
k_panel  dw 0
k_code   dfb 0
kq_in    dfb 0
kq_out   dfb 0
kq       ds 64

 put keytab.s
 put mbox.s
 put ether.s
 put panel.s
 put serial.s
 put fdc.s
 put ems.s


* ---------------- the PC's screen on Super Hi-Res ----------------
* The CGA's memory (card RAM B0000, the PC's B8000) is read ten times a
* second and drawn on Super Hi-Res in the mode the PC set on port 3D8:
*   80 x 25 text: 640 mode, 8 x 8 cells       40 x 25 text: 16 x 8 cells
*   320 x 200 x 4: 320 mode, CGA palettes      640 x 200 x 2: 640 mode
* Only what changed is drawn. Two copies of the CGA memory (new, old)
* live in a 32 KB block from the Memory Manager: direct page 8 and 12.
* PCT.GS's messages stay up for the first two seconds.

SHR      = $E12000
SCB      = $E19D00
PAL      = $E19E00
CRTCIDX  = $00CF2C
CRTCDAT  = $00CF2D
CGAMODE  = $00CF2E
CGACOLOR = $00CF2F

screenupd pha
         pha
         TOOL $2503             ; GetTick
         pla
         sta tnow
         pla
         lda shr_on
         bne :on
         lda dbgon              ; debug: 15 s of a live status line
         beq :n2
         jsr dstat
         lda tnow
         sec
         sbc tstart
         cmp #900
         bcs :init
         rts
:n2      lda tnow               ; first two seconds: PCT.GS's messages
         sec
         sbc tstart
         cmp #120
         bcs :init
         rts
:init    lda dbgon               ; debug: only after one loop pass
         beq :sw
         lda dpassn
         bne :dk
         rts
:dk      jsr dstep
         dw $FF
:sw      jsr shrinit
         inc shr_on
:on      ldx tint_t             ; every tint_t (text) or tint_g ticks
         lda smode
         cmp #2
         bcc :ti
         ldx tint_g
:ti      stx ctmp
         lda tnow
         sec
         sbc tlast
         cmp ctmp
         bcs :go
         rts
:go      lda tnow
         sta tlast
         jsr scrmode
         lda smode
         cmp #2
         bcs :gfx
         lda tbytes
         jsr scrread
         jsr blinkchk
         jsr cursor
         jsr drawtext
         jmp curdraw
:gfx     lda #8192+8000
         jsr scrread
         jmp drawgfx

* the 32 KB block for the two copies (no bank crossing): dp 8 new, dp 12 old
scralloc pha                    ; result: handle
         pha
         pea 0                  ; size $00008000
         pea $8000
         lda userid
         pha
         pea $C018              ; locked, fixed, page aligned, one bank
         pea 0                  ; location: anywhere
         pea 0
         TOOL $0902             ; NewHandle
         pla
         sta 0
         pla
         sta 2
         bcs :r
         ldy #2
         lda [0],y
         sta 10
         sta 14
         lda [0]
         sta 8
         clc
         adc #16384
         sta 12
:r       rts

shrinit  sep #$20
         rep #$20
         lda #$FFFF
         sta smode              ; no mode yet: scrmode sets one up
         sta curidx
         sep #$20
         lda oldvideo           ; Super Hi-Res on, linear; the other
         and #$1F               ; bits as GS/OS left them
         ora #$C0
         stal $00C029
         rep #$20
         rts

* mode from the PC's last write to 3D8: 0 text 80, 1 text 40, 2 graphics
* 320, 3 graphics 640, 4 and 5: 640 and 320 shown in composite colours. A new mode: palette, SCBs, clear, draw everything.
scrmode  lda cga_pcmode
         and #$0002
         beq :text
         lda cga_pcmode
         and #$0010
         beq :g320
         lda comp_on            ; 640 x 200: composite colours if asked, or
         beq :m3                ; (auto) with the colour burst on
         cmp #2
         beq :c4
         lda cga_pcmode
         and #$0004
         bne :m3
:c4      lda #4
         bra :m
:m3      lda #3
         bra :m
:g320    lda comp_on            ; 320 x 200: composite only if asked
         cmp #2
         bne :m2
         lda #5
         bra :m
:m2      lda #2
         bra :m
:text    lda cga_pcmode
         and #$0001
         eor #$0001             ; 80 columns -> 0, 40 -> 1
:m       cmp smode
         beq :pal
         sta smode
         jsr modeset
         rts
:pal     lda smode              ; graphics: follow the colour register
         cmp #2
         bcc :r
         lda cga_color
         cmp lastcolor
         beq :r
         jsr gfxpal
:r       rts

modeset  ldx #0                 ; clear the screen
         lda #0
:clr     stal SHR,x
         inx
         inx
         cpx #32000
         bne :clr
         lda #$8080             ; 640 mode, but 320 for 320 x 200 and for
         ldx smode              ; the composite colours
         cpx #2
         beq :s3
         cpx #4
         bcc :s
:s3      lda #$0000
:s       ldx #0
:scb     stal SCB,x
         inx
         inx
         cpx #200
         bne :scb
         lda smode
         cmp #2
         bcs :gfx
         jsr textinit           ; text: palettes row by row
         lda #4000              ; text sizes
         ldx #2
         ldy smode
         beq :t80
         lda #2000
         ldx #4
:t80     sta tbytes
         stx cstep
         ldy #0                 ; old copy: every cell differs
         lda #$FFFF
:inv     sta [12],y
         iny
         iny
         cpy #4000
         bcc :inv
         lda #$FFFF
         sta curidx
         rts
:gfx     lda #1
         sta gfull
         jmp gfxpal

* graphics palette from the colour register (3D9)
gfxpal   lda cga_color
         sta lastcolor
         lda smode
         cmp #4
         bcc :rgb
         ldx #0                 ; composite: 16 colours, 2 pixels of 320
:cp      lda comppal,x          ; mode for each composite pixel
         stal PAL,x
         inx
         inx
         cpx #32
         bne :cp
         rts
:rgb     ldx #0
         lda #0
:z       stal PAL,x
         inx
         inx
         cpx #32
         bne :z
         lda smode
         cmp #3
         beq :mono
         lda cga_color          ; 320: background, then the palette's 3
         and #$000F
         asl
         tax
         lda rgbi,x
         stal PAL
         lda cga_color
         and #$0010             ; intensity
         lsr
         sta ctmp
         lda cga_color
         and #$0020             ; palette 1: cyan, magenta, white
         beq :p0
         lda #3
         bra :p
:p0      lda #2                 ; palette 0: green, red, brown
:p       ora ctmp
         sta ctmp
         ldy #2
:c       lda ctmp
         asl
         tax
         lda rgbi,x
         tyx
         stal PAL,x
         lda ctmp
         clc
         adc #2
         sta ctmp
         iny
         iny
         cpy #8
         bne :c
         rts
:mono    lda cga_color          ; 640: black and the foreground colour
         and #$000F
         asl
         tax
         lda rgbi,x
         stal PAL+6
         stal PAL+14
         stal PAL+22
         stal PAL+30
         rts

* A = bytes of the CGA's memory to read into the new copy, 512 per
* interrupt-off section
scrread  sta slen
         stz coff
:sect    php
         sei
         jsr claim
         lda coff
         sep #$20
         stal PTR0
         xba
         stal PTR1
         lda #$0B               ; card RAM B0000 = the PC's B8000
         stal PTR2
         rep #$20
         ldy coff
         ldx #512
         sep #$20
:l       ldal PDATA
         sta [8],y
         iny
         dex
         bne :l
         rep #$20
         plp
         jsr idlepoll           ; the PC goes on between the blocks
         lda coff
         clc
         adc #512
         sta coff
         cmp slen
         bcc :sect
         rts

* while the screen is copied and drawn: serve the V30's port accesses,
* flip the CGA retrace bits, read the mouse and pass on the interrupts.
* At 2.8 MHz a full graphics redraw takes about 0.3 s; without this the
* V30 waited all that time (Windows drew very slowly).
idlepoll php
         rep #$30
         pha
         phx
         phy
         jsr service
         jsr cgaretrace
         sei
         jsr kbdfeed
         jsr mousepoll
         jsr picdeliver
         rep #$30
         ply
         plx
         pla
         plp
         rts

* cursor from the BIOS data area (0040:0050, column and row); when it
* moves, the cells it leaves and enters are drawn again
cursor   php
         sei
         jsr claim
         sep #$20
         lda #$50
         stal PTR0
         lda #$04
         stal PTR1
         lda #$00
         stal PTR2
         ldal PDATA
         sta curcol
         ldal PDATA
         sta currow
         rep #$20
         plp
         lda curcol
         and #$00FF
         sta curcol
         lda currow
         and #$00FF
         sta currow
         cmp #25
         bcs :none
         ldx #80
         lda smode
         beq :w
         ldx #40
:w       stx ctmp
         lda curcol
         cmp ctmp
         bcs :none
         lda currow             ; (row * columns + column) * 2
         ldx ctmp
         jsr mul
         clc
         adc curcol
         asl
         bra :set
:none    lda #$FFFF
:set     cmp curidx
         beq :r
         ldy curidx
         cpy #$FFFF
         beq :new
         pha
         lda #$FFFF
         sta [12],y             ; draw the old cell again
         pla
:new     sta curidx
         cmp #$FFFF
         beq :r
         tay
         lda #$FFFF
         sta [12],y
:r       rts

* A = A * X (small numbers)
mul      sta mtmp
         lda #0
:l       cpx #0
         beq :r
         clc
         adc mtmp
         dex
         bra :l
:r       rts

* graphics: 200 lines of 80 bytes; even lines at 0, odd lines at 8192
drawgfx  stz gy
         stz shroff
         stz gsrc               ; even lines from 0
         lda #8192
         sta gsrco              ; odd lines from 8192
:line    ldy gsrc
         lda gy
         and #$0001
         beq :e
         ldy gsrco
:e       lda #80
         sta gcnt
:px      lda [8],y
         and #$00FF
         sta gb
         lda gfull
         bne :chg
         lda [12],y
         and #$00FF
         cmp gb
         beq :skip
:chg     sep #$20
         lda gb
         sta [12],y
         rep #$20
         lda gb
         asl
         tax
         lda smode
         cmp #3
         beq :mono
         bcs :comp
         lda cga320,x           ; 4 pixels -> 2 bytes of 320 mode
         bra :st
:comp    lda compw,x            ; 2 composite pixels -> 2 bytes of 320
         bra :st
:mono    lda expw+512,x         ; 8 pixels -> 2 bytes of 640 mode
:st      ldx shroff
         stal SHR,x
:skip    lda shroff             ; a line of 80 bytes fills 160 on screen
         clc
         adc #2
         sta shroff
         iny
         dec gcnt
         bne :px
         lda gy
         and #$0001
         bne :o
         sty gsrc
         bra :n
:o       sty gsrco
:n       lda gy                 ; every 4 lines: the PC goes on
         and #$0003
         cmp #$0003
         bne :n2
         jsr idlepoll
:n2      inc gy
         lda gy
         cmp #200
         bcs *+5
         jmp :line
         stz gfull
         rts

* each line of the CGA's status port 3DA flips (bits 0 and 3), as AEPC
* does, for programs that wait for the retrace
cgaretrace php
         sei
         jsr claim
         sep #$20
         ldal DUALRAM+$3DA
         eor #$09
         stal DUALRAM+$3DA
         rep #$20
         plp
         rts

pal640   dw $0000,$0555,$0AAA,$0FFF ; for each pixel position in 640 mode:
         dw $0000,$0555,$0AAA,$0FFF ; black, dark grey, grey, white
         dw $0000,$0555,$0AAA,$0FFF
         dw $0000,$0555,$0AAA,$0FFF
rgbi     dw $0000,$000A,$00A0,$00AA,$0A00,$0A0A,$0A50,$0AAA ; the CGA's 16
         dw $0555,$055F,$05F5,$05FF,$0F55,$0F5F,$0FF5,$0FFF ; colours
dbl      dfb $00,$03,$0C,$0F,$30,$33,$3C,$3F ; 4 pixels -> 8, doubled
         dfb $C0,$C3,$CC,$CF,$F0,$F3,$FC,$FF

oldvideo dw 0
shr_on   dw 0
tnow     dw 0
tlast    dw 0
tstart   dw 0
smode    dw 0
tbytes   dw 4000
cstep    dw 2
lastcolor dw 0
cga_pcmode dw $0029             ; until the PC writes 3D8: 80 x 25 text
cga_color dw 0
cga_m79  dw 0
crtc_idx dw 0
gfull    dw 0
gy       dw 0
gsrc     dw 0
gsrco    dw 0
gcnt     dw 0
gb       dw 0
slen     dw 0
mtmp     dw 0
curidx   dw 0
curcol   dw 0
currow   dw 0
ctmp     dw 0
drow     dw 0
dcol     dw 0
celly    dw 0
cellw    dw 0
cattr    dw 0
cinv     dw 0
ctab     dw 0
shroff   dw 0
crow     dw 0

 put expw.s
 put font.s
 put cga320.s
 put text16.s
 put hw.s
 put ctabs.s

* ---------------- hard disk ----------------

* A disk can be one file or two: "path1 + path2" (as AEPC 2.0's two-part
* drives: the second file goes on after the first one's last sector, up to
* 32 MB in all). SPLIT copies the line at ]1 (length word, characters) into
* ]2 (path 1) and ]3 (path 2; length 0: none), as GS/OS strings.
SPLIT    MAC
         ldx #0
         stz ]3
:a       cpx ]1                 ; path 1: up to " + " or the end
         bcs :e
         lda ]1+2,x
         and #$00FF
         cmp #' '
         bne :c
         lda ]1+3,x
         and #$00FF
         cmp #'+'
         bne :c
         lda ]1+4,x
         and #$00FF
         cmp #' '
         beq :2
:c       sep #$20
         lda ]1+2,x
         sta ]2+2,x
         rep #$20
         inx
         bra :a
:2       stx ]2
         inx                    ; path 2: after " + " (and more spaces)
         inx
         inx
:sp      cpx ]1
         bcs :f
         lda ]1+2,x
         and #$00FF
         cmp #' '
         bne :p2
         inx
         bra :sp
:p2      ldy #0
:b       cpx ]1
         bcs :bd
         sep #$20
         lda ]1+2,x
         sta ]3+2,y
         rep #$20
         inx
         iny
         bra :b
:bd      sty ]3
         bra :f
:e       stx ]2
:f
         <<<

* open the volume file(s), size -> last cylinder (4 heads, 17 sectors)
hdopen   SPLIT hdname;hdp1;hdp2
         GSOS $2010;hdopenp     ; OpenGS
         bcs :err
         lda hdref
         sta hdmarkref
         sta hdrwref
         sta hdcloseref
         jsr hdblk              ; X = blocks
         bcs :err
         stx hdb1
         stx hdbt
         stz hdxref
         lda hdp2               ; a second part?
         beq :one
         GSOS $2010;hdxopenp
         bcs :err
         lda hdxref
         jsr hdblk
         bcs :err
         txa
         clc
         adc hdbt
         bcc :t
         lda #$FFFF             ; (at most 65535 sectors: 32 MB)
:t       sta hdbt
:one     lda hdbt
         jsr blk2cyl
         stx hdcyl              ; last cylinder
         clc
         rts
:err     sec
         rts

* DISK2: the PC's second hard disk (D:). Nothing in GST.CONFIG: none.
hdopen2  stz hd2on
         lda hd2name
         bne :go
         rts
:go      ldx #m_hd2
         jsr puts
         SPLIT hd2name;hd2p1;hd2p2
         GSOS $2010;hd2openp    ; OpenGS
         bcs :err
         lda hd2ref
         jsr hdblk
         bcs :err
         stx hd2b1
         stx hd2bt
         stz hd2xref
         lda hd2p2
         beq :one
         GSOS $2010;hd2xopenp
         bcs :err
         lda hd2xref
         jsr hdblk
         bcs :err
         txa
         clc
         adc hd2bt
         bcc :t
         lda #$FFFF
:t       sta hd2bt
:one     lda hd2bt
         jsr blk2cyl
         stx hd2cyl
         inc hd2on
         ldx #m_cylh
         jsr puts
         lda hd2cyl
         jsr putdec
         jsr newline
         rts
:err     pha
         ldx #m_hderr
         jsr puts
         pla
         jsr puthex16
         jsr newline
         rts

* A = open file's refnum -> X = its size in blocks (512 bytes), C on error
hdblk    sta hdeofref
         GSOS $2019;hdeofp      ; GetEOFGS
         bcc :ok
         rts
:ok      lda hdeof+1            ; blocks = eof >> 9
         lsr
         sta hdblocks
         lda hdeof+3
         and #$01
         beq :b
         lda hdblocks
         ora #$8000
         sta hdblocks
:b       ldx hdblocks
         clc
         rts
* A = blocks -> X = last cylinder (68 blocks a cylinder)
blk2cyl  ldx #0
:div     cmp #68
         bcc :d
         sbc #68
         inx
         bra :div
:d       dex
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
         lda #1                 ; FF9A: how many hard disks
         sta geoblk+1
         lda hd2on
         beq :one
         inc geoblk+1
         lda hd2cyl+1           ; FFA1, FFA2: drive 1 (D:)
         and #$03
         asl
         asl
         asl
         asl
         asl
         asl
         sta geoblk+8
         lda hd2cyl
         sta geoblk+9
:one     rep #$20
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

* A disk image was written: FlushGS 1 s after the last write. Blocks that a
* write adds to a sparse image are only in GS/OS's index blocks until the
* file is flushed or closed; without this they would be lost (and read
* back as zeros) if the IIgs were turned off without quitting PCT.GS.
dskwrote lda #1
         sta dsk_dirty
         lda tnow
         sta dsk_wt
         rts
dskflush lda dsk_dirty
         beq :r
         lda tnow
         sec
         sbc dsk_wt
         cmp #60
         bcc :r
         stz dsk_dirty
         GSOS $2015;dskflp      ; FlushGS, every open file
:r       rts
dskflp   dw 1
         dw 0
dsk_dirty dw 0
dsk_wt   dw 0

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
         ldx hddrive            ; drive 0: DISK, drive 1: DISK2
         beq :j1
         cpx #1
         bne :nod
         ldx hd2on
         bne :j1
:nod     lda #$0081             ; status $80 (timeout) + 1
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
         jsr hdpart             ; which file, and its own sector number
         lda hdn
         xba                    ; bytes = n * 512
         asl
         sta hdrwlen
         stz hdrwlen+2
         lda hdsec              ; mark = sector * 512
         xba
         asl
         and #$FE00
         sta hdmark
         lda hdsec              ; high word = sector >> 7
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
:j7      jsr dskwrote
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

* the drive's file for sector hdlba: its refnum into the GS/OS calls, the
* sector within it into hdsec; hdn cut so a piece stays in one file
hdpart   lda hdref
         ldx hdb1
         ldy hdxref
         lda hddrive
         beq :d0
         lda hd2ref
         sta hdpr
         lda hd2b1
         sta hdpb
         lda hd2xref
         sta hdpx
         bra :g
:d0      lda hdref
         sta hdpr
         stx hdpb
         sty hdpx
:g       lda hdlba
         cmp hdpb
         bcs :two
         sta hdsec              ; in the first file
         clc                    ; not past its end
         adc hdn
         cmp hdpb
         bcc :f1
         beq :f1
         lda hdpb
         sec
         sbc hdlba
         sta hdn
:f1      lda hdpr
         bra :set
:two     sec                    ; in the second one
         sbc hdpb
         sta hdsec
         lda hdpx
         bne :set
         lda hdpr               ; (no second file: the read fails at EOF)
:set     sta hdmarkref
         sta hdrwref
         rts
hdpr     dw 0
hdpb     dw 0
hdpx     dw 0
hdsec    dw 0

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

showstat lda dbgon              ; the disk counters: debug build only
         bne :go
         rts
:go      lda #22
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
         adrl hdp1              ; the first file
         dw 3                   ; read and write
hdxopenp dw 3
hdxref   dw 0
         adrl hdp2              ; the second one
         dw 3
hdp1     dw 0
         ds 100
hdp2     dw 0
         ds 100
hdb1     dw 0                   ; blocks in the first file
hdbt     dw 0                   ; blocks in all
hdname   dw hdn_e-hdn_s         ; DISK in GST.CONFIG (path [+ path2])
hdn_s    asc '/PRODOS32MB/MSDOSVOL'
hdn_e    ds 100
hd2openp dw 3
hd2ref   dw 0
         adrl hd2p1
         dw 3
hd2xopenp dw 3
hd2xref  dw 0
         adrl hd2p2
         dw 3
hd2p1    dw 0
         ds 100
hd2p2    dw 0
         ds 100
hd2b1    dw 0
hd2bt    dw 0
hd2name  dw 0                   ; DISK2 in GST.CONFIG (path [+ path2])
hd2n_s   ds 100
hd2on    dw 0
hd2cyl   dw 0
m_hd2    asc 'PC hard disk D: ',00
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


* ---- debug: step by step (dbgon = 1 in the debug build) ----
* Before each startup call: "#nn" and a key. In the main loop the same
* for the first 2 passes, numbers from $80.
dbgon    dw 0
dstepn   dw 1
ds_vbl   dw 0
dpassn   dw 0
dstep    php                    ; jsr dstep / dw n: step n, then a key
         rep #$30
         pha
         phx
         lda 6,s                ; return address - 1: the dw follows
         tax
         lda: 1,x
         sta dstepn
         txa
         clc
         adc #2
         sta 6,s
         lda dbgon
         beq :x
         lda dstepn
         cmp #$80               ; main loop steps: the first pass only
         bcc :p
         cmp #$FF
         beq :p
         lda dpassn
         bne :x
:p       lda #'#'
         sep #$20
         jsr putc
         rep #$20
         lda dstepn
         jsr puthex8
         sep #$20
         ldx #360               ; a key, or 3 s (360 edges of the VBL bit)
         ldal $00C019
         and #$80
         sta ds_vbl
:k       ldal $00C000
         bmi :kk
         ldal $00C019
         and #$80
         cmp ds_vbl
         beq :k
         sta ds_vbl
         dex
         bne :k
         bra :kn
:kk      stal $00C010
:kn      lda #' '
         jsr putc
         rep #$20
:x       plx
         pla
         plp
         rts
dpass    php
         pha
         lda dpassn
         cmp #1
         bcs :x
         inc dpassn
:x       pla
         plp
         rts


* debug status, last text row: accesses, last port, $CF32, $CF31
dstat    lda row
         pha
         lda col
         pha
         lda #23
         sta row
         stz col
         ldx #m_dst1
         jsr puts
         lda nacc
         jsr puthex16
         ldx #m_dst2
         jsr puts
         lda acc_port
         jsr puthex16
         ldx #m_dst3
         jsr puts
         jsr claim
         sep #$20
         ldal PWAIT
         rep #$20
         and #$00FF
         jsr puthex8
         ldx #m_dst4
         jsr puts
         sep #$20
         ldal CTLSET
         rep #$20
         and #$00FF
         jsr puthex8
         pla
         sta col
         pla
         sta row
         rts
m_dst1   asc 'acc ',00
m_dst2   asc ' port ',00
m_dst3   asc ' 32:',00
m_dst4   asc ' 31:',00

* ---- text screen ----

scrinit  sep #$20
         ldal $00C029           ; NEWVIDEO, kept for the quit
         sta oldvideo
         and #$1F               ; Super Hi-Res off; bit 0 (bank latch)
         stal $00C029           ; must stay as it is on a real IIgs
         lda #$00
         stal $00C00D           ; 80 columns, like the PC's screen
         stal $00C00F           ; the character set with lower case
         stal $00C051           ; text
         stal $00C054           ; page 1
         rep #$20
         ldx #0
         lda #$A0A0
:cl      stal TEXTPAGE,x        ; odd columns (bank $E0)
         stal TEXTPAGE+$10000,x ; even columns (bank $E1)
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
putc     cmp #13                ; 80 columns: even columns in bank $E1,
         beq :nl                ; odd ones in $E0, at column / 2
         pha
         rep #$20
         lda col
         lsr
         sta pc_half
         lda row
         asl
         tax
         lda rowaddr,x
         clc
         adc pc_half
         tax
         sep #$20
         lda col
         lsr
         bcs :odd
         pla
         ora pc_or
         stal TEXTPAGE-$400+$10000,x
         bra :nx
:odd     pla
         ora pc_or
         stal TEXTPAGE-$400,x
:nx      inc col
         lda col
         cmp #80
         bcc :r
:nl      rep #$20
         jsr newline
         sep #$20
:r       rts
         mx %00

pc_half  dw 0
pc_or    dw $80                 ; $80 normal text; 0 for MouseText ($40-$5F)
lmargin  dw 0

* the box around the first three lines, as a PC's BIOS shows its banner:
* _ on top, MouseText side bars ($5A, $5F) and the top line ($4C) below
drawbox  stz row
         ldx #80
:t       lda #'_'
         jsr putc1
         dex
         bne :t
         lda #1
         sta row
:s       stz col
         stz pc_or
         lda #$5F               ; the bar on the cell's left side
         jsr putc1
         lda #79
         sta col
         lda #$5A
         jsr putc1
         lda #$80
         sta pc_or
         inc row
         lda row
         cmp #6                 ; a blank line over and under the text
         bcc :s
         stz col
         stz pc_or
         ldx #80
:b       lda #$4C
         jsr putc1
         dex
         bne :b
         lda #$80
         sta pc_or
         lda #2
         sta row
         lda #2
         sta col
         sta lmargin
         rts
* the box is done: on below it
boxend   stz lmargin
         stz col
         lda #7
         sta row
         rts
* one character at row, col (16-bit mode in and out; no wrap)
putc1    phx
         ldy row                ; putc wraps after column 79: keep the row
         phy
         sep #$20
         jsr putc
         rep #$20
         ply
         sty row
         plx
         rts

newline  lda lmargin
         sta col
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

* one digit (A, 0-9)
putdig   and #$000F
         clc
         adc #'0'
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
biosname2 strl '*/GST/AEPCBIOS'
readp    dw 4
readref  dw 0
readbuf  adrl 0
         adrl BIOSMAX
readtx   adrl 0
closep   dw 1
closeref dw 0

m_title asc 'GS Transporter 0.6 - the PC Transporter under GS/OS'
 dfb 13
 asc '(C) 2026 Michele Di Paola - MIT License'
 dfb $00
m_find asc 'PC Transporter in slot '
 dfb $00
m_nocard asc 'none found.'
 dfb $0D
 dfb $00
m_reset asc 'V30 halted, reset, ports cleared.'
 dfb $00
m_bios asc 'BIOS: '
 dfb 0
m_biosok asc 'AEPCBIOS, $'
 dfb $00
m_bytes asc ' bytes'
 dfb $00
m_err asc 'AEPCBIOS not found, error $'
 dfb $00
m_biosh asc 'Copy AEPCBIOS from your PC Transporter'
 dfb 13
 asc 'disk (the AEPC folder) into SYSTEM on'
 dfb 13
 asc 'this volume, then start again.'
 dfb 13,13,$00
m_hderr asc 'not found (see DISK in'
 dfb 13
 asc 'SYSTEM/GST.CONFIG), error $'
 dfb $00
m_eth asc 'Ether: network card in slot '
 dfb 0
m_run asc 'V30 running the BIOS.'
 dfb $00
m_hd asc 'PC hard disk: '
 dfb 0
m_cylh asc 'last cylinder '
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
m_anykey asc 'Press a key to quit.'
 dfb 0
m_quit asc 'Open Apple-Esc: settings.'
 dfb 13
 asc 'Open Apple-Control-Q: quit.'
 dfb 13,13
 asc 'Booting the card now...'
 dfb $00

BIOSMAX  = 32768
