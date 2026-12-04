* ---------------- coloured text (7.6) ----------------
* 640 mode has 4 colours a pixel, but each scan line picks one of 16
* palettes. Each text row (8 lines) gets a palette with the colours it
* uses: up to 4, the ones most cells use (the others take the nearest).
* Rows with the same colours share a palette, and a palette with room
* takes another row's colours too. A cell is drawn with its colours'
* indices in its row's palette: font bits -> foreground, the rest ->
* background. Attribute bit 7 blinks the foreground (3D8 bit 5 on) or
* lights the background.

         mx %00
* the mode is now text: no palette in use yet, every row to be looked at
textinit ldx #30
:s       stz slotn,x
         stz slotref,x
         dex
         dex
         bpl :s
         ldx #48
         lda #$FFFF
:r       sta rowslot,x
         dex
         dex
         bpl :r
         rts

* blinking: every 16 ticks the blinking cells' foreground goes on or off
blinkchk lda cga_pcmode
         and #$0020
         sta blinkon
         beq :r
         lda tnow
         sec
         sbc tblink
         cmp #16
         bcc :r
         lda tnow
         sta tblink
         lda blinkoff
         eor #1
         sta blinkoff
         ldy #0                 ; the blinking cells: drawn again
:l       lda [8],y
         bit #$8000
         beq :n
         lda #$FFFF
         sta [12],y
:n       iny
         iny
         cpy tbytes
         bcc :l
:r       rts

* compare and draw the rows that changed
drawtext lda #80
         ldx smode
         beq :w
         lda #40
:w       sta tcols
         asl
         sta trb
         stz trow
         stz tro
         stz tsh
:row     jsr rowchg
         bcc :next
         jsr rowscan
         jsr rowpick
         jsr rowdraw
:next    lda tro
         clc
         adc trb
         sta tro
         lda tsh
         clc
         adc #1280
         sta tsh
         inc trow
         lda trow
         cmp #25
         bcc :row
         rts

* C set if the row has a cell that changed (or no palette yet)
rowchg   lda trow
         asl
         tax
         lda rowslot,x
         cmp #$FFFF
         beq :yes
         ldy tro
         ldx tcols
:l       lda [8],y
         cmp [12],y
         bne :yes
         iny
         iny
         dex
         bne :l
         clc
         rts
:yes     sec
         rts

* A = character (low) and attribute (high) -> tfg, tbg (0-15), cellw
cellcol  sta cellw
         xba
         and #$00FF
         sta cattr
         and #$000F
         sta tfg
         lda cattr
         lsr
         lsr
         lsr
         lsr
         sta tbg
         lda blinkon
         beq :r
         lda tbg                ; bit 7 blinks: 8 background colours
         and #$0007
         sta tbg
         lda cattr
         and #$0080
         beq :r
         lda blinkoff           ; the off half: no foreground
         beq :r
         lda tbg
         sta tfg
:r       rts

* the colours of the row, most used first, up to 4 -> dset, dn (bytes)
rowscan  ldx #30
:c       stz cnt,x
         dex
         dex
         bpl :c
         ldy tro
         lda tcols
         sta tk
:l       lda [8],y
         phy
         jsr cellcol
         lda cellw
         and #$00FF
         sta tch
         cmp #$DB               ; a full block shows no background
         beq :nb
         lda tbg
         asl
         tax
         inc cnt,x
:nb      lda tch                ; blanks show no foreground
         beq :nf
         cmp #$20
         beq :nf
         cmp #$FF
         beq :nf
         lda tfg
         cmp tbg
         beq :nf
         asl
         tax
         inc cnt,x
:nf      ply
         iny
         iny
         dec tk
         bne :l
         stz dn
:pick    stz tbest
         ldx #30
:p2      lda cnt,x
         cmp tbest
         beq :p3
         bcc :p3
         sta tbest
         stx tbx
