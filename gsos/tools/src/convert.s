* GS Transporter Tools - Exchange > Convert Files...: text files between DOS
* or Windows and the IIgs: Teach, plain text, the AppleWorks word processor;
* WordStar documents are read too.
* The file is read and written a buffer at a time (cfbuf, cfout), so it can
* be of any length. Every character passes as the IIgs has it (Mac Roman,
* Return = 13): cvgetc makes it from the source, cvputc writes it as the
* destination wants. The tables are in cvtabs.s (../mkcvt.py). The source is
* only read.

CVBUF    = 8192
CVAWW    = 76                   ; AppleWorks lines: characters at most
CVAWP    = 59                   ; the same, lines joined into paragraphs
A_CVERR  = 19
A_CVBIN  = 20
A_CVBAD  = 21
A_CVSAME = 22
A_CVDONE = 23
A_CVLOSS = 24
A_CVNOT  = 25
A_CVTAB  = 26
A_CVMANY = 27

convert  lda #$1007             ; "The file to convert:"
         jsr getfile
         bcc *+3
         rts
         ldx #0                 ; its path (pathbuf is used again below)
:p       lda pathbuf+2,x
         sta cvsrc,x
         inx
         inx
         cpx #258
         bcc :p
         ldx #0                 ; its name, a Pascal string for the window
         sep #$20
         lda namebuf+2          ; (length word, then the name)
         cmp #33
         bcc :nl
         lda #32
:nl      sta cvname
         rep #$20
:n       lda namebuf+4,x
         sta cvname+1,x
         inx
         inx
         cpx #32
         bcc :n
         jsr wait
         jsr cvguess            ; what is it?
         php
         jsr arrow
         plp
         bcc :win
         jmp cvfail
:win     jsr cvwin              ; the choices
         bcc :go
         rts
:go      jsr cvoname            ; Save as..., with a name to start from
         lda #$1008
         ldx #cvonm
         jsr putfile
         bcc :same
         rts
:same    lda pathbuf+2          ; not over the file being read
         cmp cvsrc
         bne :ok
         tay
         ldx #0
:sc      lda pathbuf+4,x
         and #$00FF
         jsr upc
         sta tch
         lda cvsrc+2,x
         and #$00FF
         jsr upc
         cmp tch
         bne :ok
         inx
         dey
         bne :sc
         lda #A_CVSAME
         jmp alert
:ok      jsr wait
         jsr cvrun
         php
         jsr arrow
         plp
         bcc :done
         jmp cvfail
:done    lda #cvsub             ; *0 = the new file's name
         sta subs
         lda pbank
         sta subs+2
         inc nsubs
         ldx #0
:dn      cpx namebuf+2
         bcs :dz
         lda namebuf+4,x
         sta cvsub,x
         inx
         bra :dn
:dz      sep #$20
         lda #0
         sta cvsub,x
         rep #$20
         stz cvdb
         lda cvfrom
         cmp #7
         bcc :txt
         cmp #12
         bcc :tab
:txt
         lda cvloss
         beq :d0
         jsr cvdec              ; *1 = characters that became ?
         lda #sub0
         sta subs+4
         lda pbank
         sta subs+6
         inc nsubs
         lda #A_CVLOSS
         jmp alerts
:d0      lda #A_CVDONE
         jmp alerts
:tab     lda cvcut              ; a table: *1 cells cut, *2 formulas that
         ora cvform             ; became values, *3 characters
         ora cvloss
         beq :d0
         ldx #0
:ts      phx
         lda cvcnts,x
         tax
         lda: 0,x
         jsr cvdec
         plx
         txa
         asl
         tay
         lda cvdb
         clc
         adc #sub0
         sta subs+4,y
         lda pbank
         sta subs+6,y
         inc nsubs
         lda cvdb
         clc
         adc #8
         sta cvdb
         inx
         inx
         cpx #6
         bcc :ts
         lda #A_CVTAB
         jmp alerts
cvcnts   dw cvcut,cvform,cvloss
cvdb     dw 0                   ; where in sub0 cvdec writes

* A in decimal, a C string in sub0
cvdec    sta num
         ldx #0                 ; X the digit's place, Y its value
         stz tch                ; (no zeros in front)
:d       ldy #0
:s       lda num
         cmp cvten,x
         bcc :o
         sbc cvten,x
         sta num
         iny
         bra :s
:o       tya
         bne :p
         ldy tch
         bne :p
         cpx #8
         bne :n
:p       ora #'0'
         pha
         lda tch
         clc
         adc cvdb
         tay
         pla
         sep #$20
         sta sub0,y
         lda #0
         sta sub0+1,y
         rep #$20
         inc tch
:n       inx
         inx
         cpx #10
         bcc :d
         rts
cvten    dw 10000,1000,100,10,1

* cverr: a GS/OS error, or $FFFF not a text, $FFFE not AppleWorks
cvfail   lda cverr
         cmp #$FFFF
         bne :1
         lda #A_CVBIN
         jmp alert
:1       cmp #$FFFE
         bne :2
         lda #A_CVBAD
         jmp alert
:2       cmp #$FFFC
         bne :2b
         lda #A_CVMANY
         jmp alert
:2b      cmp #$FFFD
         bne :3
         lda cvkind
         sta subs
         lda pbank
         sta subs+2
         inc nsubs
         lda #A_CVNOT
         jmp alerts
:3       ldx #sub0
         jsr hex4
         lda #sub0
         sta subs
         lda pbank
         sta subs+2
         inc nsubs
         lda #A_CVERR
         jmp alerts

* ---- what the file is -> cvfrom, cvto; C set: cverr ----
* AppleWorks and Teach files by their type; the others by what is in the
* first 8 KB: no zero bytes; line ends; which set makes letters and lines of
* the bytes over $80
cvguess  stz cvcs
         lda #$2C
         sta cvsep
         stz cvcom
         jsr cvtext
         bcs :r
         lda cvfrom
         cmp #4
         bcc :t
