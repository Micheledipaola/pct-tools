* GS Transporter Tools - Card > Diagnostics...: what GS Transporter will
* find. The card and its slot, the network card of GST.CONFIG, AEPCBIOS,
* the disks, the IIgs memory and system, and what each slot holds.
* The window is rWindParam1 2 (res/gst.prez): its labels are controls, the
* values are worked out here first and drawn by diagdraw.

DV       = 32                   ; a value: length byte + 31
DROWS    = 9
RP       = $F0                  ; our direct page: a long pointer

diag     jsr WaitCursor
         jsr dgather
         jsr InitCur
         pha
         pha
         pea 0
         pea 0
         pea 0
         pea 0
         lda pbank
         pha
         pea diagdraw
         pea 0
         pea 0
         pea 2                  ; rWindParam1 2
         pea 0
         pea 2
         pea $800E
         TOOL $610E             ; NewWindow2
         pla
         sta swin
         pla
         sta swin+2
         bcc :ok
         rts
:ok      lda swin+2
         pha
         lda swin
         pha
         TOOL $1B04             ; SetPort
:loop    pha
         pha
         lda pbank
         pha
         pea taskrec
         pea 0
         pea 0
         pea 0
         pea 0
         pea 0
         pea 0
         pea 0
         TOOL $640E             ; DoModalWindow
         pla
         sta hit
         pla
         lda hit
         cmp #1
         bne :loop
         lda swin+2
         pha
         lda swin
         pha
         TOOL $0B0E             ; CloseWindow
         rts
WaitCursor TOOL $0A12
         rts
InitCur  TOOL $CA04
         rts

* the content: the frame as in Settings, then the values
diagdraw phb
         phk
         plb
         jsr frame
         ldy #0                 ; the values, beside their labels
:v       sty dk
         tya
         asl
         tax
         lda drowy,x
         pea 250
         pha
         TOOL $3A04             ; MoveTo
         lda dk
         ldx #DV
         jsr mul
         clc
         adc #dvals
         jsr dstr
         ldy dk
         iny
         cpy #DROWS
         bcc :v
         ldy #1                 ; and the slots
:s       sty dk
         tya
         asl
         tax
         lda drowy,x
         pea 440
         pha
         TOOL $3A04
         lda dk
         clc
         adc #'0'
         sep #$20
         sta dnum+1
         rep #$20
         lda #dnum
         jsr dstr
         pea 456
         ldx dk
         txa
         asl
         tax
         lda drowy,x
         pha
         TOOL $3A04
         lda dk
         ldx #DV
         jsr mul
         clc
         adc #dslots
         jsr dstr
         ldy dk
         iny
         cpy #8
         bcc :s
         plb
         rtl
dstr     tax                    ; DrawString: the Pascal string at A
         lda pbank
         pha
         phx
         TOOL $A504
         rts
drowy    dw 14,28,42,56,70,84,98,112,126 ; baselines of the rows
mul      stx dm                 ; A * X (small numbers)
         tax
         lda #0
         cpx #0
         beq :r
:l       clc
         adc dm
         dex
         bne :l
:r       rts

* ---- working out the values ----
dgather  ldx #0                 ; all empty
         lda #0