:p3      dex
         dex
         bpl :p2
         lda tbest
         beq :done
         ldx tbx
         stz cnt,x
         txa
         lsr
         ldx dn
         sta dset,x
         inx
         inx
         stx dn
         cpx #8
         bcc :pick
:done    lda dn
         bne :r
         stz dset               ; nothing at all: black
         lda #2
         sta dn
:r       rts

* a palette (slot) for the row; tredraw set if its cells must be drawn
rowpick  lda trow
         asl
         tax
         lda rowslot,x
         sta told
         cmp #$FFFF
         beq :np
         asl
         tax
         dec slotref,x          ; the row lets its slot go
         lda told
         jsr fits               ; still has all its colours: keep it
         bcc :np
         lda told
         jmp :got
:np      lda #0                 ; a used slot with all of them
:l1      sta tp
         asl
         tax
         lda slotref,x
         beq :n1
         lda tp
         jsr fits
         bcc :n1
         lda tp
         jmp :got
:n1      lda tp
         inc
         cmp #16
         bcc :l1
         lda #0                 ; a used slot with room for the others
:l2      sta tp
         asl
         tax
         lda slotref,x
         beq :n2
         lda tp
         jsr room
         bcc :n2
         lda tp
         jsr slotpal
         jsr remap
         lda tp
         jmp :got
:n2      lda tp
         inc
         cmp #16
         bcc :l2
         lda #0                 ; a free slot
:l3      sta tp
         asl
         tax
         lda slotref,x
         bne :n3
         lda tp
         jsr slotset
         lda tp
         jsr slotpal
         lda tp
         bra :got
:n3      lda tp
         inc
         cmp #16
         bcc :l3
         jsr mostlike           ; none left: the one with most of them
:got     sta tp
         asl
         tax
         inc slotref,x
         lda trow
         asl
         tax
         lda tp
         sta rowslot,x
         lda trow
         sta tq
         lda tp
         sta tqs
         stz tredraw
         jsr rowmapc            ; colour -> index for this row
         bcc :m
         inc tredraw
:m       lda tp
         cmp told
         beq :r
         inc tredraw
         lda trow               ; the row's 8 scan lines: this palette
         asl
         asl
         asl
         tax
         lda tp
         ora #$0080
         sep #$20
         mx %10
         ldy #8
:scb     stal SCB,x
         inx
         dey
         bne :scb
         rep #$20
         mx %00
:r       rts