:ok      clc
:r       rts
:t       lda sfgood+2           ; Teach: no table
         cmp #$0050
         beq :ok
         lda cvfrom
         sta cvcs
         jsr cvcsv
         bcs :ok
         lda #7
         sta cvfrom
         dec
         sta cvto
         clc
         rts
* CSV? The first lines must have the same number of ; or tabs or commas; if
* the name ends in .CSV the most frequent one is taken. C clear: yes
cvcsv    ldx #0
         stz cvbest
         stz cvlns
:s       phx
         lda cvseps,x
         jsr :count             ; A = how many in the first line, C clear:
         plx                    ; the same in the others
         bcs :s1
         cmp #0
         beq :s1
         lda cvseps,x
         sta cvsep
         jsr :dec
         clc
         rts
:s1      inx
         inx
         cpx #6
         bcc :s
         jsr :dec
         lda cvname             ; .CSV ?
         and #$00FF
         cmp #5
         bcc :no
         tax
         ldy #3
:e       lda cvname,x
         and #$00FF
         jsr upc
         sep #$20
         cmp cvcsvn,y
         rep #$20
         bne :no
         dex
         dey
         bpl :e
         clc
         rts
:no      sec
         rts
* the separator A: how many in each line, out of quotes
:count   sta cvnb
         stz csvq
         stz cvcnt
         stz cvlns
         ldy #0
         ldx #0
:c       cpx cvil
         bcs :ce
         lda cfbuf,x
         inx
         and #$00FF
         cmp #13
         beq :nl
         cmp #10
         beq :nl
         cmp #'"'
         bne :c1
         lda csvq
         eor #1
         sta csvq
         bra :c
:c1      cmp cvnb
         bne :c
         lda csvq
         bne :c
         iny
         bra :c
:nl      lda csvq
         bne :c
         lda cfbuf,x            ; CR LF
         and #$00FF
         cmp #10
         bne :nl1
         inx
:nl1     lda cvlns
         bne :nl2
         sty cvcnt              ; the first line
         cpy cvbest             ; (the best one so far, for .CSV)
         bcc :nl3
         beq :nl3
         sty cvbest
         lda cvnb
         sta cvsep
         bra :nl3
:nl2     cpy cvcnt
         bne :cn
:nl3     ldy #0
         inc cvlns
         lda cvlns
         cmp #20
         bcc :c
:ce      lda cvlns
         cmp #2
         bcc :cn
         lda cvcnt
         clc
         rts
:cn      sec
         rts
* decimal commas? Digit, comma, digit somewhere (not if commas separate)
:dec     lda cvsep
         cmp #$2C
         beq :dr
         ldx #1
:d       cpx cvil
         bcs :dr
         lda cfbuf,x
         and #$00FF
         cmp #$2C
         bne :dn
         lda cfbuf-1,x
         jsr :dig
         bcc :dn
         lda cfbuf+1,x
         jsr :dig
         bcc :dn
         inc cvcom
         rts
:dn      inx
         bra :d
:dr      rts
:dig     and #$00FF
         cmp #'0'
         bcc :g
         cmp #'9'+1
         bcs :gn
         sec
         rts
:gn      clc
:g       rts
cvseps   dw $3B,9,$2C
cvcsvn   asc '.CSV'
cvbest   dw 0
cvlns    dw 0
cvcnt    dw 0
* the text formats
cvtext   stz cverr
         lda sfgood+2
         cmp #$001A
         bne :1
         lda #4
         sta cvfrom
         lda #3
         sta cvto
         clc
         rts
:1       cmp #$0050
         bne :2
         lda sfgood+4
         cmp #$5445
         bne :2
         lda #3
         sta cvfrom
         sta cvto
         clc
         rts
:2       ldx #14                ; WordPerfect for the IIgs, AppleWorks GS
         lda sfgood+2
         cmp #$00A0
         beq :kt
         inx
         cmp #$0050
         bne :2a
         lda sfgood+4
         cmp #$8010
         bne :2a
:kt      stx cvfrom
         stz cvto
         clc
         rts
:2a      jsr cvopen
         bcs :e
         jsr cvfill
         jsr cvclose
         lda cverr
         beq :3
:e       sec
         rts
:3       stz cvsc
         stz cvsc+2
         stz cvsc+4
         stz cvlf
         stz cvws
         stz cvcrlf
         stz cvwe
         stz cvwd
         stz cv437
         jsr cvmagic            ; a format known by how it starts
         bcs :kn
         lda cfbuf              ; WordStar 5 to 7: the header sequence
         cmp #$7D1D
         bne :3a
         lda #6
         jmp :ws
:kn      sec
         rts
:3a      lda sfgood+2           ; WordPerfect 4: its codes close
         cmp #$0004
         beq :3b
         jsr wp4is
         bcc :3b
         lda #14
         jmp :ws
:3b      ldx #0
:l       cpx cvil
         bcs :ld
         jsr cvscan
         lda cfbuf,x
         and #$00FF
         beq :bin
:l1      cmp #$80
         bcc :nx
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
         lda cvwt-$80,y
         and #$0030
         lsr
         lsr
         lsr
         lsr
         clc
         adc cvsc+4
         sta cvsc+4
:nx      inx
         bra :l
:bin     lda #$FFFF             ; a program, a picture...
         sta cverr
         sec
         rts
:ld      lda cvwe               ; WordStar 3, 4: most words end with bit 7
         cmp #3
         bcc :ld1
         asl
         cmp cvwd
         bcs :ws4
:ld1     lda cvws               ; or there are soft returns (an i with a grave
         beq :l3                ; accent of code page 850 before a lone LF
         lda cvcrlf             ; looks the same: WordStar has CR LF too)
         beq :l3
:ws4     lda #5
:ws      sta cvfrom
         stz cvto
         clc
         rts
:l3      lda cvlf               ; a line feed: not of the IIgs
         beq :l2
         stz cvsc+4
