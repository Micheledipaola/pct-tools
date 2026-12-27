* GS Transporter Tools - Exchange > Convert Files...: tables. CSV, dBASE,
* Lotus 1-2-3 (WKS, WK1), AppleWorks data base and spreadsheet are read into
* the cell store; the store is written as an AppleWorks spreadsheet or data
* base, or as CSV. cvfrom: 7 CSV, 8 dBASE, 9 Lotus, 10 AppleWorks DB, 11 SS;
* cvto: 6 spreadsheet, 7 data base, 8 CSV with commas, 9 with semicolons.

* ---------------- the cell store ----------------
* In the IIgs's free memory: 32 KB pieces with the cells one after the other,
* and 64 KB with the first cell of each row. A cell: +0 the next one of its
* row (long), +4 column, +6 type, +7 length, +8 data. In column order.
* Types: 1 label (bits 4-7: AppleWorks's alignment), 2 number (2 bytes of
* AppleWorks's flags, a double), 3 formula (the same, then AppleWorks's
* tokens), 4 date (YYYYMMDD), 5 text that may be a number, 7 a repeated
* character; 0 is a deleted cell.
STP      = $40                  ; the current cell
STH      = $44                  ; the rows
STN      = $48                  ; a new cell
STQ      = $4C
STMAXR   = 16383
STPIECE  = 32768
STMAXN   = 120                  ; pieces

stinit   stz stnh
         stz strows
         stz stcols
         stz stfree
         stz stfree+2
         lda #$FFFF
         sta stlrow
         lda #0                 ; 64 KB
         jsr stget
         bcs :r
         lda STN
         sta STH
         lda STN+2
         sta STH+2
         ldy #0
         tya
:z       sta [STH],y
         iny
         iny
         bne :z
         clc
:r       rts
* A bytes (0: 64 KB) of memory -> STN; C set: cverr
stget    ldx #0
         tay
         bne :1
         inx
:1       pha                    ; the result
         pha
         phx
         phy
         lda userid
         pha
         pea $C018              ; locked, fixed, inside a bank
         pea 0
         pea 0
         TOOL $0902             ; NewHandle
         sta cvnb
         pla
         sta STQ
         pla
         sta STQ+2
         bcc :ok
         lda cvnb
         sta cverr
         rts
:ok      lda stnh
         asl
         asl
         tax
         lda STQ
         sta sthnd,x
         lda STQ+2
         sta sthnd+2,x
         inc stnh
         ldy #2
         lda [STQ],y
         sta STN+2
         lda [STQ]
         sta STN
         clc
         rts
stdone   lda stnh               ; give it all back
         beq :r
         dec
         sta stnh
         asl
         asl
         tax
         lda sthnd+2,x
         pha
         lda sthnd,x
         pha
         TOOL $1002             ; DisposeHandle
         bra stdone
:r       rts

* add a cell: strow, stcol, sttyp, stlen, stdat; C set: cverr
stadd    lda strow              ; out of reach: counted
         cmp #STMAXR
         bcs :cut
         lda stcol
         cmp #255
         bcc :in
:cut     inc cvcut
         clc
         rts
:in      lda stlen
         clc
         adc #9
         and #$FFFE
         sta stsz
         lda stfree
         cmp stsz
         bcs :room
         lda stnh
         cmp #STMAXN
         bcc :new
         lda #$0201             ; out of memory
         sta cverr
         rts
:new     lda #STPIECE
         jsr stget
         bcc :got
         rts
:got     lda STN
         sta stcp
         lda STN+2
         sta stcp+2
         lda #STPIECE
         sta stfree
:room    lda stcp
         sta STN
         clc
         adc stsz
         sta stcp
         lda stcp+2
         sta STN+2
         lda stfree
         sec
         sbc stsz
         sta stfree
         lda #0
         sta [STN]
         ldy #2
         sta [STN],y
         ldy #4
         lda stcol
         sta [STN],y
         ldy #6
         lda stlen
         xba
         ora sttyp
         sta [STN],y
         ldy #8
         ldx #0
:c       cpx stlen
         bcs :cd
         lda stdat,x
         sta [STN],y
         inx
         inx
         iny
         iny
         bra :c
:cd      lda strow              ; how big the table is
         inc
         cmp strows
         bcc :m1
         sta strows
:m1      lda stcol
         inc
         cmp stcols
         bcc :m2
         sta stcols
:m2      lda strow              ; after the last cell added?
         cmp stlrow
         bne :find
         lda stcol
         cmp stlcol
         bcc :find
         lda stlp
         sta STP
         lda stlp+2
         sta STP+2
         bra :tail
:find    lda strow
         asl
         asl
         tay
         sty stry
         lda [STH],y
         sta STP
         iny
         iny
         lda [STH],y
         sta STP+2
         ora STP
         beq :head              ; the row was empty
         ldy #4
         lda [STP],y
         cmp stcol
         beq :walk
         bcs :first             ; before all the others
:walk    lda [STP]
         sta STQ
         ldy #2
         lda [STP],y
         sta STQ+2
         ora STQ
         beq :tail
         ldy #4
         lda [STQ],y
         cmp stcol
         beq :w1
         bcs :mid
:w1      lda STQ
         sta STP
         lda STQ+2
         sta STP+2
         bra :walk
:mid     lda STQ                ; between STP and STQ
         sta [STN]
         ldy #2
         lda STQ+2
         sta [STN],y
         jsr :link
         bra :notail
:first   lda STP
         sta [STN]
         ldy #2
         lda STP+2
         sta [STN],y
         jsr :hd
:notail  lda #$FFFF
         sta stlrow
         clc
         rts
:head    jsr :hd
         bra :last
:tail    jsr :link
:last    lda strow
         sta stlrow
         lda stcol
         sta stlcol
         lda STN
         sta stlp
         lda STN+2
         sta stlp+2
         clc
         rts
:link    lda STN
         sta [STP]
         ldy #2
         lda STN+2
         sta [STP],y
         rts
:hd      ldy stry
         lda STN
         sta [STH],y
         iny
         iny
         lda STN+2
         sta [STH],y
         rts

* the first cell of row A, the next one: stcol, sttyp, stlen; its data at
* [STP],8. C set: no more
stfirst  asl
         asl
         tay
         lda [STH],y
         sta STQ
         iny
         iny
         lda [STH],y
         sta STQ+2
         bra stn1
stnext   lda [STP]
         sta STQ
         ldy #2
         lda [STP],y
         sta STQ+2
stn1     lda STQ
         ora STQ+2
         beq :no
         lda STQ
         sta STP
         lda STQ+2
         sta STP+2
         ldy #4
         lda [STP],y
         sta stcol
         ldy #6
         lda [STP],y
         pha
         xba
         and #$00FF
         sta stlen
         pla
         and #$00FF
         sta sttyp
         beq stnext             ; a deleted one
         clc
         rts
:no      sec
         rts

* ---------------- the conversion ----------------
* the source is open; C set: cverr
tbrun    lda cvfrom             ; these have the names of the fields
         cmp #8
         beq :nm
         cmp #10
         bne :nn
:nm      lda #1
         sta cvhdr
:nn      stz cvcut
         stz cvform
         ldx #0
:w       stz wkcw,x             ; no column widths yet
         inx
         inx
         cpx #256
         bcc :w
         jsr stinit
         bcs :bad
         lda cvfrom
         sec
         sbc #7
         asl
         tax
         jsr (tbread,x)
         lda cverr
         bne :bad
         jsr cvclose
         jsr cvmake
         bcs :bad2
         lda #'.'
         sta tbodec
         lda cvto
         cmp #9
         bne :d
         lda #$2C
         sta tbodec
:d       lda cvto
         sec
         sbc #6
         asl
         tax
         jsr (tbwrit,x)
         jsr cvflush
         jsr stdone
         lda cvto               ; only a spreadsheet can have formulas
         cmp #6
         beq :c
         stz cvform
:c       clc                    ; (cverr is looked at by cvrun)
         rts
:bad     jsr cvclose
:bad2    jsr stdone
         sec
         rts
tbread   dw csvrd,dbfrd,wkrd,adbrd,assrd
tbwrit   dw sswr,dbwr,csvwr,csvwr