* slot A -> ts8 (its colours' offset), tsn (their count, in bytes)
slotsel  asl
         tax
         lda slotn,x
         sta tsn
         txa
         asl
         asl
         sta ts8
         rts

* C set if slot A has every colour of dset
fits     jsr slotsel
         ldy #0
:d       cpy dn
         bcs :yes
         lda dset,y
         jsr inslot
         bcc :no
         iny
         iny
         bra :d
:yes     sec
         rts
:no      clc
         rts

* C set if colour A is in the selected slot; ti = its index * 2
inslot   sta tcolor
         ldx ts8
         stz ti
:l       lda ti
         cmp tsn
         bcs :no
         lda slotcol,x
         cmp tcolor
         beq :yes
         inx
         inx
         lda ti
         clc
         adc #2
         sta ti
         bra :l
:yes     sec
         rts
:no      clc
         rts

* slot A gets the colours of dset it lacks, if they fit: C set
room     jsr slotsel
         stz tmiss
         ldy #0
:c       cpy dn
         bcs :cd
         lda dset,y
         jsr inslot
         bcs :h
         lda tmiss
         clc
         adc #2
         sta tmiss
:h       iny
         iny
         bra :c
:cd      lda tsn
         clc
         adc tmiss
         cmp #9
         bcs :no
         ldy #0
:a       cpy dn
         bcs :ad
         lda dset,y
         jsr inslot
         bcs :ah
         lda ts8
         clc
         adc tsn
         tax
         lda dset,y
         sta slotcol,x
         lda tsn
         clc
         adc #2
         sta tsn
:ah      iny
         iny
         bra :a
:ad      lda ts8
         lsr
         lsr
         tax
         lda tsn
         sta slotn,x
         sec
         rts
:no      clc
         rts

* slot A's colours = dset
slotset  jsr slotsel
         ldy #0
         ldx ts8
:l       cpy dn
         bcs :e
         lda dset,y
         sta slotcol,x
         inx
         inx
         iny
         iny
         bra :l
:e       lda ts8
         lsr
         lsr
         tax
         lda dn
         sta slotn,x
         rts

* the used slot with the most colours of dset -> A
mostlike stz tbest
         stz tbx
         lda #0
:l       sta tp
         jsr slotsel
         stz tmiss
         ldy #0
:c       cpy dn
         bcs :cd
         lda dset,y
         jsr inslot
         bcc :h
         inc tmiss
:h       iny
         iny
         bra :c
:cd      lda tmiss
         cmp tbest
         bcc :n
         beq :n
         sta tbest
         lda tp
         sta tbx
:n       lda tp
         inc
         cmp #16
         bcc :l
         lda tbx
         rts

* slot A -> its palette: entry e takes colour e AND 3 (all 4 pixel
* positions of 640 mode alike)
slotpal  sta tq2
         jsr slotsel
         lda tq2
         xba
         lsr
         lsr
         lsr                    ; slot * 32
         sta tpo
         stz te
:l       lda te
         and #$0003
         asl
         cmp tsn
         bcs :blk
         clc
         adc ts8
         tax
         lda slotcol,x
         asl
         tax
         lda rgbi,x
         bra :st
:blk     lda #0
:st      pha
         lda te
         asl
         clc
         adc tpo
         tax
         pla
         stal PAL,x
         inc te
         lda te
         cmp #16
         bcc :l
         rts

* row tq on slot tqs: colour -> index map; C set if it changed
rowmapc  lda tqs
         jsr slotsel
         lda tq
         asl
         asl
         asl
         asl
         sta tqm
         stz tchg
         stz tcc
:c       lda tcc
         jsr inslot
         bcs :have
         jsr nearest
:have    lda ti
         lsr
         pha
         lda tqm
         clc
         adc tcc
         tax
         pla
         sep #$20
         mx %10
         cmp rowmap,x
         beq :s
         sta rowmap,x
         lda #1
         sta tchg
:s       rep #$20
         mx %00
         inc tcc
         lda tcc
         cmp #16
         bcc :c
         lda tchg
         and #$00FF
         cmp #1
         rts

* the slot colour nearest to tcolor -> ti (index * 2)
nearest  lda #$FFFF
         sta tbd
         stz ti
         stz ti0
         ldx ts8
:l       lda ti0
         cmp tsn
         bcs :r
         lda tcolor
         asl
         asl
         asl
         asl
         clc
         adc slotcol,x
         tay
         lda cdist,y
         and #$00FF
         cmp tbd
         bcs :n
         sta tbd
         lda ti0
         sta ti
:n       inx
         inx
         lda ti0
         clc
         adc #2
         sta ti0
         bra :l
:r       rts

* other rows on slot tp: map again; a row whose map changed is drawn again
remap    lda #0
:l       sta tq
         cmp trow
         beq :n
         asl
         tax
         lda rowslot,x
         cmp tp
         bne :n
         sta tqs
         jsr rowmapc
         bcc :n
         lda tq
         ldx trb
         jsr mul
         tay
         ldx tcols
         lda #$FFFF
:i       sta [12],y
         iny
         iny
         dex
         bne :i
:n       lda tq
         inc
         cmp #25
         bcc :l
         rts

* draw the row's cells that changed (all of them if tredraw)
rowdraw  ldy tro
         lda tsh
         sta tcsh
         lda tcols
         sta tk2
:l       lda tredraw
         bne :d
         lda [8],y
         cmp [12],y
         beq :n
:d       lda [8],y
         sta [12],y
         sty celly
         jsr drawc
         ldy celly
:n       iny
         iny
         lda tcsh
         clc
         adc cstep
         sta tcsh
         dec tk2
         bne :l
         rts

* a cell (A) of row trow at SHR offset tcsh
drawc    jsr cellcol
         lda trow
         asl
         asl
         asl
         asl
         sta tqm
         clc
         adc tfg
         tax
         lda rowmap,x
         and #$00FF
         asl
         tax
         lda cmask,x
         sta cfm
         lda tqm
         clc
         adc tbg
         tax
         lda rowmap,x
         and #$00FF
         asl
         tax
         lda cmask,x
         sta cbg
         eor cfm
         sta cxor
         lda cellw
         and #$00FF
         asl
         asl
         asl
         tay
         lda tcsh
         sta shroff
         lda #8
         sta crow
         lda smode
         bne :c40
:l       lda font,y             ; 80 columns: 8 pixels -> 2 bytes
         and #$00FF
         asl
         tax
         lda expw+512,x
         and cxor
         eor cbg
         ldx shroff
         stal SHR,x
         lda shroff
         clc
         adc #160
         sta shroff
         iny
         dec crow
         bne :l
         rts
:c40     lda font,y             ; 40 columns: each half doubled
         and #$00FF
         sta ctmp
         lsr
         lsr
         lsr
         lsr
         tax
         lda dbl,x
         and #$00FF
         asl
         tax
         lda expw+512,x
         and cxor
         eor cbg
         ldx shroff
         stal SHR,x
         lda ctmp
         and #$000F
         tax
         lda dbl,x
         and #$00FF
         asl
         tax
         lda expw+512,x
         and cxor
         eor cbg
         ldx shroff
         stal SHR+2,x
         lda shroff
         clc
         adc #160
         sta shroff
         iny
         dec crow
         bne :c40
         rts

* the cursor: an underline (rows 6 and 7) in the cell's foreground colour
curdraw  lda curidx
         cmp #$FFFF
         bne :c
         rts
:c       tay
         lda [8],y
         jsr cellcol
         lda currow
         asl
         asl
         asl
         asl
         clc
         adc tfg
         tax
         lda rowmap,x
         and #$00FF
         asl
         tax
         lda cmask,x
         sta cfm
         lda currow             ; row * 1280
         xba
         asl
         asl
         sta drow
         lda currow
         xba
         clc
         adc drow
         sta drow
         lda curcol
         ldx cstep
         jsr mul
         clc
         adc drow
         clc
         adc #6*160
         tax
         lda cfm
         stal SHR,x
         stal SHR+160,x
         ldy smode
         beq :r
         stal SHR+2,x
         stal SHR+162,x
:r       rts

cmask    dw $0000,$5555,$AAAA,$FFFF
tcols    dw 80
trb      dw 160
trow     dw 0
tro      dw 0
tsh      dw 0
tcsh     dw 0
tk       dw 0
tk2      dw 0
dn       dw 0
tbest    dw 0
tbx      dw 0
told     dw 0
tp       dw 0
ts8      dw 0
tsn      dw 0
ti       dw 0
ti0      dw 0
tbd      dw 0
tcolor   dw 0
tmiss    dw 0
tq       dw 0
tq2      dw 0
tqs      dw 0
tqm      dw 0
tpo      dw 0
te       dw 0
tchg     dw 0
tcc      dw 0
tredraw  dw 0
tfg      dw 0
tbg      dw 0
tch      dw 0
cfm      dw 0
cbg      dw 0
cxor     dw 0
blinkon  dw 0
blinkoff dw 0
tblink   dw 0
comp_on  dw 1                   ; COMPOSITE: 0 off, 1 auto (640 with the
                                ; colour burst), 2 on (320 too)
cnt      ds 32
dset     ds 8
slotn    ds 32
slotref  ds 32
slotcol  ds 128
rowslot  ds 50
rowmap   ds 400