:z       sta dvals,x
         inx
         inx
         cpx #DV*17
         bcc :z
         stz dethk
         stz deth
         jsr cfgload            ; GST.CONFIG (Settings' code reads it)
* 0: the card
         jsr pctfind
         sta dpct
         lda #dvals
         sta dd
         lda dpct
         beq :nopct
         lda #$1101             ; "slot 6"
         jsr dres
         lda dpct
         jsr ddec
         bra :net
:nopct   lda #$1102
         jsr dres
* 1: the network card of GST.CONFIG
:net     lda #dvals+DV
         sta dd
         lda #5*2               ; ETHER
         sta sk
         jsr kwfind
         lda vbuf
         and #$00FF
         beq :nunset
         lda vbuf+1
         and #$00FF
         sec
         sbc #'0'
         beq :nunset
         cmp #8
         bcs :nunset
         sta deth
         jsr ethfind            ; A: 1 CoGS, 2 Uthernet II, 0 none
         sta dethk
         beq :nnone
         dec a
         beq :cogs
         lda #m_uth
         bra :nput
:cogs    lda #m_cogs
:nput    jsr dcat
         lda #m_comma
         jsr dcat
         lda #$1101
         jsr dres
         lda deth
         jsr ddec
         bra :bios
:nnone   lda #$1106             ; "nothing in slot 3"
         jsr dres
         lda deth
         jsr ddec
         bra :bios
:nunset  stz deth
         lda #$1103
         jsr dres
* 2: AEPCBIOS, where GS Transporter looks
:bios    lda #DV*2+dvals
         sta dd
         lda #bios1
         jsr dexist
         bcc :bf
         lda #bios2
         jsr dexist
         bcc :bf
         lda #$1102
         jsr dres
         bra :disks
:bf      lda #$1105
         jsr dres
* 3-6: the disks: their size (two parts: both)
:disks   ldy #0
:dk      sty dk
         tya
         asl
         sta sk                 ; DISK, DISK2, FLOPPYA, FLOPPYB
         lda dk
         clc
         adc #3
         ldx #DV
         jsr mul
         clc
         adc #dvals
         sta dd
         jsr kwfind
         jsr ddisk
         ldy dk
         iny
         cpy #4
         bcc :dk
* 7: the IIgs memory
         lda #DV*7+dvals
         sta dd
         pha
         pha
         TOOL $1D02             ; TotalMem
         jsr kbytes
         jsr ddec
         lda #m_kb
         jsr dcat
         lda #m_comma
         jsr dcat
         pha
         pha
         TOOL $1B02             ; FreeMem
         jsr kbytes
         jsr ddec
         lda #m_kb
         jsr dcat
         lda #$1104             ; " free"
         jsr dres
* 8: the system
         lda #DV*8+dvals
         sta dd
         lda #m_gsos
         jsr dcat
         GSOS $202A;gvparm      ; GetVersionGS
         lda gvparm+2
         xba
         and #$007F             ; 6.0.4: $0604
         jsr ddec
         lda #m_dot
         jsr dcat
         lda gvparm+2
         and #$00F0
         lsr
         lsr
         lsr
         lsr
         jsr ddec
         lda #m_dot
         jsr dcat
         lda gvparm+2
         and #$000F
         jsr ddec
* the slots
         ldy #1
:sl      sty dk
         tya
         ldx #DV
         jsr mul
         clc
         adc #dslots
         sta dd
         jsr dslot
         ldy dk
         iny
         cpy #8
         bcc :sl
         rts

* what slot dk holds
dslot    lda dk
         cmp dpct
         bne :e
         lda #m_pct
         jmp dcat
:e       cmp deth
         bne :c
         lda dethk
         beq :c
         cmp #1
         bne :u
         lda #m_cogs
         jmp dcat
:u       lda #m_uth
         jmp dcat
:c       jsr slotcard           ; C set: the built-in port
         bcs :int
         lda dk                 ; a card: a disk card's ROM says so
         ora #$C0
         xba
         and #$FF00
         sta :a1+1
         sta :a2+1
         sta :a3+1
         sta :a4+1
         sep #$20
         ldx #$01
:a1      ldal $00C000,x
         cmp #$20
         bne :card
         ldx #$03
:a2      ldal $00C000,x
         bne :card
         ldx #$05
:a3      ldal $00C000,x
         cmp #$03
         bne :card
         ldx #$07
:a4      ldal $00C000,x
         rep #$20
         and #$00FF
         beq :sp
         lda #$1119             ; a disk card
         jmp dres
:sp      lda #$111A             ; SmartPort
         jmp dres
:card    rep #$20
         lda #$1118             ; a card
         jmp dres
:int     lda dk                 ; the built-in port of that slot
         clc
         adc #$1110
         jmp dres
* slotcard: slot dk set to "Your card" in the Control Panel? C clear: yes
slotcard sep #$20
         lda dk
         cmp #3
         bne :ss
         ldal $00C017           ; slot 3: RDC3ROM
         rep #$20
         and #$0080
         beq :no
         clc
         rts
:ss      ldal $00C02D           ; SLTROMSEL: a bit for each slot
         sta dtmp
         rep #$20
         ldx dk
:sh      lsr dtmp
         dex
         bpl :sh                ; bit dk is now in C
         bcs :yes
:no      sec
         rts
:yes     clc
         rts

* a disk of GST.CONFIG (vbuf): its size, or not set / not found
ddisk    lda vbuf
         and #$00FF
         bne :set
         lda #$1103
         jmp dres
:set     stz dsize
         ldx #1                 ; the first part: up to a +
         jsr dpart
         bcs :nf
         lda dpos
         cmp vlen1
         bcs :show
         ldx dpos               ; a second part
         inx
         jsr dpart
         bcs :nf
:show    lda dsize              ; KB; from 1024 KB on, MB
         cmp #1024
         bcc :kb
         clc
         adc #512
         xba
         lsr
         lsr
         and #$003F
         jsr ddec
         lda #m_mb
         jmp dcat
:kb      jsr ddec
         lda #m_kb
         jmp dcat
:nf      lda #$1102
         jmp dres
* dpart: the path in vbuf from X (to a + or the end, no spaces around) ->
* GetFileInfo; its size in KB added to dsize. C set: not there
dpart    lda vbuf
         and #$00FF
         sta vlen1
:sp      cpx vlen1              ; X counts from 1 (vbuf+X)
         beq :g
         bcs :g
         lda vbuf,x
         and #$00FF
         cmp #' '
         bne :g
         inx
         bra :sp
:g       ldy #0
:c       cpx vlen1
         beq :c1
         bcs :e
:c1      lda vbuf,x
         and #$00FF
         cmp #'+'
         beq :e
         sep #$20
         sta gfpath+2,y
         rep #$20
         inx
         iny
         bra :c
:e       stx dpos
:t       cpy #0                 ; no spaces at the end
         beq :n
         lda gfpath+1,y
         and #$00FF
         cmp #' '
         bne :n
         dey
         bra :t
:n       sty gfpath
         lda #gfpath
         jsr dexist
         bcs :r
         lda gfinfo+36          ; EOF / 1024
         xba
         lsr
         lsr
         and #$003F
         sta dtmp
         lda gfinfo+38
         asl
         asl
         asl
         asl
         asl
         asl
         ora dtmp
         clc
         adc dsize
         sta dsize
         clc
:r       rts
* dexist: GetFileInfo of the GS/OS string at A; C clear: it is there
dexist   sta gfinfo+2
         GSOS $2006;gfinfo
         rts
* kbytes: the long result on the stack (under the return) / 1024 -> A
kbytes   pla
         sta dret
         pla
         sta dtmp
         pla
         asl
         asl
         asl
         asl
         asl
         asl
         sta dtmp2
         lda dtmp
         xba
         lsr
         lsr
         and #$003F
         ora dtmp2
         sta dtmp2
         lda dret
         pha
         lda dtmp2
         rts

* ---- text into the value at dd ----
dcat     tax                    ; a Pascal string of ours
         lda: 0,x
         and #$00FF
         beq :r
         sta dcnt
:l       inx
         lda: 0,x
         phx
         jsr dputc
         plx
         dec dcnt
         bne :l
:r       rts
dres     sta dtmp               ; rPString A, from the resource fork
         pha
         pha
         pea $8006
         pea 0
         lda dtmp
         pha
         TOOL $0E1E             ; LoadResource
         pla
         sta RP+4
         pla
         sta RP+6
         bcs :r
         ldy #2
         lda [RP+4],y
         sta RP+2
         lda [RP+4]
         sta RP
         lda [RP]
         and #$00FF
         beq :r
         sta dcnt
         ldy #1
:l       lda [RP],y
         phy
         jsr dputc
         ply
         iny
         dec dcnt
         bne :l
:r       rts
dputc    ldx dd                 ; a character (if there is room)
         pha
         lda: 0,x
         and #$00FF
         cmp dmax
         bcs :full
         inc a
         sep #$20
         sta: 0,x
         rep #$20
         sta dtmp2
         txa
         clc
         adc dtmp2
         tax
         pla
         sep #$20
         sta: 0,x
         rep #$20
         rts
:full    pla
         rts
ddec     stz dnd                ; A in decimal
         ldx #0
:d       cmp #10                ; digits, last first, onto the stack
         bcc :last
         jsr div10
         pha                    ; quotient on the stack; the digit is in Y
         tya
         ldx dnd
         sta ddig,x
         inc dnd
         pla
         bra :d
:last    ldx dnd
         sta ddig,x
         inc dnd
:o       dec dnd
         bmi :r
         ldx dnd
         lda ddig,x
         and #$00FF
         clc
         adc #'0'
         jsr dputc
         bra :o
:r       rts
div10    ldy #0                 ; A / 10 -> A, the remainder in Y
         sta dtmp
         lda #0
         ldx #16
:l       asl dtmp
         rol a
         cmp #10
         bcc :n
         sbc #10
         inc dtmp
:n       dex
         bne :l
         tay
         lda dtmp
         rts

* ---- the hardware ----
* pctfind: the PC Transporter, as GS Transporter finds it (slots 7..1),
* without writing anything into its RAM -> its slot in A, or 0
pctfind  php
         sei
         sep #$30
         mx %11
         lda #7
         sta dsl
:next    lda dsl
         ora #$C0
         sta :rom+2             ; touch $Cn00: the card takes $C800
         ldal $00CFFF
:rom     ldal $00C000
         ldal $00CF00
         tax
         ldal $00CF01
         tay
         txa
         cmpl $00CF00
         bne :no
:inc     inx
         ldal $00CF03           ; reading the data counts the pointer up
         txa
         cmpl $00CF00
         bne :no
         cpx #0
         bne :inc
         iny
         tya
         cmpl $00CF01
         bne :no
         lda #$0A               ; window RAM answers in one of two modes
         stal $00CF05
         stal $00CF06
         lda #3
         sta dmode
         jsr :win
         beq :yes
         lda #1
         sta dmode
         jsr :win
         beq :yes
:no      dec dsl
         bne :next
:yes     ldal $00CFFF           ; give the $C800 space back
         rep #$30
         mx %00
         plp
         lda dsl
         and #$00FF
         rts
         mx %11
:win     stal $00CF37
         lda #$A5
         stal $00CC00
         cmpl $00CC00
         bne :wr
         lsr
         stal $00CC00
         cmpl $00CC00
:wr      rts
         mx %00
* ethfind: the network card in slot deth -> A: 1 CoGS, 2 Uthernet II, 0
* (as PCTPKT tells them apart; registers at $C080 + slot * 16)
ethfind  lda deth
         asl
         asl
         asl
         asl
         tax
         sep #$20
         lda #0                 ; CoGS: ID $A2, a version, a status
         stal $00C085,x
         ldal $00C085,x
         cmp #$A2
         bne :w
         ldal $00C086,x
         beq :w
         ldal $00C081,x
         cmp #$FF
         beq :w
         rep #$20
         lda #1
         rts
         mx %10
:w       lda #$03               ; W5100: indirect mode, then its address
         stal $00C084,x         ; registers read back what was written
         lda #$00
         stal $00C085,x
         lda #$1A
         stal $00C086,x
         ldal $00C085,x
         bne :n
         ldal $00C086,x
         cmp #$1A
         bne :n
         rep #$20
         lda #2
         rts
:n       rep #$20
         mx %00
         lda #0
         rts
* ---- data ----
dpct     dw 0
dmode    dw 0                   ; the window selection that answered: 3, 1
dmax     dw DV-1                ; the longest text dputc makes
deth     dw 0
dethk    dw 0
dsl      dw 0
dk       dw 0
dd       dw 0
dm       dw 0
dcnt     dw 0
dtmp     dw 0
dtmp2    dw 0
dret     dw 0
dsize    dw 0
dpos     dw 0
dnd      dw 0
vlen1    dw 0
ddig     ds 8
dnum     str '0'
m_uth    str 'Uthernet II'
m_cogs   str 'CoGS'
m_pct    str 'PC Transporter'
m_kb     str ' KB'
m_mb     str ' MB'
m_comma  str ', '
m_dot    str '.'
m_gsos   str 'GS/OS '
bios1    dw 10
         asc '1:AEPCBIOS'
bios2    dw 14
         asc '*/GST/AEPCBIOS'
gvparm   dw 1
         dw 0
gfinfo   dw 10                  ; GetFileInfo: the EOF at +36
         adrl gfpath
         ds 40
gfpath   ds 104
dvals    ds DV*DROWS
dslots   ds DV*8