* a byte over $80 of the source, as the IIgs has it (cvcs: 850, 437,
* Windows, the IIgs's)
tbchr    cmp #$80
         bcc :r
         ldx cvcs
         cpx #3
         beq :r
         pha
         txa
         xba
         lsr
         sta cvnb
         pla
         clc
         adc cvnb
         tax
         lda cvtin-$80,x
         and #$00FF
         bne :r
         inc cvloss
         lda #'?'
:r       rts
* a character into the cell; more than 250 are left out
tbput    ldx stlen
         cpx #250
         bcs :o
         sep #$20
         sta stdat,x
         rep #$20
         inx
         stx stlen
         rts
:o       lda #1
         sta stover
         rts
* the cell is complete: type A; the text ones without anything are none
tbcell   sta sttyp
         lda stover
         beq :1
         inc cvcut
         stz stover
:1       lda stlen
         beq :r
         jsr stadd
         stz stlen
:r       rts

* ---- CSV: cvsep between the fields, "..." with "" inside ----
csvrd    stz strow
         stz stcol
         stz stlen
         stz stover
         stz csvq
         stz csvw
         stz cvcr
:c       lda cverr
         bne :r
         lda strow
         cmp #STMAXR
         bcs :full
         lda cvback
         beq :g
         stz cvback
         lda cvbk
         bra :h
:g       jsr cvget
         bcc *+5
         jmp :end
:h       ldx csvq
         beq :out
         cmp #'"'               ; inside: "" is a quote, " the end
         bne :in
         jsr cvget
         bcc *+5
         jmp :end
         cmp #'"'
         beq :put
         sta cvbk
         inc cvback
         stz csvq
         bra :c
:in      cmp #10                ; a line end inside is a space
         bne :in1
         ldx stlen
         beq :c
         lda stdat-1,x
         and #$00FF
         cmp #' '
         beq :c
         lda #' '
         bra :put
:in1     cmp #13
         bne :put
         lda #' '
:put     jsr tbchr
         jsr tbput
         bra :c
:full    inc cvcut
:r       rts
:out     cmp #10
         bne :o1
         lda cvcr
         beq :row
         stz cvcr
         brl :c
:o1      stz cvcr
         cmp #13
         bne :o2
         inc cvcr
:row     jsr :fld
         stz stcol
         inc strow
         brl :c
:o2      cmp #$1A
         beq :end
         cmp cvsep
         bne :o3
         jsr :fld
         brl :c
:o3      cmp #'"'
         bne :o4
         ldx stlen
         bne :put
         inc csvq
         inc csvw
         brl :c
:o4      cmp #' '
         bcs :put
         cmp #9
         beq :put
         brl :c
:end     jmp :fld               ; a last line without its end
:fld     lda #5                 ; (a number may be in quotes: "1,234.5")
         jsr tbcell
         stz csvw
         stz csvq
         inc stcol
         rts

* ---- dBASE: the names of the fields in row 0, a record in each other ----
dbfrd    ldx #0                 ; the header's 32 bytes
:h       phx
         jsr cvget
         plx
         bcc *+5
         jmp :r0
         sep #$20
         sta dbh,x
         rep #$20
         inx
         cpx #32
         bcc :h
         lda dbh+29             ; the language driver, if it is there
         and #$00FF
         ldx #0
         cmp #2
         beq :cs
         inx
         cmp #1
         beq :cs
         inx
         cmp #3
         beq :cs
         cmp #$57
         beq :cs
         bra :nc
:cs      stx cvcs
:nc      stz dbn
         stz strow
         stz stover
         lda dbh+8              ; how long the header is
         sec
         sbc #32
         sta dbskip
:f       lda dbskip             ; the fields, 32 bytes each, up to $0D
         beq :fd
         dec dbskip
         jsr cvget
         bcs :r0
         cmp #13
         beq :fd
         sta dbh
         ldx #1
:f1      phx
         jsr cvget
         plx
         bcs :r0
         sep #$20
         sta dbh,x
         rep #$20
         dec dbskip
         inx
         cpx #32
         bcc :f1
         ldx dbn
         cpx #255
         bcs :f                 ; (dBASE has 255 at most)
         sep #$20
         lda dbh+11
         sta dbtyp,x
         lda dbh+16
         sta dblen,x
         rep #$20
         stx stcol
         stz stlen
         ldy #0                 ; its name
:n       lda dbh,y
         and #$00FF
         beq :nd
         phy
         jsr tbchr
         jsr tbput
         ply
         iny
         cpy #11
         bcc :n
:nd      lda #1
         jsr tbcell
         inc dbn
         lda cverr
         beq :f
:r0      rts
:fd      lda dbskip             ; to the first record
         beq :rec
         dec dbskip
         jsr cvget
         bcs :r0
         bra :fd
:rec     inc strow
:rec1    lda cverr
         bne :r0
         lda strow
         cmp #STMAXR
         bcc :r1
         inc cvcut
         rts
:r1      jsr cvget
         bcs :r0
         cmp #$1A
         beq :r0
         sta dbdel              ; * is a deleted record
         stz stcol
         stz dbhas
:fl      lda stcol
         cmp dbn
         bcc *+5
         jmp :rd
         tax
         lda dblen,x
         and #$00FF
         sta dbl
         lda dbtyp,x
         and #$00FF
         sta dbt
         stz stlen
:b       lda dbl
         beq :bd
         dec dbl
         jsr cvget
         bcs :r0
         ldx dbt
         cpx #'C'
         bne :b1
         jsr tbchr
:b1      cmp #0
         bne :b2
         lda #' '
:b2      ldx stlen              ; (the spaces after 250 are not a loss)
         cpx #250
         bcc :b3
         cmp #' '
         beq :b
:b3      jsr tbput
         bra :b
:bd      lda dbdel
         cmp #'*'
         beq :nf
         jsr :trim
         lda stlen
         beq :nf
         inc dbhas
         lda dbt
         ldx #1
         cmp #'C'
         beq :add
         cmp #'L'
         bne :t1
         lda stdat              ; ? : not known
         and #$00FF
         cmp #'?'
         beq :nf
         bra :add
:t1      ldx #5
         cmp #'N'
         beq :add
         cmp #'F'
         beq :add
         ldx #4
         cmp #'D'
         bne :memo
         lda stdat              ; (an empty one may be all zeros)
         cmp #$3030
         beq :nf
         lda stlen
         cmp #8
         beq :add
         ldx #1
         bra :add
:memo    inc cvcut              ; memos and binary fields are elsewhere
         bra :nf
:add     txa
         jsr tbcell
:nf      stz stover
         inc stcol
         brl :fl
:rd      lda dbhas              ; the next record: the next row, if this one
         beq *+5               ; had something
         jmp :rec
         brl :rec1
* no spaces at the end; for all but C none at the start
:trim    ldx stlen
         beq :tr
         lda stdat-1,x
         and #$00FF
         cmp #' '
         bne :t2
         dec stlen
         bra :trim
:t2      lda dbt
         cmp #'C'
         beq :tr
:t3      lda stdat
         and #$00FF
         cmp #' '
         bne :tr
         ldx #0
:t4      lda stdat+1,x
         sep #$20
         sta stdat,x
         rep #$20
         inx
         cpx stlen
         bcc :t4
         dec stlen
         bne :t3
:tr      rts

* ---- Lotus 1-2-3 ----
* Two passes: the first only looks at the labels, to tell Lotus's own
* characters (as Windows's over $C0) from the PC's
wkrd     stz cvsc
         stz cvsc+2
         lda #1
         sta wkpass
         jsr :all
         lda cverr
         bne :r
         ldx #2
         lda cvsc+2
         cmp cvsc
         bcs :cs
         ldx #0
:cs      stx cvcs
         jsr cvclose
         jsr cvopen
         bcs :r
         stz wkpass
         lda #$FFFF
         sta wklrow
:all     jsr :word              ; a record: its type, its length, its body
         bcs :r
         sta wkop
         jsr :word
         bcs :r
         sta wklen
         sta wkn
         lda wkop
         cmp #1                 ; the end
         beq :r
         ldx #0
:b       lda wkn
         beq :do
         dec wkn
         phx
         jsr cvget
         plx
         bcs :r
         cpx #8192
         bcs :b
         sep #$20
         sta cfout,x
         rep #$20
         inx
         bra :b
:do      lda #0                 ; (a label's end, if it has none)
         sta cfout,x
         jsr wkrec
         lda cverr
         beq :all
:r       rts
:word    jsr cvget
         bcs :r
         sta wkw
         jsr cvget
         bcs :r
         xba
         ora wkw
         clc
         rts

wkrec    lda wkpass
         beq :go
         lda wkop
         cmp #$000F
         bne :r
         ldx #6                 ; the first pass: the bytes over $80
:p       lda cfout,x
         and #$00FF
         beq :r
         cmp #$80
         bcc :p1
         tay
         lda cvwt-$80,y
         and #$0003
         clc
         adc cvsc
         sta cvsc
         lda cvwt-$80,y
         and #$000C
         lsr
         lsr
         clc
         adc cvsc+2
         sta cvsc+2
:p1      inx
         bra :p
:r       rts
:go      lda wkop
         cmp #8
         bne :1
         lda cfout              ; a column's width
         cmp #128
         bcs :r
         tax
         sep #$20
         lda cfout+2
         sta wkcw,x
         rep #$20
         rts
:1       cmp #$0D
         bcc :r
         cmp #$11
         bcc :cell
         cmp #$33
         bne :r
:cell    lda cfout+1
         sta stcol
         lda cfout+3
         sta strow
         stz stlen
         stz stover
         lda wkop
         cmp #$0F
         bne *+5
         jmp wklab
         cmp #$33
         bne *+5
         jmp wkstr
         jsr wkfmt              ; stdat: the format
         lda wkop
         cmp #$0D
         bne :2
         lda cfout+5
         jsr i2d
         bra wknum
:2       ldx #6
:3       lda cfout+5,x
         sta nbval,x
         dex
         dex
         bpl :3
         lda wkop
         cmp #$10
         bne wknum
         jmp wkfor
wknum    jsr wkdate             ; shown as a date?
         bcc wkdd
wkval    ldx #6
:v       lda nbval,x
         sta stdat+2,x
         dex
         dex
         bpl :v
         lda nbval+6            ; NA, ERR
         and #$7FF0
         cmp #$7FF0
         beq :err
         lda #10
         sta stlen
         lda #2
         jmp tbcell
:err     lda #$414E
         ldx nbval+6
         bmi :e1
         lda #$5245
:e1      sta stdat
         lda #'R'
         sta stdat+2
         ldx #2
         ldy nbval+6
         bmi :e2
         inx
:e2      stx stlen
         lda #1
         jmp tbcell
wkdd     lda #8
         sta stlen
         lda #4
         jmp tbcell
wkstr    lda strow              ; what a formula gives, when it is a text:
         cmp wklrow             ; in place of the formula
         bne :lx
         lda stcol
         cmp wklcol
         bne :lx
         lda STN                ; (the last cell added)
         sta STP
         lda STN+2
         sta STP+2
         ldy #6
         lda [STP],y
         and #$FF00
         sta [STP],y
:lx      ldy #1
         ldx #5
         bra wktxt
wklab    ldx #6                 ; the first character is the alignment
         ldy #1
         lda cfout+5
         and #$00FF
         cmp #$27
         beq wktxt
         ldy #$31
         cmp #'"'
         beq wktxt
         ldy #$41
         cmp #'^'
         beq wktxt
         ldy #7
         cmp #$5C
         beq wktxt
         ldy #1
         dex
wktxt    sty wkt
:t       lda cfout,x
         and #$00FF
         beq :te
         phx
         jsr tbchr
         jsr tbput
         plx
         inx
         bra :t
:te      lda wkt
         jmp tbcell

* the format byte -> AppleWorks's two flag bytes for a number, in stdat
wkfmt    lda cfout
         lsr
         lsr
         lsr
         lsr
         and #7
         tax
         lda wkfmts,x
         and #$00FF
         ora #$00A0
         sta stdat
         and #7
         cmp #2                 ; decimals: not for "standard" and
         bcc :r                 ; "appropriate"
         cmp #6
         bcs :r
         lda cfout
         and #$000F
         cmp #8
         bcc :1
         lda #7
:1       xba
         ora stdat
         sta stdat
:r       rts
wkfmts   dfb 2,6,3,5,4,1,1,1,0

* the format is a date, and nbval a day number: stdat = YYYYMMDD, C clear
wkdate   lda cfout
         and #$007F
         cmp #$72
         beq :y
         cmp #$73
         beq :y
         cmp #$74
         beq :y
         cmp #$79
         beq :y
         cmp #$7A
         beq :y
:no      sec
         rts
:y       lda nbval+6            ; 1 to 65535: the exponent 0 to 15
         bmi :no
         lsr
         lsr
         lsr
         lsr
         sec
         sbc #1023
         bcc :no
         cmp #16
         bcs :no
         sta cvnb               ; 1.xxx: 16 bits of it, shifted
         lda nbval+6
         and #$000F
         ora #$0010
         sta wkw
         lda nbval+4            ; wkw:A = 21 bits
         ldx #5
:s       lsr wkw                ; -> 16 bits, 15 after the point
         ror
         dex
         bne :s
         sta wkw
         lda #15
         sec
         sbc cvnb
         tax
         beq :n
:s2      lsr wkw
         dex
         bne :s2
:n       lda wkw                ; day 60 is 29 Feb 1900, which never was
         beq :no
         cmp #61
         bcc :n1
         dec
:n1      sta wkw                ; 1 = 1 Jan 1900
         lda #1900
         sta wky
:yr      jsr :days
         cmp wkw
         bcs :mo
         sta cvnb
         lda wkw
         sec
         sbc cvnb
         sta wkw
         inc wky
         bra :yr
:mo      ldx #0
:m       lda wkmon,x
         and #$00FF
         cpx #1
         bne :m1
         pha
         jsr :days
         cmp #366
         pla
         bcc :m1
         inc
:m1      cmp wkw
         bcs :md
         sta cvnb
         lda wkw
         sec
         sbc cvnb
         sta wkw
         inx
         bra :m
:md      inx
         phx
         lda wky                ; the year: two halves
         ldx #0
:c       cmp #100
         bcc :c1
         sbc #100
         inx
         bra :c
:c1      pha
         txa
         jsr two
         sta stdat
         pla
         jsr two
         sta stdat+2
         pla
         jsr two
         sta stdat+4
         lda wkw
         jsr two
         sta stdat+6
         clc
         rts
:days    lda wky
         cmp #1900
         beq :d5
         and #3
         bne :d5
         lda #366
         rts
:d5      lda #365
         rts
wkmon    dfb 31,28,31,30,31,30,31,31,30,31,30,31
* A (0-99) -> two digits, the first in the low byte
two      ldy #'0'
:l       cmp #10
         bcc :d
         sbc #10
         iny
         bra :l
:d       clc
         adc #'0'
         xba
         sty cvnb
         ora cvnb
         rts

* an integer (signed, in A) -> a double in nbval
i2d      stz nbval
         stz nbval+2
         stz nbval+4
         stz nbval+6
         cmp #0
         beq :r
         ldx #0
         cmp #$8000
         bcc :p
         ldx #$8000
         eor #$FFFF
         inc
:p       stx cvnb
         ldy #1023+15
:n       cmp #$8000             ; up to the first bit
         bcs :d
         asl
         dey
         bra :n
:d       asl                    ; (which is not written)
         sta wkw
         and #$0FFF             ; 4 bits in the top word, 12 in the next
         asl
         asl
         asl
         asl
         sta nbval+4
         lda wkw
         xba
         lsr
         lsr
         lsr
         lsr
         and #$000F
         sta nbval+6
         tya
         asl
         asl
         asl
         asl
         ora nbval+6
         ora cvnb
         sta nbval+6
:r       rts

* ---- a Lotus formula -> AppleWorks's ----
* Lotus keeps it in reverse Polish, AppleWorks as it is typed. fb holds the
* operands on the stack one after the other: fbs(i) where each starts, fbp(i)
* how strong its outer operator is (9: none). An operator goes between two
* of them; parentheses are added where the order would not be clear.
wkfor    lda strow
         sta wklrow
         lda stcol
         sta wklcol
         lda cvto               ; no formulas out of a spreadsheet
         cmp #6
         bne :val
         jsr rpn
         bcs :no
         jsr wkdate             ; a date: AppleWorks cannot show it as one
         bcc :dt
         lda stdat
         and #$FFDF             ; a formula
         ora #$8000
         sta stdat
         lda nbval+6
         and #$7FF0
         cmp #$7FF0
         bne :v
         lda stdat              ; NA or an error
         ldx nbval+6
         bpl :e
         ora #$4000
         bra :e1
:e       ora #$2000
:e1      sta stdat
         stz nbval
         stz nbval+2
         stz nbval+4
         stz nbval+6
:v       ldx #6
:v1      lda nbval,x
         sta stdat+2,x
         dex
         dex
         bpl :v1
         ldx #0
:t       cpx fbl
         bcs :td
         lda fb,x
         sta stdat+10,x
         inx
         inx
         bra :t
:td      lda fbl
         clc
         adc #10
         sta stlen
         lda #3
         jmp tbcell
:no      inc cvform
:val     jsr wkdate
         bcc :d1
         jmp wkval
:dt      inc cvform
:d1      lda #8
         sta stlen
         lda #4
         jmp tbcell

rpn      stz fbl
         stz fbn
         ldy #0                 ; Y in the code
:l       lda cfout+15,y
         and #$00FF
         iny
         sty wky
         cmp #$0062
         bcs :no
         tax
         lda rpnk,x
         and #$00FF
         beq :no
         asl
         tay
         lda rpnt,x
         and #$00FF
         sta fbt
         tyx
         jsr (rpnj,x)
         bcs :no
         lda fbl                ; no more than a cell can hold
         cmp #112
         bcs :no
         lda fbn
         cmp #20
         bcs :no
         ldy wky
         bra :l
:no      sec
         rts
rpnj     dw 0,rk_con,rk_int,rk_ref,rk_rng,rk_end,rk_par,rk_neg,rk_nop
         dw rk_bin,rk_and,rk_f1,rk_f2,rk_f3,rk_fn,rk_0,rk_num
* what each code is (rpnj), and its token
rpnk     dfb 1,3,4,5,6,2,0,0,7,9,9,9,9,9,9,9
         dfb 9,9,9,9,10,10,0,8,0,0,0,0,0,0,0,15
         dfb 15,11,11,11,0,0,16,0,0,0,0,0,0,0,0,0
         dfb 0,0,0,16,16,0,0,0,0,0,0,13,0,0,12,0
         dfb 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
         dfb 14,14,14,14,14,0,0,0,0,0,0,0,0,0,0,0
         dfb 0,0
rpnt     dfb 0,0,0,0,0,0,0,0,$FA,$F6,$F5,$F8,$F7,$F3,$EF,$EC
         dfb $EE,$ED,$F1,$F0,$DB,$DA,0,0,0,0,0,0,0,0,0,$E7
         dfb $E0,$EA,$E3,$E9,0,0,2,0,0,0,0,0,0,0,0,0
         dfb 0,0,0,0,1,0,0,0,0,0,0,$E2,0,0,$D9,0
         dfb 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
         dfb $DC,$DD,$DF,$E6,$E5,0,0,0,0,0,0,0,0,0,0,0
         dfb 0,0

rk_nop   clc
         rts
rk_end   lda fbn                ; the end: one operand must be left
         cmp #1
         bne :no
         pla                    ; (out of rpn's loop)
         clc
         rts
:no      sec
         rts
rk_con   ldy wky                ; 8 bytes
         ldx #0
:c       lda cfout+15,y
         sta nbtmp,x
         iny
         iny
         inx
         inx
         cpx #8
         bcc :c
         sty wky
fbdbl    jsr fbopen             ; $FD and the double in nbtmp
         lda #$FD
         jsr fbadd
         ldx #0
:a       lda nbtmp,x
         phx
         jsr fbadd
         plx
         inx
         cpx #8
         bcc :a
         clc
         rts
rk_int   ldy wky
         lda cfout+15,y
         iny
         iny
         sty wky
rk_i1    pha                    ; (nbval is the formula's value)
         ldx #6
:s       lda nbval,x
         sta nbsav,x
         dex
         dex
         bpl :s
         pla
         jsr i2d
         ldx #6
:t       lda nbval,x
         sta nbtmp,x
         lda nbsav,x
         sta nbval,x
         dex
         dex
         bpl :t
         bra fbdbl
rk_num   lda fbt                ; TRUE, FALSE, PI
         cmp #2
         bcc rk_i1
         ldx #6
:p       lda pi,x
         sta nbtmp,x
         dex
         dex
         bpl :p
         bra fbdbl
pi       hex 182D4454FB210940
rk_ref   jsr fbopen
         jmp fbref
rk_rng   jsr fbopen
         jsr fbref
         bcs :r
         lda #$FC
         jsr fbadd
         jmp fbref
:r       rts
* a cell: from here in AppleWorks; Lotus has the distance (bit 15, 14 bits
* signed) or the place
fbref    ldy wky
         lda cfout+15,y
         ldx stcol
         jsr :rel
         cmp #127
         bcs :no
         lda cfout+15,y         ; (once more: the distance)
         ldx stcol
         jsr :rel
         sec
         sbc stcol
         sta fbc
         iny
         iny
         lda cfout+15,y
         ldx strow
         jsr :rel
         cmp #999
         bcs :no
         sec
         sbc strow
         sta fbr
         iny
         iny
         sty wky
         lda #$FE
         jsr fbadd
         lda fbc
         jsr fbadd
         lda fbr
         jsr fbadd
         lda fbr
         xba
         jsr fbadd
         clc
         rts
:no      sec
         rts
:rel     cmp #$8000
         bcc :abs
         and #$3FFF
         cmp #$2000
         bcc :p
         ora #$C000
:p       stx cvnb
         clc
         adc cvnb
         rts
:abs     and #$3FFF
         rts
rk_par   ldx fbn                ; parentheses that were typed
         beq rk_no
         dex
         jsr fbwrap
         clc
         rts
rk_no    sec
         rts
rk_neg   ldx fbn
         beq rk_no
         dex
         stx fbe
         jsr fbneed
         ldx fbe
         lda fbt
         jsr fbins
         ldx fbe                ; as an operand it always gets parentheses
         sep #$20
         lda #1
         sta fbp,x
         rep #$20
         clc
         rts
* a op b
rk_bin   lda fbn
         cmp #2
         bcc rk_no
         dec
         sta fbe
         tax                    ; b: in parentheses unless it is simple
         jsr fbneed
         lda fbt                ; how strong the operator is
         ldy #3
         cmp #$F3
         beq :pw
         cmp #$F5
         bcc :g
         ldy #4
         cmp #$F7
         bcc :g
         ldy #5
         bra :g
:pw      ldy #7
:g       sty fbq
         ldx fbe                ; a: when it is weaker (or a power)
         dex
         lda fbp,x
         and #$00FF
         cmp #9
         beq :ok
         cpy #7
         beq :wr
         cmp fbq
         bcs :ok
:wr      jsr fbwrap
:ok      ldx fbe                ; the operator before b
         lda fbt
         jsr fbins
         dec fbn
         ldx fbn
         dex
         sep #$20
         lda fbq
         sta fbp,x
         rep #$20
         clc
         rts
rk_and   lda #2                 ; a #AND# b: @And(a,b)
         bra fbfun
rk_f1    lda #1
         bra fbfun
rk_f2    lda #2
         bra fbfun
rk_f3    lda #3
         bra fbfun
rk_fn    ldy wky                ; as many as the next byte says
         lda cfout+15,y
         and #$00FF
         iny
         sty wky
fbfun    sta fba                ; @F(a,b...)
         beq :no
         lda fbn
         sec
         sbc fba
         bcc :no
         sta fbe                ; the first one
         lda fbn                ; commas, from the last
         dec
         sta fbq
:c       lda fbq
         cmp fbe
         beq :f
         tax
         lda #$F2
         jsr fbins
         dec fbq
         bra :c
:f       ldx fbe
         inx
         stx fbn
         ldx fbe
         jsr fbwrap
         ldx fbe
         lda fbt
         jsr fbins
         clc
         rts
:no      sec
         rts
rk_0     jsr fbopen             ; @NA, @Error: three zeros after
         lda fbt
         jsr fbadd
         lda #0
         jsr fbadd
         lda #0
         jsr fbadd
         lda #0
         jsr fbadd
         clc
         rts
* a new operand
fbopen   ldx fbn
         sep #$20
         lda fbl
         sta fbs,x
         lda #9
         sta fbp,x
         rep #$20
         inc fbn
         rts
fbadd    ldx fbl
         sep #$20
         sta fb,x
         rep #$20
         inc fbl
         rts
* the byte A before operand X; the ones after it move
fbins    sta fbz
         stx fbi
         lda fbs,x
         and #$00FF
         sta fbx
         ldx fbl
:m       cpx fbx
         beq :p
         lda fb-1,x
         sep #$20
         sta fb,x
         rep #$20
         dex
         bra :m
:p       sep #$20
         lda fbz
         sta fb,x
         rep #$20
         inc fbl
         ldx fbi
:s       inx
         cpx fbn
         bcs :r
         sep #$20
         inc fbs,x
         rep #$20
         bra :s
:r       rts
* operand X in parentheses, if it is not simple / always
fbneed   lda fbp,x
         and #$00FF
         cmp #9
         bne fbwrap
         rts
fbwrap   stx fbj
         inx                    ; ")": before the next one, or at the end
         cpx fbn
         bcs :end
         dex
         stx fbj
         inx
         lda #$F4
         jsr fbins
         ldx fbj                ; (it belongs to X: the next begins after it)
         inx
         sep #$20
         inc fbs,x
         rep #$20
         bra :o
:end     lda #$F4
         jsr fbadd
:o       ldx fbj
         lda #$F9
         jsr fbins
         ldx fbj
         sep #$20
         lda #9
         sta fbp,x
         rep #$20
         rts

* ---- AppleWorks data base ----
adbrd    jsr :word              ; the header
         bcs :r
         clc
         adc #2
         sta wklen
         ldx #2
:h       phx
         jsr cvget
         plx
         bcs :r
         cpx #1024
         bcs :h1
         sep #$20
         sta cfout,x
         rep #$20
:h1      inx
         cpx wklen
         bcc :h
         lda #3
         sta cvcs
         stz strow
         stz stcol
         stz stover
         ldy #357               ; the names, 22 bytes each
:n       stz stlen
         lda cfout+35
         and #$00FF
         cmp stcol
         beq :nd
         bcc :nd
         lda cfout,y
         and #$00FF
         sta wkn
         phy
:n1      lda wkn
         beq :n2
         dec wkn
         iny
         lda cfout,y
         and #$007F
         phy
         jsr tbput
         ply
         bra :n1
:n2      lda #1
         jsr tbcell
         pla
         clc
         adc #22
         tay
         inc stcol
         bra :n
:r       rts
:nd      lda cfout+38           ; the reports, 600 bytes each
         and #$00FF
         sta wky
:rp      lda wky
         beq :std
         dec wky
         lda #600
         sta wkn
:rp1     jsr cvget
         bcs :r
         dec wkn
         bne :rp1
         bra :rp
:std     lda #$FFFF             ; the first record: the standard values
         sta strow
:rec     lda cverr
         bne :r
         jsr :word
         bcs :r
         cmp #$FFFF
         beq :r
         inc strow
         stz stcol
:f       jsr cvget              ; a count, columns to skip, or the end
         bcs :r
         cmp #$FF
         beq :rec
         cmp #$80
         bcc :e
         sbc #$80
         clc
         adc stcol
         sta stcol
         bra :f
:e       sta wkn
         stz stlen
:e1      jsr cvget
         bcs :r
         jsr tbput
         dec wkn
         bne :e1
         lda strow
         beq :nx
         jsr :entry
:nx      inc stcol
         bra :f
:word    jsr cvget
         bcs :r
         sta wkw
         jsr cvget
         bcs :r2
         xba
         ora wkw
         clc
:r2      rts
* a date ($C0, year, a letter for the month, day), a time, or text
:entry   lda stdat
         and #$00FF
         cmp #$C0
         beq :dt
         cmp #$D4
         beq :tm
         ldx #0
:a       lda stdat,x
         and #$007F
         sep #$20
         sta stdat,x
         rep #$20
         inx
         cpx stlen
         bcc :a
         lda #5
         jmp tbcell
:dt      lda stdat+3            ; the month
         and #$00FF
         sec
         sbc #'A'-1
         jsr two
         sta wkw
         lda stdat+4            ; the day
         sta stdat+6
         lda stdat+1            ; the year: 40-99 are 19xx
         sta stdat+2
         ldx #$3931
         and #$00FF
         cmp #'4'
         bcs :y
         ldx #$3032
:y       stx stdat
         lda wkw
         sta stdat+4
         lda #8
         sta stlen
         ldx #7                 ; (a day or a year left out: 0)
:z       lda stdat,x
         and #$00FF
         cmp #' '
         bne :z1
         sep #$20
         lda #'0'
         sta stdat,x
         rep #$20
:z1      dex
         bpl :z
         lda #4
         jmp tbcell
:tm      lda stdat+2            ; the minutes
         sta stdat+3
         lda stdat+1
         and #$00FF
         sec
         sbc #'A'
         jsr two
         sta stdat
         sep #$20
         lda #':'
         sta stdat+2
         rep #$20
         lda #5
         sta stlen
         lda #1
         jmp tbcell

* ---- AppleWorks spreadsheet: values, not the formulas ----
assrd    ldx #0
:h       phx
         jsr cvget
         plx
         bcs :r
         cpx #242
         bne :h1
         sta awv3
:h1      inx
         cpx #300
         bcc :h
         lda awv3
         and #$00FF
         beq :go
         jsr cvget
         jsr cvget
:go      lda #3
         sta cvcs
         stz stover
:row     lda cverr
         bne :r
         jsr :word
         bcs :r
         cmp #$FFFF
         beq :r
         jsr :word
         bcs :r
         dec
         sta strow
         stz stcol
:c       jsr cvget
         bcs :r
         cmp #$FF
         beq :row
         cmp #$80
         bcc :e
         sbc #$80
         clc
         adc stcol
         sta stcol
         bra :c
:r       rts
:e       sta wkn
         sta wklen
         ldx #0
:e1      phx
         jsr cvget
         plx
         bcs :r
         sep #$20
         sta cfout,x
         rep #$20
         inx
         dec wkn
         bne :e1
         stz stlen
         jsr :cell
         inc stcol
         bra :c
:word    jsr cvget
         bcs :r
         sta wkw
         jsr cvget
         bcs :r
         xba
         ora wkw
         clc
         rts
:cell    lda cfout
         bit #$0080
         bne :num
         bit #$0020
         bne :rep
         ldx #1                 ; a label
:l       cpx wklen
         bcs :le
         lda cfout,x
         and #$007F
         phx
         jsr tbput
         plx
         inx
         bra :l
:le      lda #1
         jmp tbcell
:rep     lda cfout+1
         and #$007F
         jsr tbput
         lda #7
         jmp tbcell
:num     bit #$0020             ; a number
         bne :v
         lda cfout+1            ; a formula: of a label? (3.0)
         and #$0088
         cmp #$0088
         bne :v
         lda cfout+2
         and #$00FF
         clc
         adc #3
         sta wklen
         ldx #3
         bra :l
:v       lda cfout+1            ; NA, an error
         and #$00E0
         cmp #$00C0
         beq :na
         cmp #$00A0
         beq :er
         ldx #8
:v1      lda cfout,x
         sta stdat,x
         dex
         dex
         bpl :v1
         lda #10
         sta stlen
         lda #2
         jmp tbcell
:na      lda #$414E
         sta stdat
         lda #2
         bra :ne
:er      lda #$5245
         sta stdat
         lda #'R'
         sta stdat+2
         lda #3
:ne      sta stlen
         lda #1
         jmp tbcell

* ---------------- numbers (SANE) ----------------
* the text of the current cell -> nbval; C set: it is not a number. tbdec is
* the decimal sign; the other one of . and , may part the thousands. A 0 in
* front (a code, a telephone) and more than 15 digits are text.
numtx    ldx #0
         ldy #8
:g       cpx stlen              ; to nbt, a C string
         bcs :gd
         cpx #31
         bcs :no
         lda [STP],y
         sep #$20
         sta nbt,x
         rep #$20
         inx
         iny
         bra :g
:no      sec
         rts
:gd      stz nbt,x
         stz dcsgn
         stz dcexp
         stz dcn
         stz nbdig
         stz nbpt
         stz nbgr
         stz nbgn
         ldx #0
:sp      jsr :ch
         cmp #' '
         bne :sg
         inx
         bra :sp
:sg      cmp #'-'
         bne :s1
         inc dcsgn
         inx
         bra :z0
:s1      cmp #'+'
         bne :z0
         inx
:z0      jsr :ch                ; 0 and another digit
         cmp #'0'
         bne :l
         lda nbt+1,x
         and #$00FF
         jsr :isd
         bcs :no
:l       jsr :ch
         jsr :isd
         bcc :nd
         inc nbdig
         inc nbgn
         ldy dcn                ; (no zeros in front)
         bne :st
         cmp #'0'
         beq :zf
:st      cpy #15
         bcs :no
         sep #$20
         sta dcsig,y
         rep #$20
         inc dcn
:zf      lda nbpt
         beq :nx
         dec dcexp
:nx      inx
         bra :l
:nd      cmp tbdec
         bne :th
         lda nbpt
         beq *+5
         jmp :no
         jsr :grp
         bcc *+5
         jmp :no
         inc nbpt
         stz nbgr               ; (what follows are no thousands)
         bra :nx
:th      ldy nbpt
         bne :ex
         cmp tbth
         bne :ex
         lda nbgn               ; thousands: 1 to 3 digits, then 3 each time
         bne *+5
         jmp :no
         ldy nbgr
         bne :t1
         cmp #4
         bcc *+5
         jmp :no
         bra :t2
:t1      cmp #3
         beq *+5
         jmp :no
:t2      inc nbgr
         stz nbgn
         bra :nx
:ex      ldy nbdig
         bne *+5
         jmp :no
         pha
         jsr :grp
         pla
         bcc *+5
         jmp :no
         cmp #'E'
         beq :e
         cmp #'e'
         bne :end
:e       stz nbe
         stz nbes
         inx
         jsr :ch
         cmp #'+'
         beq :e1
         cmp #'-'
         bne :e2
         inc nbes
:e1      inx
:e2      jsr :ch
         jsr :isd
         bcs *+5
         jmp :no
:e3      sec
         sbc #'0'
         pha
         lda nbe
         cmp #100
         bcs :big
         asl
         asl
         adc nbe
         asl
         sta nbe
         pla
         clc
         adc nbe
         sta nbe
         inx
         jsr :ch
         jsr :isd
         bcs :e3
         ldy nbes
         beq :e4
         lda #0
         sec
         sbc nbe
         sta nbe
:e4      lda nbe
         clc
         adc dcexp
         sta dcexp
         jsr :ch
:end     cmp #0                 ; nothing may follow but spaces
         beq :cv
         cmp #' '
         bne :no2
         inx
         jsr :ch
         bra :end
:big     pla
:no2     sec
         rts
:cv      lda dcn
         bne :c1
         lda #'0'               ; all zeros
         sta dcsig
         inc dcn
         stz dcexp
:c1      sep #$20
         lda dcn
         sta dclen
         rep #$20
         lda pbank              ; the decimal record -> a double
         pha
         pea dcrec
         lda pbank
         pha
         pea nbval
         pea $0109              ; FDEC2D
         TOOL $090A
         clc
         rts
:grp     lda nbgr               ; the last group of thousands has 3 digits
         beq :gok
         lda nbgn
         cmp #3
         beq :gok
         sec
         rts
:gok     clc
         rts
:ch      lda nbt,x
         and #$00FF
         rts
:isd     cmp #'0'               ; C set: a digit
         bcc :i
         cmp #'9'+1
         bcs :in
         sec
         rts
:in      clc
:i       rts

* nbval -> text in txt, txn long; the decimal sign is tbodec
numout   stz txn
         lda pbank
         pha
         pea dcform
         lda pbank
         pha
         pea nbval
         lda pbank
         pha
         pea dcrec
         pea $010B              ; FD2DEC: 15 digits
         TOOL $090A
         lda dclen
         and #$00FF
         sta dcn
         lda dcsig              ; not a number, infinity
         and #$00FF
         jsr :dig
         bcs :ok
         lda #'E'
         jsr txadd
         lda #'R'
         jsr txadd
         lda #'R'
         jmp txadd
:ok      ldx dcn                ; no zeros at the end
         cpx #2
         bcc :z
         lda dcsig-1,x
         and #$00FF
         cmp #'0'
         bne :z
         dec dcn
         inc dcexp
         bra :ok
:z       lda dcsig
         and #$00FF
         cmp #'0'
         bne :sg
         jmp txadd              ; 0
:sg      lda dcsgn
         and #$00FF
         beq :p
         lda #'-'
         jsr txadd
:p       lda dcn                ; where the point goes: after nbpt digits
         clc
         adc dcexp
         sta nbpt
         bmi :small
         beq :small
         cmp #17
         bcs :sci
         ldx #0
:i       phx
         cpx dcn
         bcc :i1
         cpx nbpt               ; past the digits: zeros up to the point
         bcs :id
         lda #'0'
         bra :i2
:i1      cpx nbpt
         bne :i3
         lda tbodec
         jsr txadd
         plx
         phx
:i3      lda dcsig,x
         and #$00FF
:i2      jsr txadd
         plx
         inx
         bra :i
:id      plx
         rts
:small   lda nbpt               ; -6: 0.0000001
         beq :sm
         cmp #$FFFA
         bcc :sci
:sm         lda #'0'
         jsr txadd
         lda tbodec
         jsr txadd
:s0      lda nbpt
         beq :s1
         lda #'0'
         jsr txadd
         inc nbpt
         bra :s0
:s1      ldx #0
         bra :all
:sci     lda dcsig              ; 1.234E+20
         and #$00FF
         jsr txadd
         ldx #1
         cpx dcn
         bcs :se
         lda tbodec
         jsr txadd
         ldx #1
         jsr :all
:se      lda #'E'
         jsr txadd
         lda nbpt
         dec
         sta nbe
         bpl :s2
         lda #'-'
         jsr txadd
         lda #0
         sec
         sbc nbe
         sta nbe
         bra :s3
:s2      lda #'+'
         jsr txadd
:s3      lda nbe
         ldx #0
:h       cmp #100
         bcc :h1
         sbc #100
         inx
         bra :h
:h1      pha
         txa
         beq :h2
         clc
         adc #'0'
         jsr txadd
:h2      pla
         jsr two
         pha
         and #$00FF
         jsr txadd
         pla
         xba
         and #$00FF
         jmp txadd
:all     phx                    ; the digits from X on
         lda dcsig,x
         and #$00FF
         jsr txadd
         plx
         inx
         cpx dcn
         bcc :all
         rts
:dig     cmp #'0'
         bcc :d1
         cmp #'9'+1
         bcs :d0
         sec
         rts
:d0      clc
:d1      rts
txadd    ldx txn
         cpx #255
         bcs :r
         sep #$20
         sta txt,x
         rep #$20
         inx
         stx txn
:r       rts

* the current cell as text -> txt, txn (the IIgs's characters)
celltx   stz txn
         lda sttyp
         and #$000F
         cmp #2
         beq :num
         cmp #3
         beq :num
         cmp #4
         beq :date
         ldx #0
         ldy #8
:c       cpx stlen
         bcs :cd
         lda [STP],y
         sta txt,x
         inx
         inx
         iny
         iny
         bra :c
:cd      lda stlen
         sta txn
         rts
:num     jsr cellnb
         jmp numout
:date    ldy #8                 ; YYYY-MM-DD
:d       lda [STP],y
         and #$00FF
         phy
         jsr txadd
         ply
         cpy #11
         beq :h
         cpy #13
         bne :d1
:h       phy
         lda #'-'
         jsr txadd
         ply
:d1      iny
         cpy #16
         bcc :d
         rts
cellnb   ldy #10                ; the double of the current cell
         ldx #0
:l       lda [STP],y
         sta nbval,x
         iny
         iny
         inx
         inx
         cpx #8
         bcc :l
         rts

* txt -> ASCII for AppleWorks: as awput does, an apostrophe for an accent at
* the end of a word; at most A characters, C set: cut
txasc    sta tax
         ldx #0                 ; a copy
:c       lda txt,x
         sta txc,x
         inx
         inx
         cpx txn
         bcc :c
         lda txn
         sta txm
         stz txn
         stz txi
:l       ldx txi
         cpx txm
         bcs :end
         lda txc,x
         and #$00FF
         cmp #$80
         bcc :p
         tax
         lda cvasc-$80,x
         and #$00FF
         bne :a
         inc cvloss
         lda #'?'
:a       cmp #$80
         bcc :p
         and #$007F
         jsr txadd
         ldx txi                ; is the next one a letter?
         inx
         cpx txm
         bcs :ap
         lda txc,x
         and #$00FF
         cmp #$80
         bcs :n
         cmp #$27
         beq :n
         jsr upc
         cmp #'A'
         bcc :ap
         cmp #'Z'+1
         bcc :n
:ap      lda #$27
:p       cmp #' '
         bcs :p1
         lda #' '
:p1      jsr txadd
:n       inc txi
         bra :l
:end     lda txn
         cmp tax
         beq :ok
         bcc :ok
         lda tax
         sta txn
         inc cvcut
:ok      rts
* txt to the file, its length first
txlput   lda txn
         jsr cvput
txput    ldx #0
:l       cpx txn
         bcs :r
         lda txt,x
         phx
         jsr cvput
         plx
         inx
         bra :l
:r       rts

* which signs the source uses in its numbers
tbsigns  lda #'.'
         ldx #$2C
         ldy cvfrom
         cpy #7
         bne :1
         ldy cvcom              ; a CSV with decimal commas
         beq :1
         lda #$2C
         ldx #'.'
:1       sta tbdec
         stx tbth
         rts

* ---------------- an AppleWorks spreadsheet ----------------
SSROWS   = 999
SSCOLS   = 127
sswr     jsr tbsigns
         lda strows
         cmp #SSROWS+1
         bcc :r1
         lda #SSROWS            ; the cells of the rows after the last
:r2      sta ssrow
         jsr stfirst
         bcs :r4
:r3      inc cvcut
         jsr stnext
         bcc :r3
:r4      lda ssrow
         inc
         cmp strows
         bcc :r2
         lda #SSROWS
         sta strows
:r1      lda stcols
         cmp #SSCOLS+1
         bcc :c1
         lda #SSCOLS
         sta stcols
:c1      stz ssrow              ; the widths: what the texts need, 9 to 30,
:w       lda ssrow              ; if the file did not say
         cmp strows
         bcs :wd
         jsr stfirst
         bcs :wn
:wc      lda stcol
         cmp #SSCOLS
         bcs :wn
         lda sttyp
         and #$000F
         ldx #11
         cmp #4
         beq :w1
         ldx stlen
         inx
         cmp #1
         beq :w1
         cmp #5
         bne :wx
:w1      cpx #30
         bcc :w2
         ldx #30
:w2      stx cvnb
         ldx stcol
         lda wkcw,x
         and #$00FF
         cmp cvnb
         bcs :wx
         lda cvfrom             ; (Lotus's own widths stay, but for dates)
         cmp #9
         bne :w3
         lda sttyp
         cmp #4
         bne :wx
:w3      sep #$20
         lda cvnb
         sta wkcw,x
         rep #$20
:wx      jsr stnext
         bcc :wc
:wn      inc ssrow
         bra :w
:wd      ldx #0                 ; the header
         txa
:z       sta cfbuf,x
         inx
         inx
         cpx #300
         bcc :z
         ldx #0
         sep #$20
:cw      lda wkcw,x
         bne :cw1
         lda #9
         bra :cw3
:cw1     cmp #75
         bcc :cw2
         lda #75
:cw2     cmp #9                 ; (narrow only if Lotus had it so)
         bcs :cw3
         ldy cvfrom
         cpy #9
         beq :cw3
         lda #9
:cw3     sta cfbuf+4,x
         inx
         cpx #127
         bcc :cw
         rep #$20
         ldx #0
:h2      lda sshd,x             ; offset, value
         beq :h3
         tay
         sep #$20
         lda sshd+2,x
         sta cfbuf,y
         rep #$20
         inx
         inx
         inx
         bra :h2
:h3      lda strows
         sta cfbuf+133
         sep #$20
         lda stcols
         sta cfbuf+135
         rep #$20
         stz cvnb               ; the columns that fit on the screen: 72
         ldx #0                 ; characters
:fit     lda cfbuf+4,x
         and #$00FF
         clc
         adc cvnb
         cmp #73
         bcs :fitd
         sta cvnb
         inx
         bra :fit
:fitd    sep #$20
         txa
         sta cfbuf+156
         rep #$20
         ldx #0
:ho      lda cfbuf,x
         phx
         jsr cvput
         plx
         inx
         cpx #300
         bcc :ho
         stz ssrow
:row     lda ssrow
         cmp strows
         bcs :end
         jsr stfirst
         bcs :rn
         lda ssrow
         inc
         sta cfbuf
         lda #2                 ; the row in cfbuf: number, cells
         sta ssp
         stz sscol
:cl      lda stcol
         cmp #SSCOLS
         bcs :over
         lda ssp
         cmp #8000
         bcs :over
         jsr :cell
         jsr stnext
         bcc :cl
         bra :re
:over    inc cvcut
:re      lda #$FF
         jsr :put
         lda ssp
         jsr cvput
         lda ssp
         xba
         jsr cvput
         ldx #0
:ro      lda cfbuf,x
         phx
         jsr cvput
         plx
         inx
         cpx ssp
         bcc :ro
:rn      lda cverr
         bne :r
         inc ssrow
         bra :row
:end     lda #$FF
         jsr cvput
         lda #$FF
         jmp cvput
:r       rts
:put     ldx ssp
         sep #$20
         sta cfbuf,x
         rep #$20
         inc ssp
         rts
:cell    lda stcol              ; columns to skip
         sec
         sbc sscol
         beq :c0
         bcs *+5                ; (a cell twice: the first one stays)
         jmp :cr
         clc
         adc #$80
         jsr :put
:c0      lda stcol
         inc
         sta sscol
         lda sttyp
         and #$000F
         cmp #7
         beq :rep
         cmp #5
         beq :num
         cmp #3
         beq :raw
         cmp #2
         beq :raw
         jsr celltx             ; a label
         lda #70
         jsr txasc
         lda txn
         inc
         jsr :put
         lda sttyp              ; its alignment
         lsr
         lsr
         lsr
         lsr
         bne :al
         inc
:al      jsr :put
         ldx #0
:t       cpx txn
         bcs :cr
         lda txt,x
         phx
         jsr :put
         plx
         inx
         bra :t
:rep     lda #2
         jsr :put
         lda #$21
         jsr :put
         ldy #8
         lda [STP],y
         and #$007F
         jmp :put
:raw     lda stlen              ; as it is in the store
         jsr :put
         ldy #8
         ldx stlen
:rw      phx
         phy
         lda [STP],y
         jsr :put
         ply
         plx
         iny
         dex
         bne :rw
:cr      rts
:num     jsr numtx
         bcs :lab
         lda #10
         jsr :put
         lda #$A1
         jsr :put
         lda #0
         jsr :put
         ldx #0
:n1      lda nbval,x
         phx
         jsr :put
         plx
         inx
         cpx #8
         bcc :n1
         rts
:lab     lda #1
         sta sttyp
         lda sscol              ; (the skip is done)
         dec
         sta sscol
         jmp :c0
* the header's settings: offset (word), value
* (as AppleWorks 3.0 writes them: columns count from 1)
sshd     dw 131
         dfb 'C'
         dw 132
         dfb 'A'
         dw 136
         dfb '1'
         dw 138
         dfb 2
         dw 139
         dfb 6
         dw 141
         dfb 1
         dw 149
         dfb 1
         dw 151
         dfb 1
         dw 152
         dfb 2
         dw 153
         dfb 4
         dw 154
         dfb 18
         dw 156
         dfb 8
         dw 157
         dfb 19
         dw 158
         dfb 78
         dw 159
         dfb 72
         dw 177
         dfb 255
         dw 186
         dfb 2
         dw 187
         dfb 6
         dw 189
         dfb 1
         dw 197
         dfb 1
         dw 199
         dfb 1
         dw 200
         dfb 2
         dw 201
         dfb 5
         dw 202
         dfb 18
         dw 204
         dfb 8
         dw 205
         dfb 19
         dw 206
         dfb 78
         dw 207
         dfb 72
         dw 210
         dfb 1
         dw 211
         dfb 1
         dw 213
         dfb 1
         dw 215
         dfb 80
         dw 218
         dfb 10
         dw 219
         dfb 110
         dw 222
         dfb 6
         dw 223
         dfb 'S'
         dw 239
         dfb 1
         dw 241
         dfb 1
         dw 0

* ---------------- an AppleWorks data base ----------------
DBCAT    = 30
dbwr     jsr tbsigns
         lda stcols
         cmp #DBCAT+1
         bcc :c
         sbc #DBCAT             ; more fields than it can have
         clc
         adc cvcut
         sta cvcut
         lda #DBCAT
         sta stcols
:c       lda stcols
         bne :c1
         inc stcols
:c1      stz ssrow              ; how many records: rows with something
         lda cvhdr
         beq :k0
         inc ssrow
:k0      stz dbrec
         lda ssrow
         sta dbtop
:k       lda ssrow
         cmp strows
         bcs :kd
         jsr stfirst
         bcs :kn
         inc dbrec
:kn      inc ssrow
         bra :k
:kd      ldx #0                 ; the header: 357 bytes, 22 for each name
         txa
:z       sta cfbuf,x
         inx
         inx
         cpx #1024
         bcc :z
         lda stcols
         asl
         sta cvnb
         asl
         clc
         adc cvnb               ; * 6
         sta cvnb
         lda stcols
         asl
         asl
         asl
         asl
         clc
         adc cvnb               ; + * 16
         clc
         adc #355
         sta cfbuf
         sep #$20
         lda #1
         sta cfbuf+30
         lda #'D'
         sta cfbuf+31
         lda #'/'
         sta cfbuf+34
         lda stcols
         sta cfbuf+35
         sta cfbuf+222
         rep #$20
         lda dbrec
         sta cfbuf+36
         ldx #0
:p       sep #$20
         lda #15
         sta cfbuf+42,x         ; widths
         txa
         inc
         sta cfbuf+78,x         ; order
         sta cfbuf+186,x
         lda #1                 ; the form: two columns of 15
         sta cfbuf+114,x
         txa
         cpx #15
         bcc :p1
         lda #40
         sta cfbuf+114,x
         txa
         sbc #15
:p1      clc
         adc #5
         sta cfbuf+150,x
         rep #$20
         inx
         cpx stcols
         bcc :p
         lda #$100D             ; the names: "Field 01"..., then row 0's
         ldx #sub0
         ldy #18
         jsr getstr
         sta cnt
         ldx #0
         ldy #357
:n       phx
         phy
         ldx #0
         sep #$20
:nc      cpx cnt
         bcs :nd
         lda sub0,x
         sta cfbuf+1,y
         inx
         iny
         bra :nc
:nd      rep #$20
         lda 3,s                ; the column
         inc
         phy
         jsr two
         ply
         sta cfbuf+1,y
         ply
         lda cnt
         inc
         inc
         sep #$20
         sta cfbuf,y
         rep #$20
         tya
         clc
         adc #22
         tay
         plx
         inx
         cpx stcols
         bcc :n
         lda cvhdr
         beq :hw
         lda #0
         jsr stfirst
         bcs :hw
:m       lda stcol
         cmp #DBCAT
         bcs :hw
         jsr celltx
         lda #20
         jsr txasc
         lda stcol
         asl
         sta cvnb
         asl
         clc
         adc cvnb
         sta cvnb
         lda stcol
         asl
         asl
         asl
         asl
         clc
         adc cvnb
         clc
         adc #357
         tay
         lda txn
         sep #$20
         sta cfbuf,y
         rep #$20
         ldx #0
:m1      cpx txn
         bcs :m2
         lda txt,x
         iny
         sep #$20
         sta cfbuf,y
         rep #$20
         inx
         bra :m1
:m2      jsr stnext
         bcc :m
:hw      lda cfbuf
         clc
         adc #2
         sta ssp
         ldx #0
:ho      lda cfbuf,x
         phx
         jsr cvput
         plx
         inx
         cpx ssp
         bcc :ho
         lda #2                 ; the standard values: none
         jsr cvput
         lda #0
         jsr cvput
         lda stcols
         clc
         adc #$80
         jsr cvput
         lda #$FF
         jsr cvput
         lda dbtop
         sta ssrow
:row     lda cverr
         bne :r
         lda ssrow
         cmp strows
         bcs :end
         jsr stfirst
         bcs :rn
         stz ssp                ; the record in cfbuf
         stz sscol
:cl      lda stcol
         cmp stcols
         bcs :re                ; (counted before)
         lda ssp
         cmp #940               ; a record is 1 KB at most
         bcs :over
         jsr :cell
         jsr stnext
         bcc :cl
         bra :re
:over    inc cvcut
:re      lda #$FF
         jsr :put
         lda ssp
         jsr cvput
         lda ssp
         xba
         jsr cvput
         ldx #0
:ro      lda cfbuf,x
         phx
         jsr cvput
         plx
         inx
         cpx ssp
         bcc :ro
:rn      inc ssrow
         bra :row
:end     lda #$FF
         jsr cvput
         lda #$FF
         jmp cvput
:r       rts
:put     ldx ssp
         sep #$20
         sta cfbuf,x
         rep #$20
         inc ssp
         rts
:cell    lda stcol
         sec
         sbc sscol
         beq :c0
         bcc :r
         clc
         adc #$80
         jsr :put
:c0      lda stcol
         inc
         sta sscol
         lda sttyp
         cmp #4
         beq :date
         jsr celltx
         lda #76
         jsr txasc
         lda txn
         jsr :put
         ldx #0
:t       cpx txn
         bcs :r
         lda txt,x
         phx
         jsr :put
         plx
         inx
         bra :t
:date    lda #6                 ; $C0, the year, A-L, the day
         jsr :put
         lda #$C0
         jsr :put
         ldy #10
         jsr :dc
         ldy #11
         jsr :dc
         ldy #12                ; the month
         lda [STP],y
         and #$000F
         beq :m9
         lda #10
:m9      sta cvnb
         iny
         lda [STP],y
         and #$000F
         clc
         adc cvnb
         clc
         adc #'A'-1
         jsr :put
         ldy #14
         jsr :dc
         ldy #15
:dc      lda [STP],y
         jmp :put

* ---------------- CSV, with Windows's characters ----------------
csvwr    jsr tbsigns
         ldx #$2C
         lda cvto
         cmp #9
         bne :s
         ldx #';'
:s       stx csvs
         stz ssrow
:row     lda cverr
         bne :r
         lda ssrow
         cmp strows
         bcs :r
         stz sscol
         jsr stfirst
         bcs :eol
:c       lda sscol              ; the separators before it
         cmp stcol
         beq :f
         bcs :nx
         lda csvs
         jsr cvput
         inc sscol
         bra :c
:f       jsr :field
:nx      jsr stnext
         bcc :c
:eol     lda sscol              ; and the ones after the last
         inc
         cmp stcols
         bcs :cr
         sta sscol
         lda csvs
         jsr cvput
         bra :eol
:cr      lda #13
         jsr cvput
         lda #10
         jsr cvput
         inc ssrow
         bra :row
:r       rts
:field   lda sttyp
         and #$000F
         cmp #7
         beq :r                 ; a line of dashes: nothing
         cmp #5
         bne :tx
         jsr numtx              ; a number: with the signs of this file
         bcs :tx
         jsr numout
         bra :out
:tx      jsr celltx
:out     stz csvq               ; quotes, if it has a separator or a quote
         ldx #0
:q       cpx txn
         bcs :qd
         lda txt,x
         and #$00FF
         cmp #'"'
         beq :q1
         cmp csvs
         bne :q2
:q1      inc csvq
:q2      inx
         bra :q
:qd      lda csvq
         beq :o
         lda #'"'
         jsr cvput
:o       ldx #0
:o1      cpx txn
         bcs :od
         lda txt,x
         and #$00FF
         phx
         cmp #'"'
         bne :o2
         jsr cvput
         lda #'"'
:o2      cmp #$80
         bcc :o3
         tax                    ; the third table: Windows
         lda cvtout+256-$80,x
         and #$00FF
         bne :o3
         inc cvloss
         lda #'?'
:o3      jsr cvput
         plx
         inx
         bra :o1
:od      lda csvq
         beq :fr
         lda #'"'
         jsr cvput
:fr      rts

* ---- data ----
stnh     dw 0
sthnd    ds STMAXN+2*4
strows   dw 0
stcols   dw 0
stfree   dw 0,0
stcp     adrl 0
stlp     adrl 0
stlrow   dw 0
stlcol   dw 0
stry     dw 0
stsz     dw 0
strow    dw 0
stcol    dw 0
sttyp    dw 0
stlen    dw 0
stover   dw 0
stdat    ds 256
cvcut    dw 0                   ; cells cut or left out
cvform   dw 0                   ; formulas that became values
cvcs     dw 0
cvsep    dw 0
cvcom    dw 0
cvhdr    dw 0
csvq     dw 0
csvw     dw 0
csvs     dw 0
dbh      ds 34
dbn      dw 0
dbl      dw 0
dbt      dw 0
dbdel    dw 0
dbhas    dw 0
dbskip   dw 0
dbrec    dw 0
dbtop    dw 0
dbtyp    ds 256
dblen    ds 256
wkpass   dw 0
wkop     dw 0
wklen    dw 0
wkn      dw 0
wkw      dw 0
wky      dw 0
wkt      dw 0
wklrow   dw 0
wklcol   dw 0
wkcw     ds 258
fb       ds 160
fbs      ds 24
fbp      ds 24
fbl      dw 0
fbn      dw 0
fbt      dw 0
fbe      dw 0
fbq      dw 0
fba      dw 0
fbz      dw 0
fbi      dw 0
fbj      dw 0
fbx      dw 0
fbc      dw 0
fbr      dw 0
nbval    ds 8
nbtmp    ds 8
nbsav    ds 8
nbt      ds 34
nbdig    dw 0
nbpt     dw 0
nbgr     dw 0
nbgn     dw 0
nbe      dw 0
nbes     dw 0
tbdec    dw 0
tbth     dw 0
tbodec   dw 0
dcform   dw 0,15                ; 15 digits, as many as a double has
dcrec                           ; SANE's decimal record
dcsgn    dw 0
dcexp    dw 0
dclen    dfb 0
dcsig    ds 30
dcn      dw 0
txt      ds 260
txc      ds 260
txn      dw 0
txm      dw 0
txi      dw 0
tax      dw 0
ssrow    dw 0
sscol    dw 0
ssp      dw 0