:l2      stz cvto
         lda cvsc               ; none for sure: DOS, or with a TXT type
         ora cvsc+2             ; and no line feeds the IIgs
         ora cvsc+4
         bne :sc
         lda cvlf
         bne :dos
         lda sfgood+2
         cmp #$0004
         beq :gs
:dos     stz cvfrom             ; 850, or 437 by its lines and signs
         lda cv437
         beq :850
         inc cvfrom
:850     clc
         rts
:sc      lda cvsc
         cmp cvsc+2
         bcc :wm
         cmp cvsc+4
         bcs :dos
         bra :gs
:wm      lda cvsc+2
         cmp cvsc+4
         bcc :gs
         lda #2
         sta cvfrom
         clc
         rts
:gs      lda #3
         sta cvfrom
         sta cvto
         clc
         rts

* what the byte at X of the buffer says, with the next one; X is kept
cvscan   lda cfbuf+1,x
         and #$00FF
         sta cvnb
         lda cfbuf,x
         and #$00FF
         cmp #13
         bne :1
         lda cvnb
         cmp #10
         bne :r
         sta cvcrlf
:r       rts
:1       cmp #10
         bne :2
         inc cvlf
         rts
:2       cmp #$8D               ; WordStar's soft return: $8D, LF
         bne :3
         lda cvnb
         cmp #10
         bne :r
         inc cvws
         rts
:3       cmp #$21               ; the end of a word?
         bcc :r
         tay
         lda cvnb
         cmp #' '
         beq :w
         cmp #13
         beq :w
         cmp #$8D
         bne :b
:w       inc cvwd
         cpy #$E1               ; a small letter with bit 7
         bcc :b
         cpy #$FB
         bcs :b
         inc cvwe
:b       cpy #$F2               ; signs only 437 has: >= <= square root ~
         beq :4
         cpy #$F3
         beq :4
         cpy #$F7
         beq :4
         cpy #$FB
         beq :4
         cpy #$B5               ; corners of single and double lines, next to
         bcc :r2                ; a line: letters in 850
         cpy #$DF
         bcs :r2
         lda cvmix-$B5,y
         and #$00FF
         beq :r2
         lda cvnb
         cmp #$C4
         beq :4
         cmp #$CD
         beq :4
         cpx #0
         beq :r2
         lda cfbuf-1,x
         and #$00FF
         cmp #$C4
         beq :4
         cmp #$CD
         bne :r2
:4       inc cv437
:r2      rts
*              B5B6B7B8B9BABBBCBDBEBFC0C1C2C3C4C5C6C7C8C9CACBCCCDCECF
cvmix    hex 010101010000000001010000000000000001010000000000000001
*              D0D1D2D3D4D5D6D7D8D9DADBDCDDDE
         hex 010101010101010101000000000000

* a format that is known but not converted yet: C set, cverr = $FFFD and its
* name in cvkind
cvmagic  lda sfgood+2           ; by the file type: AppleWorks's others
         ldx #10
         cmp #$0019
         beq :kc
         inx
         cmp #$001B
         beq :kc
         lda cfbuf              ; Lotus: a record 0, 2 bytes, version 4xx
         bne :mg
         lda cfbuf+2
         cmp #2
         bne :mg
         lda cfbuf+4
         and #$FF00
         cmp #$0400
         bne :mg
         ldx #9
:kc      stx cvfrom
         txa
         asl
         tax
         lda cvtos-16,x
         sta cvto
         pla                    ; (out of cvguess too)
         clc
         rts
:mg      lda cfbuf              ; RTF: {\rt
         cmp #$5C7B
         bne :m5
         lda cfbuf+2
         cmp #$7472
         bne :m5z
         ldx #12
         bra :kc
:m5z     lda cfbuf
:m5      cmp #$57FF             ; WordPerfect 5: a document, version 0, no
         bne :m6                ; password
         lda cfbuf+2
         cmp #$4350
         bne :m6
         lda cfbuf+9
         cmp #$000A
         bne :m6
         lda cfbuf+12
         bne :m6
         ldx #13
         bra :kc
:m6      ldx #0                 ; by the first bytes
:t       lda cvmags,x
         beq :dbf
         sta cvkind
         lda cvmags+2,x
         cmp cfbuf
         bne :n
         lda cvmags+4,x
         cmp cfbuf+2
         beq :y1
:n       txa
         clc
         adc #6
         tax
         bra :t
:dbf     lda cfbuf              ; dBASE, FoxPro: a version, then a date
         and #$00FF
         cmp #$03
         beq :df
         cmp #$83
         beq :df
         cmp #$8B
         beq :df
         cmp #$F5
         beq :df
         cmp #$30
         bne :no
:df      lda cfbuf+8            ; (and the header's length: 32 for each field
         and #$001F             ; and 1 or more at the end)
         beq :no
         lda cfbuf+2
         and #$00FF
         beq :no
         cmp #13
         bcs :no
         lda cfbuf+3
         and #$00FF
         beq :no
         cmp #32
         bcs :no
         ldx #8
         brl :kc
:y1      lda #$FFFD
         sta cverr
         sec
         rts
:no      clc
         rts
cvmags   dw kn_wp,$57FF,$4350
         dw kn_wk,$0000,$0002
         dw kn_word,$BE31,$0000
         dw kn_word,$BE32,$0000
         dw kn_doc,$CFD0,$E011
         dw kn_zip,$4B50,$0403
         dw 0
kn_wp    asc 'WordPerfect 6 or later, or with a password',00
kn_wk    asc 'Quattro Pro or Symphony',00
kn_word  asc 'Word (DOS)',00
kn_doc   asc 'Word or Excel (Windows)',00
kn_zip   asc 'ZIP',00
* what to make first of 8 dBASE, 9 Lotus, 10, 11 AppleWorks
cvtos    dw 7,6,8,8,0,0

* ---- the window: from, to, join lines; C set: cancelled ----
cvwin    pha
         pha
         pea 0
         pea 0
         pea 0
         pea 0
         lda pbank
         pha
         pea cvdraw
         pea 0
         pea 0
         pea 2                  ; rWindParam1 5
         pea 0
         pea 5
         pea $800E
         TOOL $610E             ; NewWindow2
         pla
         sta swin
         pla
         sta swin+2
         bcc :ok
         sec
         rts
:ok      lda swin+2
         pha
         lda swin
         pha
         TOOL $1B04             ; SetPort
         lda cvfrom             ; (the lists are in another order)
         ldx #cvflst
         jsr cvidx
         clc
         adc #$341
         ldx #35
         jsr setval
         ldx #$351              ; the two lists: texts, tables
         ldy #$361
         lda cvto
         cmp #6
         bcc :t1
         cmp #10
         bcs :t1
         adc #$361-6
         tay
         bra :ts
:t1      ldx #cvtlst
         jsr cvidx
         clc
         adc #$351
         tax
         ldy #$361
:ts      phy
         txa
         ldx #36
         jsr setval
         pla
         ldx #44
         jsr setval
         lda #1
         ldx #45
         jsr setval
         lda #0
         ldx #37
         jsr setval
         ldx #0                 ; (they are all there)
:cs      lda #1
         sta cvctls+4,x
         txa
         clc
         adc #6
         tax
         cpx #42
         bcc :cs
:loop    jsr cvcp
         pha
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
         cmp #2
         beq :end
         cmp #1
         bne :loop
         ldx #35
         jsr getval
         sec
         sbc #$341
         asl
         tax
         lda cvflst,x
         sta cvfrom
         ldx #36
         jsr getval
         sec
         sbc #$351
         asl
         tax
         lda cvtlst,x
         sta cvto
         ldx #37
         jsr getval
         sta cvjoin
         ldx #45
         jsr getval
         sta cvhdr
         lda cvfrom
         cmp #7
         bcc :end
         cmp #12
         bcs :end
         ldx #44
         jsr getval
         sec
         sbc #$361-6
         sta cvto
:end     lda swin+2
         pha
         lda swin
         pha
         TOOL $0B0E             ; CloseWindow
         lda hit
         cmp #2                 ; C set: Cancel
         rts
* show what goes with the kind of file chosen: texts have one list of what
* can be made, tables another; the note on the code pages is for 850 and 437
cvcp     ldx #35
         jsr getval
         sec
         sbc #$341
         asl
         tax
         lda cvflst,x
         sta cvnb
         cmp #7
         bcc :l0
         cmp #12
         bcs :l0
         lda #7                 ; a table
         bra :l1
:l0      cmp #2                 ; (a text: 0, 1 DOS, 2 others)
         bcc :l1
         lda #2
:l1      sta cvnb
         ldx #0
:l       lda cvctls,x
         beq :r
         ldy #0
         lda cvctls+2,x         ; 0 texts, 1 tables, 2 DOS texts
         beq :tx
         cmp #1
         beq :tb
         lda cvnb
         cmp #2
         bcs :s
         iny
         bra :s
:tx      lda cvnb
         cmp #7
         bcs :s
         iny
         bra :s
:tb      lda cvnb
         cmp #7
         bcc :s
         iny
:s       tya
         cmp cvctls+4,x         ; as it is already?
         beq :n
         sta cvctls+4,x
         phx
         pha
         pha                    ; the result
         pha
         lda swin+2
         pha
         lda swin
         pha
         pea 0
         lda cvctls,x
         pha
         TOOL $3010             ; GetCtlHandleFromID
         lda 5,s                ; (the handle stays on the stack)
         beq :h
         TOOL $0F10             ; ShowControl
         bra :d
:h       TOOL $0E10             ; HideControl
:d       pla
         plx
:n       txa
         clc
         adc #6
         tax
         bra :l
:r       rts
* where the code A is in the list at X
cvidx    sta cvnb
         ldy #0
:l       lda: 0,x
         cmp cvnb
         beq :y
         inx
         inx
         iny
         cpy #16
         bcc :l
         ldy #0
:y       tya
         rts
* the lists' lines: what cvfrom and cvto are for each
cvflst   dw 0,1,2,3,4,15,5,6,12,13,14,7,8,9,10,11
cvtlst   dw 0,1,2,11,12,3,4,5,10,13
cvctls   dw 36,0,1
         dw 37,0,1
         dw 46,0,1
         dw 38,2,1
         dw 44,1,1
         dw 45,1,1
         dw 47,1,1
         dw 0
cvdraw   phb
         phk
         plb
         jsr frame
         pea 212
         pea 16
         TOOL $3A04             ; MoveTo
         lda pbank
         pha
         pea cvname
         TOOL $A504             ; DrawString
         plb
         rtl

* a name for the new file: the old one without its extension, and ours;
* 15 characters at most (8 before the dot for DOS)
cvoname  lda cvname
         and #$00FF
         sta cnt
         tax                    ; the last dot, not the first character
:d       cpx #2
         bcc :nd
         lda cvname,x
         and #$00FF
         cmp #'.'
         beq :dot
         dex
         bra :d
:dot     dex
         stx cnt
:nd      lda cvto
         asl
         tax
         lda cvexts,x
         sta sdst               ; C string of the extension
         lda cvmax,x
         cmp cnt
         bcs :c0
         sta cnt
:c0      ldx #0
:c       cpx cnt
         bcs :x
         lda cvname+1,x
         and #$00FF
         cmp #' '               ; a space: a dot (none for DOS)
         bne :c1
         lda #'.'
:c1      sep #$20
         sta cvonm+2,x
         rep #$20
         inx
         bra :c
:x       ldy sdst
:x1      lda: 0,y
         and #$00FF
         beq :xd
         sep #$20
         sta cvonm+2,x
         rep #$20
         inx
         iny
         bra :x1
:xd      stx cvonm
         rts
cvexts   dw cve0,cve1,cve2,cve3,cve3,cve3,cve4,cve5,cve6,cve6
         dw cve7,cve8,cve9,cve9
cvmax    dw 9,10,12,8,8,8,12,12,8,8,8,10,12,8
cve0     asc '.TEACH',00
cve1     asc '.TEXT',00
cve2     asc '.AW',00
cve3     asc '.TXT',00
cve4     asc '.SS',00
cve5     asc '.DB',00
cve6     asc '.CSV',00
cve7     asc '.RTF',00
cve8     asc '.AWGS',00
cve9     asc '.WP',00

* ---------------- the conversion: cvsrc -> pathbuf ----------------
cvrun    stz cverr
         stz cvloss
         stz cvcr
         stz cvback
         stz cvll
         stz cvlast
         stz cvop
         stz cvtot
         stz cvtot+2
         stz awleft
         stz awcr
         stz awlen
         stz awacc
         lda #1                 ; WordStar: at the start of a line
         sta wsbol
         stz wslast
         stz wshy
         stz cvsty
         stz wpnext
         stz wponce
         stz cvosty
         stz tenr
         stz terl
         stz terl+2
         stz stnh               ; (the free memory: what is asked for)
         lda cvjoin
         sta cvpar
         lda cvfrom             ; these have paragraphs already
         cmp #4
         bcc :o
         stz cvjoin
         beq :o                 ; (AppleWorks's have columns, often)
         lda #1
         sta cvpar
:o       jsr cvopen
         bcc :a
         rts
:a       lda cvfrom
         cmp #7                 ; a table: src/tables.s
         bcc :a1
         cmp #12
         bcs :a1
         jsr tbrun
         bcs *+5
         jmp :c2
         rts
:a1      jsr :begin             ; what the format has before the text
         lda cverr
         bne :a2
         jsr cvmake             ; the new file
         bcs *+5
         jmp :c
:a2      jsr cvclose
         jsr stdone
         sec
         rts
:begin   lda cvfrom
         cmp #3
         bne *+5
         jmp terd
         cmp #4
         bne *+5
         jmp awhead
         cmp #12
         bne *+5
         jmp rtstart
         cmp #13
         bne *+5
         jmp wp5head
         cmp #15
         bne *+5
         jmp aghead
         rts
:start   lda cvto
         bne *+5
         jmp testart
         cmp #2
         bne *+5
         jmp awstart
         cmp #10
         bne *+5
         jmp rtfhead
         cmp #11
         bne *+5
         jmp agstart
         cmp #12
         bcc :sr
         jmp wpstart
:sr      rts
:finish  lda cvto
         cmp #2
         bne *+5
         jmp awend
         cmp #10
         bne *+5
         jmp rtfend
         cmp #11
         bne *+5
         jmp agend
         cmp #12
         bcc :sr
         jmp wpend
:c       jsr :start
:l       lda cverr
         beq *+5
         jmp :end
         jsr cvc
         bcs :eof
         cmp #13
         beq :cr
         sta cvlast
         inc cvll
         jsr cvputc
         bra :l
:cr      lda cvjoin             ; the end of a line: of a paragraph too?
         beq :out
         lda cvll               ; a short line ends one
         cmp #50
         bcc :out
         jsr cvc                ; and so does what comes after it: an empty
         bcs :oute              ; or indented line, a list
         sta cvbk
         inc cvback
         cmp #13
         beq :out
         cmp #12
         beq :out
         cmp #9
         beq :out
         cmp #' '
         beq :out
         cmp #'-'
         beq :out
         cmp #'*'
         beq :out
         lda cvlast             ; no: a space, or nothing after a hyphen
         cmp #' '
         beq :j
         cmp #'-'
         beq :j
         lda #' '
         jsr cvputc
:j       lda #1                 ; (the paragraph's first line was long: the
         sta cvll               ; next ones count from their start)
         bra :l
:out     lda #13
         jsr cvputc
         stz cvll
         bra :l
:oute    lda #13
         jsr cvputc
:eof     jsr :finish
         jsr cvflush
:end     jsr cvclose
         lda cverr
         bne :bad
         lda cvto               ; Teach: the resource fork
         bne :c3
         jsr cvteach
:c3      jsr stdone
:c2      jsr cvoclose
         lda cverr
         bne :bad
         clc
         rts
:bad     jsr cvoclose
         jsr stdone
         lda #pathbuf+2         ; half a file: removed
         sta dspath
         lda pbank
         sta dspath+2
         GSOS $2002;dsparm      ; DestroyGS
         sec
         rts

* the next character, with one that was put back
cvc      lda cvback
         beq cvgetc
         stz cvback
         lda cvbk
         clc
         rts

* ---- a character of the source, as the IIgs has it; C set: the end ----
cvgetc   lda cvfrom
         asl
         tax
         jmp (:t,x)
:t       dw :l,:l,:l,:te,awget,wsget,wsget,:l,:l,:l,:l,:l
         dw rtfget,wp5get,wp4get,agget
:te      jsr ternext            ; (Teach's styles)
:l       jsr cvget
         bcc *+3
         rts
         cmp #10                ; LF: after CR nothing, alone a Return
         bne :1
         lda cvcr
         beq :ret
         stz cvcr
         bra :l
:1       stz cvcr
         cmp #13
         bne :2
         inc cvcr
:ret     lda #13
         clc
         rts
:2       cmp #$1A               ; Control-Z: the end of a DOS text
         bne :3
         lda cvfrom
         cmp #2
         bcs :l
         sec
         rts
:3       cmp #$20
         bcs :4
         cmp #9
         beq :ok
         cmp #12
         beq :ok
         bra :l                 ; other control characters: left out
:4       cmp #$7F
         beq :l
         cmp #$80
         bcc :ok
         ldy cvfrom
         cpy #3
         beq :ok
         pha                    ; through the table of the set
         tya
         asl
         tay
         pla
         clc
         adc cvtofs,y
         tax
         lda cvtin-$80,x
         and #$00FF
         bne :ok
         inc cvloss
         lda #'?'
:ok      clc
         rts
cvtofs   dw 0,128,256

* ---- write a character ----
* (a change of style first)
cvputc   sta cvpch
         lda cvsty
         cmp cvosty
         beq :same
         lda cvpch              ; (AppleWorks's end at a Return by themselves)
         cmp #13
         bne :ch
         lda cvto
         cmp #2
         beq :same
:ch      jsr cvstch
         lda cvsty
         sta cvosty
:same    lda cvto
         asl
         tax
         lda cvpch
         jmp (:t,x)
:t       dw cvputx,cvputx,awput,cvputx,cvputx,cvputx,0,0,0,0
         dw rtfput,agput,wpput,wpput
cvputx   ldx cvto
         cpx #2
         bcs :dos
         cmp #12                ; Teach has no page breaks
         bne :w
         cpx #0
         bne :w
         lda #13
:w       jmp cvput
:dos     cmp #13
         bne :d1
         jsr cvput
         lda #10
         jmp cvput
:d1      cmp #$80
         bcc :w
         cmp #$C9               ; ...
         bne :d2
         cpx #5
         beq :d2
         lda #'.'
         jsr cvput
         lda #'.'
         jsr cvput
         lda #'.'
         jmp cvput
:d2      sta tch
         txa                    ; 3, 4, 5: the tables 0, 1, 2
         sec
         sbc #3
         xba
         lsr
         clc
         adc tch
         tax
         lda cvtout-$80,x
         and #$00FF
         bne :w
         inc cvloss
         lda #'?'
         bra :w

* ---- AppleWorks word processor, reading ----
awhead   lda #300               ; the header, then the line records
         sta cnt
         ldx #0
:l       phx
         jsr cvget
         plx
         bcs :bad
         cpx #4
         bne :1
         cmp #$4F
         bne :bad
:1       cpx #183               ; written by 3.0: the first record is not one
         bne :2
         sta awv3
:2       inx
         cpx cnt
         bcc :l
         lda awv3
         beq :ok
         jsr cvget
         jsr cvget
:ok      clc
         rts
:bad     lda cverr
         bne :b1
         lda #$FFFE
         sta cverr
:b1      sec
         rts
awget    lda awleft
         beq :rec
         dec awleft
         jsr cvget
         bcs :r
         and #$007F
         cmp #$20
         bcs :ok
         cmp #$0B               ; a sticky space
         beq :sp
         cmp #$16               ; a tab
         beq :tab
         cmp #9                 ; 1 to 8: a style begins, ends
         bcs awget
         tay
         lda awstys,y
         and #$00FF
         tax
         tya
         lsr                    ; (odd: it begins)
         jsr styset
         bra awget
:tab     lda #9
         bra :ok
:sp      lda #' '
:ok      clc
:r       rts
:rec     lda awcr               ; the Return at the end of the line
         beq :new
         stz awcr
:ret     stz cvsty              ; (styles go no further)
         lda #13
         clc
         rts
:new     jsr cvget              ; the next record
         bcs :r
         sta awb
         jsr cvget
         bcs :r
         cmp #$00FF
         beq :end
         cmp #$00D0             ; an empty line
         beq :ret
         cmp #$00E9             ; a new page
         beq :ff
         cmp #0
         bne :new               ; another command
         lda awb
         cmp #2
         bcc :new
         jsr cvget              ; the column, or $FF: a ruler
         bcs :r
         sta tch
         jsr cvget              ; the length, bit 7: Return
         bcs :r
         ldx tch
         cpx #$00FF
         beq :rul
         pha
         and #$007F
         sta awleft
         pla
         and #$0080
         sta awcr
         brl awget
:rul     lda awb
         dec
         dec
         sta awb
:rl      lda awb
         beq :new
         dec awb
         jsr cvget
         bcc :rl
         rts
:ff      lda #12
         clc
         rts
:end     sec
         rts

awstys   dfb 0,1,1,$40,$40,$80,$80,4,4
wsstys   dfb 2,1,4,1,$13,4,$14,$40,$16,$80,$19,2,0,0

* ---- WordStar, reading (all versions) ----
* Up to 4 the last letter of a word has bit 7 on; 5 to 7 have a header and
* "symmetrical sequences" ($1D, a count, a type...) for tabs, fonts, notes.
* Lines that the word wrap made end with $8D: a paragraph is put together
* again. Left out: dot commands (but .PA, a new page), notes.
wsget    jsr cvget
         bcs :end
         cmp #$1D
         bne *+5
         jmp :sym
         cmp #$1B
         bne *+5
         jmp :ext
         cmp #$1A               ; the end (the style library may follow)
         beq :end
         cmp #$8D
         bne *+5
         jmp :soft
         cmp #$8C               ; where a page ended
         beq wsget
         cmp #$A0
         bne *+5
         jmp :sp
         and #$007F
         cmp #13
         bne *+5
         jmp :ret
         cmp #12
         beq :ret
         cmp #9
         bne *+5
         jmp :tab
         cmp #$0F               ; a binding space
         beq :bs
         cmp #$1F               ; a word broken here: no hyphen, no space
         beq :hy
         sta cvnb
         cmp #$20
         bcc :sty
         cmp #$7F
         beq wsget
         cmp #'.'
         bne :out
         ldx wsbol
         cpx #1
         bne *+5
         jmp :dot
:out     stz wsbol
         stz wshy
         sta wslast
         clc
         rts
:end     sec
         rts
:sty     ldx #0                 ; each of these begins or ends a style
:y1      lda wsstys,x
         and #$00FF
         beq :y3
         sta wst
         lda cvnb
         cmp wst
         beq :y2
         inx
         inx
         bra :y1
:y2      lda wsstys+1,x
         and #$00FF
         cmp #2                 ; (^Y was a colour up to 4)
         bne :y4
         ldy cvfrom
         cpy #5
         beq :y3
:y4      tax
         jsr stytog
:y3      jmp wsget
:bs      lda #' '
         bra :out
:hy      inc wshy
         brl wsget
:ret     ldx #1
         stx wsbol
         stx wslast
         stz wshy
         clc
         rts
:soft    ldx wsbol              ; a space between the lines, if there is none
         lda #2
         sta wsbol
         cpx #0
         bne :l
         lda wshy
         bne :l
         lda wslast
         cmp #' '
         beq :l
         lda #' '
         sta wslast
         clc
         rts
:l       jmp wsget
* soft spaces: after a space they justify the line, after a soft return they
* are the margin; anywhere else they were a tab
:sp      lda wsbol
         cmp #2
         beq :l
         lda wslast
         cmp #' '
         beq :l
         cmp #9
         beq :l
:tab     lda #9
         brl :out
* a dot command: up to the end of its line
:dot     jsr :dc
         bcc *+5
         jmp :end
         sta wst
         cmp #13
         beq :l
         jsr :dc
         bcc *+5
         jmp :end
         cmp #13
         beq :l
         xba
         ora wst
         sta wst
:d1      jsr :dc
         bcc *+5
         jmp :end
         cmp #13
         bne :d1
         lda wst
         cmp #$4150             ; PA
         bne :l
         lda #12
         clc
         rts
:dc      jsr cvget
         bcs :r
         cmp #$1D
         bne :dc1
         jsr :skip
         bcc :dc
         rts
:dc1     and #$007F
         jsr upc
         clc
:r       rts
:sym     lda cvfrom             ; (3 and 4 had none)
         cmp #5
         bne *+5
         jmp wsget
         jsr :skip
         bcc *+5
         jmp :end
         lda wst
         cmp #9
         beq :tab
         jmp wsget
* over a symmetrical sequence; its type in wst
:skip    jsr cvget
         bcs :r
         sta wsn
         jsr cvget
         bcs :r
         xba
         ora wsn
         sta wsn
         beq :sk0
         jsr cvget
         bcs :r
         sta wst
:s1      dec wsn
         beq :sk0
         jsr cvget
         bcs *+5
         jmp :s1
         rts
:sk0     clc
         rts
* $1B, a character of the PC's set (437), $1C
:ext     jsr cvget
         bcs :e1
         pha
         jsr cvget
         pla
         cmp #$80
         bcc :x1
         tax
         lda cvtin,x            ; (the second table)
         and #$00FF
         bne :x2
         inc cvloss
         lda #'?'
:x2      jmp :out
:x1      cmp #$20
         bcs :x2
         jmp wsget
:e1      sec
         rts

* ---- AppleWorks word processor, writing ----
* Lines of CVAWW characters with no side margins (a DOS text has its own
* lines of up to 80), or of CVAWP with the usual ones (paragraphs)
awstart  ldx #0
:h       lda cvawh,x
         and #$00FF
         cpx #91                ; the smallest margin on the screen
         bne :h1
         ldy cvpar
         beq :h1
         lda #10
:h1      phx
         jsr cvput
         plx
         inx
         cpx #300
         bcc :h
         lda #CVAWP
         sta awmax
         lda cvpar
         bne :r
         lda #CVAWW
         sta awmax
         lda #0                 ; left margin 0, right margin 0
         ldx #$D9
         jsr awcmd
         lda #0
         ldx #$DA
         jmp awcmd
:r       rts
awcmd    phx
         jsr cvput
         pla
         jmp cvput
awput    sta awch
         jsr awflac
         lda awch
         cmp #13
         beq :cl
         cmp #12
         bne :1
:cl      jsr awclose            ; (the styles end with the paragraph)
         lda awch
:1       cmp #13
         bne :2
         lda awlen
         bne :cr
         lda #0                 ; an empty line
         ldx #$D0
         jmp awcmd
:cr      lda #$80
         jmp awline
:2       cmp #12
         bne :3
         lda awlen
         beq :ff
         lda #$80
         jsr awline
:ff      lda #0
         ldx #$E9
         jmp awcmd
:3       cmp #9                 ; a tab: up to the next multiple of 8
         bne :4
:t       lda #' '
         jsr awadd
         lda awlen
         and #7
         bne :t
         rts
:4       cmp #$80
         bcc awadd
         cmp #$C9               ; ...
         bne :5
         lda #'.'
         jsr awadd
         lda #'.'
         jsr awadd
         lda #'.'
         bra awadd
:5       tax
         lda cvasc-$80,x
         and #$00FF
         bne :6
         inc cvloss
         lda #'?'
         bra awadd
:6       cmp #$80
         bcc awadd
         inc awacc
         and #$007F
         jmp awadd
* an accented letter before this character (awch): at a word's end an
* apostrophe follows it
awflac   lda awacc
         beq :r
         stz awacc
         lda awch
         cmp #$80
         bcc :a
         tax                    ; (another accent, or a curly quote)
         lda cvasc-$80,x
         and #$007F
:a       cmp #$27
         beq :r
         jsr upc
         cmp #'A'
         bcc :ap
         cmp #'Z'+1
         bcc :r
:ap      lda #$27
         ldx cvto
         cpx #12
         bne awadd
         jmp wpch
:r       rts
* a character into the line; a full line is written up to its last space
awadd    ldx awlen
         sep #$20
         sta awbuf,x
         rep #$20
         inx
         stx awlen
         cpx awmax
         bcs :full
         rts
:full    lda awbuf-1,x
         and #$00FF
         cmp #' '
         beq :cut
         dex
         bne :full
         ldx awlen              ; no space in it: all of it
:cut     stx awcut
         lda awlen
         pha
         stx awlen
         lda #0
         jsr awline             ; (no Return)
         pla
         sec
         sbc awcut
         sta awlen
         beq :r
         ldx awcut              ; the rest begins the next line
         ldy #0
:m       lda awbuf,x
         sep #$20
         sta awbuf,y
         rep #$20
         inx
         iny
         cpy awlen
         bcc :m
:r       rts
* write awbuf as a text record, A = $80 with a Return; then empty
awline   sta awb
         lda awlen
         inc
         inc
         jsr cvput
         lda #0
         jsr cvput
         lda #0
         jsr cvput
         lda awlen
         ora awb
         jsr cvput
         ldx #0
:l       cpx awlen
         bcs :r
         lda awbuf,x
         phx
         jsr cvput
         plx
         inx
         bra :l
:r       stz awlen
         rts
awend    lda awacc              ; the last line, and the end marks
         beq :1
         stz awacc
         lda #$27
         jsr awadd
:1       lda awlen
         beq :2
         lda #$80
         jsr awline
:2       lda #$FF
         jsr cvput
         lda #$FF
         jmp cvput

* ---- Teach's resource fork: its styles ----
cvteach  GSOS $2014;cvocl       ; close the data fork, open the other
         lda #1
         sta cvoo+10
         GSOS $2010;cvoo
         bcs :e
         lda cvoo+2
         sta cvocl+2
         sta cvwr+2
         jmp teend
:e       sta cverr
         rts

* ---- files ----
cvopen   lda #cvsrc
         sta cvso+4
         lda pbank
         sta cvso+6
         stz cvip
         stz cvil
         GSOS $2010;cvso        ; OpenGS, to read
         bcs :e
         lda cvso+2
         sta cvrd+2
         sta cvscl+2
         clc
         rts
:e       sta cverr
         rts
cvclose  GSOS $2014;cvscl
         rts
* fill the buffer; at the end cvil = 0
cvfill   stz cvip
         stz cvil
         GSOS $2012;cvrd
         bcc :ok
         cmp #$004C             ; the end of the file
         beq :r
         sta cverr
:r       rts
:ok      lda cvrd+12
         sta cvil
         rts
* the next byte in A; C set: the end
cvget    ldx cvip
         cpx cvil
         bcc :h
         jsr cvfill
         ldx #0
         lda cvil
         beq :end
:h       lda cfbuf,x
         and #$00FF
         inx
         stx cvip
         clc
         rts
:end     sec
         rts
* create and open the new file (one of that name is replaced: Standard File
* has asked)
cvmake   lda #pathbuf+2
         sta dspath
         sta cvcrp+2
         sta cvoo+4
         lda pbank
         sta dspath+2
         sta cvcrp+4
         sta cvoo+6
         GSOS $2002;dsparm      ; DestroyGS
         bcc :c
         cmp #$0046             ; there was none
         bne :e
:c       lda cvto
         asl
         tax
         lda cvtyp,x
         sta cvcrp+8
         lda cvaux,x
         sta cvcrp+10
         lda #1                 ; Teach: a file with two forks
         cpx #0
         bne :s
         lda #5
:s       sta cvcrp+14
         GSOS $2001;cvcrp       ; CreateGS
         bcs :e
         stz cvoo+10
         GSOS $2010;cvoo        ; OpenGS, to write
         bcs :e
         lda cvoo+2
         sta cvwr+2
         sta cvocl+2
         lda #cfout
         sta cvwr+4
         lda pbank
         sta cvwr+6
         clc
         rts
:e       sta cverr
         rts
cvoclose GSOS $2014;cvocl
         bcc :r
         ldx cverr              ; (the first error counts)
         bne :r
         sta cverr
:r       rts
cvput    ldx cvop
         sep #$20
         sta cfout,x
         rep #$20
         inx
         stx cvop
         cpx #CVBUF
         bcs cvflush
         rts
cvflush  lda cvop
         beq :r
         sta cvwr+8
         clc
         adc cvtot
         sta cvtot
         bcc :n
         inc cvtot+2
:n       stz cvop
         lda cverr
         bne :r
         GSOS $2013;cvwr        ; WriteGS
         bcc :r
         sta cverr
:r       rts

* ---- data ----
* Teach, text, AppleWorks; DOS and Windows texts are BIN: in a TXT file
* PRODRIVE would turn the line ends once more
cvtyp    dw $50,$04,$1A,$06,$06,$06,$1B,$19,$06,$06,$06,$50,$A0,$06
cvaux    dw $5445,0,0,0,0,0,0,0,0,0,0,$8010,0,0
cvso     dw 3
         dw 0
         adrl 0
         dw 1
cvoo     dw 4
         dw 0
         adrl 0
         dw 2
         dw 0                   ; +10: which fork (set before each open)
cvrd     dw 4
         dw 0
         adrl cfbuf
         adrl CVBUF
         adrl 0
cvwr     dw 4
         dw 0
         adrl 0
         adrl 0
         adrl 0
cvscl    dw 1
         dw 0
cvocl    dw 1
         dw 0
cvcrp    dw 5
         adrl 0
         dw $C3
         dw 0
         adrl 0
         dw 1
cvfrom   dw 0                   ; 850, 437, Windows, IIgs, AppleWorks, WordStar
cvto     dw 0                   ; Teach, text, AppleWorks, 850, 437, Windows
cvjoin   dw 0
cvpar    dw 0                   ; a Return ends a paragraph, not a line
cvws     dw 0
cvcrlf   dw 0
cvwe     dw 0                   ; words that end with bit 7, all words
cvwd     dw 0
cv437    dw 0
cvnb     dw 0
cvkind   dw 0
wsbol    dw 0                   ; line start: 1 after a Return, 2 a soft one
wslast   dw 0
wshy     dw 0
wsn      dw 0
wst      dw 0
cverr    dw 0
cvloss   dw 0
cvsc     dw 0,0,0
cvlf     dw 0
cvcr     dw 0
cvback   dw 0
cvbk     dw 0
cvll     dw 0
cvlast   dw 0
cvip     dw 0
cvil     dw 0
cvop     dw 0
cvtot    adrl 0
awv3     dw 0
awleft   dw 0
awcr     dw 0
awb      dw 0
awch     dw 0
awacc    dw 0
awlen    dw 0
awmax    dw 0
awcut    dw 0
awbuf    ds 90
cvname   ds 36
cvonm    ds 20
cvsub    ds 70
cvsrc    ds 260
