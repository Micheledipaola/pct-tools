* GS Transporter Tools - Exchange > Convert Files...: formats with styles.
* Read: RTF, WordPerfect (4.x and the IIgs's; 5.x), AppleWorks GS, the runs of
* a Teach document. Written: RTF, AppleWorks GS, WordPerfect (IIgs; 4.2).
* A reader keeps the style of the character it gives in cvsty; cvputc
* (convert.s) calls cvstch when it changes. The bits are AppleWorks GS's:
* 1 bold, 2 italic, 4 underline, $40 superscript, $80 subscript.

AGP      = $50                  ; dp: a block of text
AGS      = $54                  ; the paragraphs' table
RDP      = $58                  ; the same for a file that is read: Teach's
RDS      = $5C                  ; styles, AppleWorks GS's paragraphs

* a style bit: X the bits, C set: on, clear: off
styset   txa
         bcc :off
         ora cvsty
         sta cvsty
         rts
:off     eor #$FFFF
         and cvsty
         sta cvsty
         rts
* a toggle: X the bits
stytog   txa
         eor cvsty
         sta cvsty
         rts

* ---------------- RTF, reading ----------------
rtstart  stz rtdep
         stz rtskip
         stz rtsty
         stz rtback
         stz rteat
         lda #1
         sta rtuc
         lda #2                 ; \'hh: Windows, if nothing else is said
         sta cvcs
         rts
* a byte, with one that was put back; C set: the end
rtb      lda rtback
         beq :g
         stz rtback
         lda rtbk
         clc
         rts
:g       jmp cvget
rtfget   jsr rtb
         bcc *+3
         rts
         cmp #$5C
         bne *+5
         jmp :ctl
         cmp #$7B
         beq :open
         cmp #$7D
         beq :close
         cmp #9
         beq :tab
         cmp #$20
         bcc rtfget             ; the file's own line ends say nothing
:char    ldx rteat              ; what stands for a \u character
         beq :c1
         dec rteat
         bra rtfget
:c1      ldx rtskip
         bne rtfget
         jsr tbchr
:out     tax
         lda rtsty
         sta cvsty
         txa
         clc
         rts
:tab     ldx rtskip
         bne rtfget
         bra :out
:open    stz rteat
         lda rtdep              ; keep the group's state (64 deep; the
         cmp #64                ; deeper ones are only counted)
         bcs :op1
         asl
         tax
         lda rtsty
         sta rtstk1,x
         lda rtskip
         sta rtstk2,x
         lda rtuc
         sta rtstk3,x
:op1     inc rtdep
         brl rtfget
:close   stz rteat
         lda rtdep
         beq :cl1
         dec
         sta rtdep
         cmp #64
         bcs :cl1
         asl
         tax
         lda rtstk1,x
         sta rtsty
         lda rtstk2,x
         sta rtskip
         lda rtstk3,x
         sta rtuc
:cl1     brl rtfget

:ctl     jsr rtb                ; \ and...
         bcc *+3
         rts
         cmp #$27               ; \'hh
         beq :hex
         cmp #'~'
         bne :k1
         lda #' '
         brl :char
:k1      cmp #'_'
         bne :k2
         lda #'-'
         brl :char
:k2      cmp #'*'               ; a destination that may be ignored
         bne :k3
         lda #1
         sta rtskip
         brl rtfget
:k3      cmp #13
         beq :kr
         cmp #10
         bne :k4
:kr      lda #13
         ldx rtskip
         bne *+5
         jmp :out
         brl rtfget
:k4      jsr rtal
         bcs :word
         cmp #$5C
         beq :kc
         cmp #$7B
         beq :kc
         cmp #$7D
         beq :kc
         brl rtfget             ; (\- and others)
:kc      brl :char
:hex     jsr :hd
         bcs :end
         asl
         asl
         asl
         asl
         sta rtn
         jsr :hd
         bcs :end
         ora rtn
         cmp #$20
         bcs :hx1
         brl rtfget
:hx1     brl :char
:end     sec
         rts
:hd      jsr rtb                ; a hex digit
         bcs :hr
         cmp #'a'
         bcc :h1
         sbc #$20
:h1      sec
         sbc #'0'
         cmp #10
         bcc :hr
         sbc #7
         and #$000F
         clc
:hr      rts

* a control word: letters, a number, a space that belongs to it
:word    ldx #0
:w       cpx #18
         bcs :w1
         sep #$20
         sta rtw,x
         rep #$20
         inx
:w1      phx
         jsr rtb
         plx
         bcs :end
         jsr rtal
         bcs :w
         sep #$20
         stz rtw,x
         rep #$20
         stz rtn
         stz rthas
         stz rtneg
         cmp #'-'
         bne :n
         inc rtneg
         jsr rtb
         bcs :end
:n       cmp #'0'
         bcc :nd
         cmp #'9'+1
         bcs :nd
         sec
         sbc #'0'
         pha
         lda rtn
         asl
         asl
         adc rtn
         asl
         sta rtn
         pla
         clc
         adc rtn
         sta rtn
         inc rthas
         jsr rtb
         bcc *+5
         jmp :end
         bra :n
:nd      cmp #' '
         beq :nx
         sta rtbk
         inc rtback
:nx      lda rtneg
         beq :find
         lda #0
         sec
         sbc rtn
         sta rtn
:find    ldy #0                 ; in the table: action, argument, word
:f       lda rtwords,y
         and #$00FF
         beq :none
         sta rtact
         lda rtwords+1,y
         and #$00FF
         sta rtarg
         iny
         iny
         ldx #0
:f1      lda rtwords,y
         and #$00FF
         sta rtc
         lda rtw,x
         and #$00FF
         cmp rtc
         bne :fn
         cmp #0
         beq :do
         inx
         iny
         bra :f1
:fn      lda rtwords,y          ; to the next word
         iny
         and #$00FF
         bne :fn
         bra :f
:none    brl rtfget
:do      lda rtact
         asl
         tax
         jmp (:acts,x)
:acts    dw 0,:a1,:a2,:a3,:a4,:a5,:a6,:a7,:a8,:a9,:a10
:a1      lda rtarg              ; 1: a character (the IIgs's)
         cmp #$80               ; (as a Return is: not one that \u eats)
         bcs :a1c
         cmp #' '
         beq :a1c
         ldx rtskip
         bne :none
         brl :out
:a1c     ldx rteat
         beq :a1d
         dec rteat
         bra :none
:a1d     ldx rtskip
         bne :none
         brl :out
:a2      ldx rtarg              ; 2: a style; 0 after it: off
         lda rthas
         beq :on
         lda rtn
         bne :on
         txa
         eor #$FFFF
         and rtsty
         sta rtsty
         bra :none
:on      txa
         ora rtsty
         sta rtsty
         bra :none
:a3      lda rtarg              ; 3: styles off
         eor #$FFFF
         and rtsty
         sta rtsty
         bra :none
:a4      lda #1                 ; 4: not text
         sta rtskip
         bra :none
:a5      lda rtarg              ; 5: the character set
         sta cvcs
         brl :none
:a6      lda rtn                ; 6: \ansicpg
         ldx #0
         cmp #850
         beq :cs
         inx
         cmp #437
         beq :cs
         bra :none2
:cs      stx cvcs
:none2   brl rtfget
:a7      lda rtn                ; 7: \uc
         sta rtuc
         bra :none2
:a8      lda rtskip             ; 8: \u: Unicode, then \uc others for it
         bne :none2
         lda rtuc
         sta rteat
         lda rtn
         cmp #$80
         bcs :u1
         brl :out
:u1      ldx #0
:u       lda cvuni,x
         beq :u0
         cmp rtn
         beq :uf
         inx
         inx
         inx
         bra :u
:u0      lda rtn                ; Latin 1: as Windows's
         cmp #$A0
         bcc :uq
         cmp #$100
         bcs :uq
         tax
         lda cvtin+256-$80,x
         and #$00FF
         bne :uo
:uq      lda rtn                ; (accents that go on the letter before)
         cmp #$0300
         bcc :uq1
         cmp #$0370
         bcc :none2
:uq1     inc cvloss
         lda #'?'
         bra :uo
:uf      lda cvuni+2,x
         and #$00FF
:uo      brl :out
:a9      lda rtn                ; 9: \bin: bytes to pass over
:b       beq :none2
         pha
         jsr cvget
         pla
         bcs :a10
         dec
         bra :b
:a10     sec
         rts
rtal     cmp #'A'               ; C set: a letter
         bcc :r
         cmp #'Z'+1
         bcc :y
         cmp #'a'
         bcc :r
         cmp #'z'+1
         bcs :n
:y       sec
         rts
:n       clc
:r       rts
rtwords  dfb 1,13
         asc 'par',00
         dfb 1,13
         asc 'line',00
         dfb 1,13
         asc 'row',00
         dfb 1,13
         asc 'sect',00
         dfb 1,12
         asc 'page',00
         dfb 1,9
         asc 'tab',00
         dfb 1,9
         asc 'cell',00
         dfb 1,$D1
         asc 'emdash',00
         dfb 1,$D0
         asc 'endash',00
         dfb 1,$D4
         asc 'lquote',00
         dfb 1,$D5
         asc 'rquote',00
         dfb 1,$D2
         asc 'ldblquote',00
         dfb 1,$D3
         asc 'rdblquote',00
         dfb 1,$A5
         asc 'bullet',00
         dfb 1,' '
         asc 'emspace',00
         dfb 1,' '
         asc 'enspace',00
         dfb 2,1
         asc 'b',00
         dfb 2,2
         asc 'i',00
         dfb 2,4
         asc 'ul',00
         dfb 2,4
         asc 'uld',00
         dfb 2,4
         asc 'uldb',00
         dfb 2,4
         asc 'ulw',00
         dfb 2,4
         asc 'ulth',00
         dfb 3,4
         asc 'ulnone',00
         dfb 2,$40
         asc 'super',00
         dfb 2,$80
         asc 'sub',00
         dfb 2,$40
         asc 'up',00
         dfb 2,$80
         asc 'dn',00
         dfb 3,$C0
         asc 'nosupersub',00
         dfb 3,$C7
         asc 'plain',00
         dfb 5,2
         asc 'ansi',00
         dfb 5,3
         asc 'mac',00
         dfb 5,1
         asc 'pc',00
         dfb 5,0
         asc 'pca',00
         dfb 6,0
         asc 'ansicpg',00
         dfb 7,0
         asc 'uc',00
         dfb 8,0
         asc 'u',00
         dfb 9,0
         asc 'bin',00
         dfb 4,0
         asc 'fonttbl',00
         dfb 4,0
         asc 'colortbl',00
         dfb 4,0
         asc 'stylesheet',00
         dfb 4,0
         asc 'info',00
         dfb 4,0
         asc 'pict',00
         dfb 4,0
         asc 'object',00
         dfb 4,0
         asc 'header',00
         dfb 4,0
         asc 'headerl',00
         dfb 4,0
         asc 'headerr',00
         dfb 4,0
         asc 'headerf',00
         dfb 4,0
         asc 'footer',00
         dfb 4,0
         asc 'footerl',00
         dfb 4,0
         asc 'footerr',00
         dfb 4,0
         asc 'footerf',00
         dfb 4,0
         asc 'footnote',00
         dfb 4,0
         asc 'annotation',00
         dfb 4,0
         asc 'fldinst',00
         dfb 4,0
         asc 'xe',00
         dfb 4,0
         asc 'tc',00
         dfb 4,0
         asc 'template',00
         dfb 4,0
         asc 'filetbl',00
         dfb 4,0
         asc 'revtbl',00
         dfb 4,0
         asc 'listtable',00
         dfb 4,0
         asc 'nonshppict',00
         dfb 0

* ---------------- RTF, writing ----------------
rtfhead  ldx #rtfh
         jsr rtstr
         ldx #rtff0             ; Helvetica 12, or Courier 10 for columns
         lda cvpar
         bne rtstr
         ldx #rtff1
rtstr    lda: 0,x               ; the C string at X
         and #$00FF
         beq :r
         phx
         jsr cvput
         plx
         inx
         bra rtstr
:r       rts
rtfend   ldx #rtft
         bra rtstr
rtfput   cmp #13
         bne :1
         ldx #rtfpar
         bra rtstr
:1       cmp #9
         bne :2
         ldx #rtftab
         bra rtstr
:2       cmp #12
         bne :3
         ldx #rtfpag
         bra rtstr
:3       cmp #$5C
         beq :esc
         cmp #$7B
         beq :esc
         cmp #$7D
         beq :esc
         cmp #$80
         bcc :p
         tax
         lda cvtout+256-$80,x   ; Windows's characters
         and #$00FF
         beq :q
         cmp #$80
         bcc :p
         pha
         lda #$5C
         jsr cvput
         lda #$27
         jsr cvput
         lda 1,s
         lsr
         lsr
         lsr
         lsr
         jsr :hd
         pla
         and #$000F
:hd      cmp #10
         bcc :h
         adc #'a'-'0'-11
:h       clc
         adc #'0'
:p       jmp cvput
:q       inc cvloss
         lda #'?'
         bra :p
:esc     pha
         lda #$5C
         jsr cvput
         pla
         bra :p
rtfh     asc '{\rtf1\ansi\ansicpg1252\deff0{\fonttbl{\f0\fswiss Helvetica;}'
         asc '{\f1\fmodern Courier New;}}',0D0A00
rtft     asc '}',0D0A00
rtfpar   asc '\par',0D0A00
rtftab   asc '\tab ',00
rtfpag   asc '\page',0D0A00
rtff0    asc '\f0\fs24 ',00
rtff1    asc '\f1\fs20 ',00

* ---------------- a change of style, on the way out ----------------
* cvsty is the style of the next character, cvosty the one that is on
cvstch   lda cvto
         bne *+5
         jmp terun
         cmp #2
         bne *+5
         jmp awstch
         cmp #10
         beq :rtf
         cmp #11
         bne *+5
         jmp agstch
         cmp #12
         bcc :r
         jmp wpstch
:r       rts
:rtf     ldx #0                 ; each bit that changes: its word
:l       lda rtsts,x
         beq :r
         sta cvsb
         and cvsty
         sta cvsn
         lda cvosty
         and cvsb
         cmp cvsn
         beq :n
         phx
         lda cvsn
         bne :on
         lda rtsts+4,x
         bra :w
:on      lda rtsts+2,x
:w       tax
         jsr rtstr
         plx
:n       txa
         clc
         adc #6
         tax
         bra :l
rtsts    dw $C0,rs_ss,rs_ss0    ; (off before on: super after sub)
         dw 1,rs_b,rs_b0
         dw 2,rs_i,rs_i0
         dw 4,rs_u,rs_u0
         dw $40,rs_sup,rs_no
         dw $80,rs_sub,rs_no
         dw 0
rs_ss    dfb 0
rs_ss0   asc '\nosupersub ',00
rs_no    dfb 0
rs_b     asc '\b ',00
rs_b0    asc '\b0 ',00
rs_i     asc '\i ',00
rs_i0    asc '\i0 ',00
rs_u     asc '\ul ',00
rs_u0    asc '\ulnone ',00
rs_sup   asc '\super ',00
rs_sub   asc '\sub ',00

* ---- AppleWorks: codes in the text; they end at a Return ----
awstch   lda cvpch              ; an apostrophe that is waiting goes first
         sta awch
         jsr awflac
         ldx #0
:l       lda awsts,x            ; what goes off
         beq :on
         and cvosty
         beq :n
         lda awsts,x
         and cvsty
         bne :n
         lda awsts+4,x
         phx
         jsr awadd
         plx
:n       txa
         clc
         adc #6
         tax
         bra :l
:on      ldx #0
:o       lda awsts,x            ; what goes on
         beq :r
         and cvsty
         beq :on1
         lda awsts,x
         and cvosty
         bne :on1
         lda awsts+2,x
         phx
         jsr awadd
         plx
:on1     txa
         clc
         adc #6
         tax
         bra :o
:r       rts
awsts    dw 1,1,2
         dw 4,7,8
         dw $40,3,4
         dw $80,5,6
         dw 0
* at a Return: all off
awclose  ldx #0
:l       lda awsts,x
         beq :r
         and cvosty
         beq :n
         lda awsts+4,x
         phx
         jsr awadd
         plx
:n       txa
         clc
         adc #6
         tax
         bra :l
:r       stz cvosty
         rts

* ---------------- Teach: the runs ----------------
* Each: where it starts in the text (long), its style. In the free memory.
terun    lda tern
         cmp #8191
         bcs :r
         asl
         asl
         asl
         tay
         lda cvop
         clc
         adc cvtot
         sta [AGS],y
         iny
         iny
         lda cvtot+2
         adc #0
         sta [AGS],y
         iny
         iny
         lda cvsty
         and #7
         sta [AGS],y
         inc tern
:r       rts
* memory for them; the first run
testart  stz tern
         lda #0
         jsr stget
         bcs :r
         lda STN
         sta AGS
         lda STN+2
         sta AGS+2
         lda cvsty
         pha
         stz cvsty
         jsr terun
         pla
         sta cvsty
         clc
:r       rts
* the resource fork, when the text is complete (cvtot long)
teend    lda tern               ; the end of the last run
         asl
         asl
         asl
         tay
         lda cvtot
         sta [AGS],y
         iny
         iny
         lda cvtot+2
         sta [AGS],y
         ldx #$0016             ; Courier 10: the columns stay straight
         ldy #$0A00
         lda cvpar
         beq :f
         ldx #3                 ; paragraphs: Geneva 12 (Shaston has no room
         ldy #$0C00             ; for an underline)
:f       stx ten
         sty tew
         ldx #0
:s       lda ten
         sta cvrf+CVRFNT,x
         lda cvrf+CVRFNT+2,x
         and #$00FF
         ora tew
         sta cvrf+CVRFNT+2,x
         txa
         clc
         adc #12
         tax
         cpx #96
         bcc :s
         stz ten                ; how many runs are not empty
         jsr :runs
         lda ten
         sta cvrf+CVRNUM
         asl
         asl
         asl
         sta tew
         clc
         adc #CVRLEN
         sta cvrf+CVRSIZ
         lda #cvrfe-cvrf
         clc
         adc tew
         sta cvrf+CVRFRE
         eor #$FFFF
         sta cvrf+CVRFRE+4
         stz cvop               ; to the other fork
         ldx #0
:h       lda cvrf,x
         phx
         jsr cvput
         plx
         inx
         cpx #cvrfe-cvrf
         bcc :h
         inc tewr
         jsr :runs
         stz tewr
         jmp cvflush
:runs    stz tei
:r       lda tei
         cmp tern
         bcs :rd
         asl
         asl
         asl
         tay
         iny
         iny
         iny
         iny
         lda [AGS],y            ; its style: 12 bytes each
         sta cvsb
         iny
         iny
         iny
         iny
         tya                    ; the next one's start - its own
         tax
         lda [AGS],y
         sec
         dey
         dey
         dey
         dey
         dey
         dey
         dey
         dey
         sbc [AGS],y
         sta tel
         php
         txa
         tay
         iny
         iny
         plp
         lda [AGS],y
         dey
         dey
         dey
         dey
         dey
         dey
         dey
         dey
         sbc [AGS],y
         sta tel+2
         ora tel
         beq :rn
         inc ten
         lda tewr
         beq :rn
         lda tel
         jsr :word
         lda tel+2
         jsr :word
         lda cvsb
         asl
         clc
         adc cvsb
         asl
         asl
         jsr :word
         lda #0
         jsr :word
:rn      inc tei
         bra :r
:rd      rts
:word    pha
         jsr cvput
         pla
         xba
         jmp cvput

* the runs of a Teach document that is read: its resource fork in memory
* (up to 32 KB; if it is not as it should be: no styles)
terd     stz terl
         stz terl+2
         stz tenr
         lda sfgood+2
         cmp #$0050
         bne :r
         lda sfgood+4
         cmp #$5445
         bne :r
         lda #cvsrc
         sta tero+4
         lda pbank
         sta tero+6
         GSOS $2010;tero
         bcs :r
         lda #$8000
         jsr stget
         bcs :c
         lda STN
         sta RDP
         sta terr+4
         lda STN+2
         sta RDP+2
         sta terr+6
         lda tero+2
         sta terr+2
         GSOS $2012;terr
         bcs :c
         lda terr+12
         cmp #$8000
         bcs :c
         jsr :find
:c       lda tero+2
         sta terc+2
         GSOS $2014;terc
         stz cverr              ; (no memory: no styles, that is all)
:r       rts
:find    ldy #4                 ; the map
         lda [RDP],y
         sta tem
         clc
         adc #14
         tay
         lda [RDP],y            ; its index
         clc
         adc tem
         sta tei
         lda tem
         clc
         adc #24
         tay
         lda [RDP],y            ; how many
         sta ten
:i       lda ten
         beq :f0
         ldy tei
         lda [RDP],y
         cmp #$8012
         bne :in
         iny
         iny
         lda [RDP],y
         cmp #1
         beq :is
:in      lda tei
         clc
         adc #20
         sta tei
         dec ten
         bra :i
:f0      rts
:is      lda tei                ; its data: version, rulers, styles, runs
         clc
         adc #6
         tay
         lda [RDP],y
         clc
         adc #2
         tay
         lda [RDP],y
         sta cvsb
         tya
         clc
         adc #4
         adc cvsb
         tay
         lda [RDP],y
         sta cvsb
         tya
         clc
         adc #4
         sta test               ; the styles
         adc cvsb
         tay
         lda [RDP],y
         sta tenr
         tya
         clc
         adc #4
         sta teip               ; the runs
         rts
* the style of the next character (for each one that is read)
ternext  lda terl
         ora terl+2
         bne :in
:nx      lda tenr
         bne :g
         rts
:g       dec tenr
         ldy teip
         lda [RDP],y
         sta terl
         iny
         iny
         lda [RDP],y
         sta terl+2
         iny
         iny
         lda [RDP],y
         clc
         adc test
         adc #2
         sta cvsb
         tya
         clc
         adc #4
         sta teip
         ldy cvsb
         lda [RDP],y
         and #7
         sta cvsty
         bra ternext
:in      lda terl
         bne :d
         dec terl+2
:d       dec terl
         rts

* ---------------- WordPerfect 5.0 and 5.1 ----------------
* The document begins where the long at +4 says
wp5head  ldx #0
:h       phx
         jsr cvget
         plx
         bcs :r
         sep #$20
         sta dbh,x
         rep #$20
         inx
         cpx #16
         bcc :h
         lda dbh+4
         sec
         sbc #16
         sta dbh+4
         lda dbh+6
         sbc #0
         sta dbh+6
         bcc :r
:s       lda dbh+4
         ora dbh+6
         beq :r
         lda dbh+4
         bne :s1
         dec dbh+6
:s1      dec dbh+4
         jsr cvget
         bcc :s
:r       rts
wp5get   jsr cvget
         bcc *+3
         rts
         cmp #$20
         bcs :1
         cmp #$0A               ; a hard return
         beq :ret
         cmp #$0D               ; soft: a space
         beq :sp
         cmp #$0B
         beq :sp
         cmp #$0C
         beq :ok
         cmp #9
         beq :ok
         bra wp5get
:1       cmp #$7F
         bcc :ok
         cmp #$C0
         bcs :fn
         ldx #wp5one            ; functions of one byte
         jsr wpone
         bcc :ok
         bra wp5get
:ret     lda #13
:ok      clc
         rts
:sp      lda #' '
         clc
         rts
:fn      cmp #$D0
         bcc *+5
         jmp :var
         sta wpc                ; of a fixed length
         tax
         lda wp5len-$C0,x
         and #$00FF
         dec
         sta wpn
         jsr cvget
         bcs :r
         sta wpa
         dec wpn
         jsr cvget
         bcs :r
         sta wpb
         dec wpn
:f1      lda wpn
         beq :f2
         dec wpn
         jsr cvget
         bcc :f1
         rts
:f2      lda wpc
         cmp #$C3
         beq :on
         cmp #$C4
         beq :off
         cmp #$C2               ; an indent
         beq :tab
         cmp #$C1
         beq :t
         cmp #$C0
         beq :ext
:l       brl wp5get
:t       lda wpa                ; tabs; to centre or to the right margin: no
         and #$00F8
         cmp #$0060
         beq :l
         cmp #$00C0
         beq :l
         cmp #$00E0
         beq :l
:tab     lda #9
         clc
         rts
:on      jsr :att
         sec
         jsr styset
         bra :l
:off     jsr :att
         clc
         jsr styset
         bra :l
:att     lda wpa
         and #$000F
         tay
         lda wp5att,y
         and #$00FF
         tax
         rts
:r       rts
:ext     lda wpb                ; a character of another set
         ldx wpa
         cmp #0
         beq :e0
         cmp #1
         beq :e1
         cmp #3
         beq :e3
         cmp #4
         beq :e4
:eq      inc cvloss
         lda #'?'
         clc
         rts
:e0      txa
         cmp #$20
         bcc :eq
         clc
         rts
:e1      cpx #CVWP1
         bcs :eq
         lda cvwp1,x
         bra :eo
:e3      cpx #CVWP3
         bcs :eq
         lda cvwp3,x
         bra :eo
:e4      cpx #CVWP4
         bcs :eq
         lda cvwp4,x
:eo      and #$00FF
         beq :eq
         clc
         rts
:var     sta wpc                ; of any length: a kind, a count
         jsr cvget
         bcs :r
         sta wpa
         jsr cvget
         bcs :r
         sta wpn
         jsr cvget
         bcs :r
         xba
         ora wpn
         sta wpn
:v       lda wpn
         beq :vd
         dec wpn
         jsr cvget
         bcc :v
         rts
:vd      lda wpc                ; a table: the next cell, the next row
         cmp #$DC
         bne :l2
         lda wpa
         bne *+5
         jmp :tab
         cmp #1
         beq :rt
:l2      brl wp5get
:rt      lda #13
         clc
         rts
wp5len   dfb 4,9,11,3,3,5,6,7,4,5,6,6,8,10,10,12
wp5att   dfb 0,0,0,0,0,$40,$80,0,2,0,0,4,1,0,4,0
* the one-byte function A in the table at X (code, character): C clear: the
* character (0: nothing to do, C set)
wpone    sta wpc
:l       lda: 0,x
         and #$00FF
         beq :no
         cmp wpc
         beq :y
         inx
         inx
         bra :l
:y       lda: 1,x
         and #$00FF
         clc
         rts
:no      sec
         rts
wp5one   dfb $8C,13,$90,13,$99,13,$93,' ',$94,' ',$95,' '
         dfb $A0,' ',$A9,'-',$AA,'-',$AB,'-',0,0

* ---------------- WordPerfect 4.x, and the IIgs's ----------------
* a superscript or subscript is a code before each character: wpnext waits
* for the character, wponce is its style, off again at the next
wp4get   lda wponce
         beq :g
         eor #$FFFF
         and cvsty
         sta cvsty
         stz wponce
:g       jsr wp4raw
         bcs :r
         pha
         lda wpnext
         beq :p
         sta wponce
         stz wpnext
         ora cvsty
         sta cvsty
:p       pla
         clc
:r       rts
wp4raw   jsr cvget
         bcc *+3
         rts
         cmp #$20
         bcs :1
         cmp #$0A
         beq :ret
         cmp #$0D
         beq :sp
         cmp #$0B
         beq :sp
         cmp #$0C
         beq :ok
         cmp #9
         beq :ok
         bra wp4raw
:1       cmp #$7F
         bcc :ok
         cmp #$C0
         bcs :fn
         cmp #$BC
         beq :up
         cmp #$BD
         beq :dn
         ldx #wp4one
         jsr wpone
         bcc :ok
         ldx #0                 ; styles
:s       lda wp4sty,x
         and #$00FF
         beq wp4raw
         cmp wpc
         beq :st
         inx
         inx
         inx
         bra :s
:st      lda wp4sty+1,x         ; on or off, the bits
         pha
         xba
         and #$00FF
         tax
         pla
         lsr
         jsr styset
         bra wp4raw
:up      lda #$40
         bra :ud
:dn      lda #$80
:ud      sta wpnext
         brl wp4raw
:ret     lda #13
:ok      clc
         rts
:sp      lda #' '
         clc
         rts
:fn      sta wpc
         cmp #$F5
         bcs :l
         tax
         lda wp4len-$C0,x
         and #$00FF
         beq :var
         dec
         sta wpn
         jsr cvget
         bcs :r
         sta wpa
         dec wpn
:f       lda wpn
         beq :fd
         dec wpn
         jsr cvget
         bcc :f
:r       rts
:fd      lda wpc
         cmp #$E1               ; a character of the PC's set
         beq :ext
         cmp #$CC               ; an indent
         beq :tab
         cmp #$E0
         beq :tab
:l       brl wp4raw
:tab     lda #9
         clc
         rts
:var     jsr cvget              ; up to the same code
         bcs :r
         cmp wpc
         bne :var
         bra :l
:ext     lda #1
         sta cvcs
         lda wpa
         jsr tbchr
         clc
         rts
wp4one   dfb $8C,13,$A0,' ',$A9,'-',$AA,'-',$AB,'-',0,0
wp4sty   dfb $94,1,4,$95,0,4,$9D,1,1,$9C,0,1,$B2,1,2,$B3,0,2,0
wp4len   dfb 6,4,3,5,5,6,4,6,8,42,3,6,4,3,4,3
         dfb 6,0,0,4,4,4,6,0,4,4,4,4,0,24,4,0
         dfb 4,3,0,150,6,23,11,3,3,0,0,0,4,0,44,18
         dfb 6,106,0,100,4
* is the text in the buffer WordPerfect 4's? Its codes over $BF are closed
* by themselves, lines do not end in CR LF, and there is one of these codes
* or bold on and off. C set: yes
wp4is    stz wpn
         stz wpa
         ldx #0
:l       cpx cvil
         bcs :end
         lda cfbuf,x
         and #$00FF
         inx
         cmp #13
         bne :1
         lda cfbuf,x
         and #$00FF
         cmp #10
         beq :no
         bra :l
:1       cmp #$9D
         bne :2
         sta wpa
         bra :l
:2       cmp #$9C
         bne :3
         lda wpa
         beq :l
         inc wpn
         bra :l
:3       cmp #$C0
         bcc :l
         cmp #$F5
         bcs :no
         sta wpc
         tay
         lda wp4len-$C0,y
         and #$00FF
         beq :v
         dec
         dec
         stx wpb                ; where it must close
         clc
         adc wpb
         tax
         cpx cvil
         bcs :end
         lda cfbuf,x
         and #$00FF
         inx
         cmp wpc
         bne :no
         inc wpn
         bra :l
:v       cpx cvil
         bcs :end
         lda cfbuf,x
         and #$00FF
         inx
         cmp wpc
         bne :v
         inc wpn
         brl :l
:end     lda wpn
         beq :no
         sec
         rts
:no      clc
         rts

* ---- WordPerfect, writing ----
* The lines are broken as WordPerfect does, at 65 columns, with a soft
* return in place of a space: a word is kept until it is complete. The
* IIgs's has no accents (they are apostrophes); 4.2 has the PC's characters.
wpstart  stz wpcol
         stz wpwl
         stz wpwv
         stz wppen
         rts
wpend    lda #' '
         sta awch
         jsr awflac
         jmp wpflush
wpput    sta awch
         jsr awflac             ; (an apostrophe that waits for this one)
         lda awch
         cmp #13
         bne :1
         jsr wpflush
         jsr wpsps
         stz wpcol
         lda #$0A
         jmp cvput
:1       cmp #12
         bne :2
         jsr wpflush
         jsr wpsps
         stz wpcol
         lda #$0C
         jmp cvput
:2       cmp #9
         bne :3
         jsr wpflush
         jsr wpsps
         lda wpcol
:t       cmp #5                 ; the next of the tabs, every 5
         bcc :t1
         sbc #5
         bra :t
:t1      sta wpc
         lda wpcol
         clc
         adc #5
         sec
         sbc wpc
         sta wpcol
         lda #9
         jmp cvput
:3       cmp #$80
         bcc wpch
         ldx cvto
         cpx #13
         beq :pc
         tax                    ; ASCII, an apostrophe to come
         cmp #$C9
         beq :dots
         lda cvasc-$80,x
         and #$00FF
         beq :q
         cmp #$80
         bcc wpch
         inc awacc
         and #$007F
         bra wpch
:dots    lda #'.'
         jsr wpch
         lda #'.'
         jsr wpch
         lda #'.'
         bra wpch
:q       inc cvloss
         lda #'?'
         bra wpch
:pc      tax
         cmp #$C9
         beq :dots
         lda cvtout+128-$80,x
         and #$00FF
         beq :q
         cmp #$80
         bcc wpch
         pha                    ; $E1, the character, $E1
         jsr wpraise
         lda #$E1
         jsr wpcode
         pla
         jsr wpcode
         lda #$E1
         jsr wpcode
         inc wpwv
         rts
* the code for this one character: superscript, subscript
wpraise  lda cvosty
         and #$C0
         beq :r
         cmp #$80
         beq :d
         lda #$BC
         bra wpcode
:d       lda #$BD
         bra wpcode
:r       rts
* a plain character; a code, which takes no room on the line
wpch     cmp #' '
         beq wpspc
         pha
         jsr wpraise
         pla
         inc wpwv
wpcode   ldx wpwl
         sep #$20
         sta wpw,x
         rep #$20
         inx
         stx wpwl
         cpx #240
         bcs wpflush
         rts
wpspc    jsr wpflush
         inc wppen
         rts
wpflush  lda wpwl               ; the word, after its spaces
         beq :r
         lda wppen
         beq :w
         clc
         adc wpcol
         adc wpwv
         cmp #65
         bcc :s
         dec wppen              ; too long: a soft return for one of them
         jsr wpsps
         stz wpcol
         lda #$0D
         jsr cvput
         bra :w
:s       jsr wpsps
:w       lda wpwv
         clc
         adc wpcol
         sta wpcol
         ldx #0
:l       lda wpw,x
         phx
         jsr cvput
         plx
         inx
         cpx wpwl
         bcc :l
         stz wpwl
         stz wpwv
:r       rts
wpsps    lda wppen              ; the spaces that wait
         beq :r
         dec wppen
         inc wpcol
         lda #' '
         jsr cvput
         bra wpsps
:r       rts
wpstch   lda cvpch
         sta awch
         jsr awflac
         ldx #0
:l       lda wpsts,x
         beq :r
         sta cvsb
         and cvsty
         sta cvsn
         lda cvosty
         and cvsb
         cmp cvsn
         beq :n
         lda cvsb
         cmp #2                 ; the IIgs's has no italic
         bne :i
         lda cvto
         cmp #13
         bne :n
:i       phx
         lda cvsn
         bne :on
         lda wpsts+4,x
         bra :w
:on      lda wpsts+2,x
:w       jsr wpcode
         plx
:n       txa
         clc
         adc #6
         tax
         bra :l
:r       rts
wpsts    dw 1,$9D,$9C
         dw 4,$94,$95
         dw 2,$B2,$B3
         dw 0

* ---------------- AppleWorks GS, writing ----------------
* The table of the paragraphs comes before the text in the file: the text is
* kept in blocks of 32 KB in the free memory, and written at the end.
AGMAX    = 5400                 ; paragraphs (12 bytes each in 64 KB)
AGFULL   = 32700
agstart  stz agn
         stz agb
         stz agopen
         lda #0
         jsr stget
         bcc *+3
         rts
         lda STN
         sta AGS
         lda STN+2
         sta AGS+2
agblock  lda #$8000             ; a new block
         jsr stget
         bcs :r
         lda agb
         cmp #100
         bcs :big
         asl
         asl
         tax
         lda STN
         sta AGP
         sta agbp,x
         lda STN+2
         sta AGP+2
         sta agbp+2,x
         lda #4
         sta agu
         inc agb
         clc
         rts
:big     lda #$0201
         sta cverr
:r       rts
agadd    ldy agu                ; a byte into the block
         sep #$20
         sta [AGP],y
         rep #$20
         inc agu
         rts
* a paragraph begins: its font, style, size
agbegin  lda agu
         cmp #AGFULL-3000       ; room for one of a common length
         bcc :1
         jsr aguse
         jsr agblock
         bcs :r
:1       lda agu
         sta agst
         inc agopen
         ldx #22                ; Courier 10, or Geneva 12 for paragraphs
         ldy #10
         lda cvpar
         beq :f
         ldx #3
         ldy #12
:f       sty agsz
         txa
         jsr agadd
         lda #0
         jsr agadd
         lda cvsty
         and #$00C7
         jsr agadd
         lda agsz
         jsr agadd
         lda #0
         jsr agadd
         lda #0
         jsr agadd
         lda #0
         jsr agadd
         lda cvsty
         sta cvosty
         clc
:r       rts
* how much of the block is used, in its head
aguse    ldy #2
         lda agu
         sta [AGP],y
         sta [AGP]
         rts
agstch   lda agopen             ; the first character has it in the head
         beq :r
         lda #2
         jsr agadd
         lda cvsty
         and #$00C7
         jmp agadd
:r       rts
agput    cmp #13
         bne *+5
         jmp agret
         cmp #12
         beq :page
         pha
         lda agopen
         bne :o
         jsr agbegin
         bcs :e
:o       pla
         jsr agadd
         lda agu
         cmp #AGFULL
         bcs :full
         rts
:full    lda agst               ; the block is full: the paragraph goes to a
         cmp #4                 ; new one (if it is all there is: in two)
         beq agret
         sta agi
         lda agu
         sec
         sbc agst
         sta agat
         lda agst
         sta agu
         jsr aguse
         lda AGP
         sta agsrc
         lda AGP+2
         sta agsrc+2
         jsr agblock
         bcs :fr
         lda #4
         sta agst
         lda agsrc
         clc
         adc agi
         sta STQ
         lda agsrc+2
         sta STQ+2
         ldy #0
:mv      phy
         lda [STQ],y
         jsr agadd
         ply
         iny
         cpy agat
         bcc :mv
:fr      rts
:e       pla
         rts
:page    lda agopen
         beq :p1
         jsr agret
:p1      jsr agbegin
         lda #1                 ; the paragraph is a page break
         bra agret1
agret    lda agopen
         bne :1
         jsr agbegin
:1       lda #0
agret1   sta agat
         lda cverr
         bne :r
         lda #13
         jsr agadd
         stz agopen
         lda agn
         cmp #AGMAX
         bcc :ok
         lda #$FFFC             ; too many
         sta cverr
:r       rts
:ok      asl                    ; * 12
         clc
         adc agn
         asl
         asl
         tay
         lda agb
         dec
         sta [AGS],y            ; the block
         iny
         iny
         lda agst               ; where
         sta [AGS],y
         iny
         iny
         lda agat
         sta [AGS],y
         iny
         iny
         lda #0                 ; the ruler
         sta [AGS],y
         lda agu                ; how many lines, more or less
         sec
         sbc agst
         ldx #1
:l       cmp #80
         bcc :ld
         sbc #80
         inx
         bra :l
:ld      iny
         iny
         txa
         asl
         asl
         asl
         asl
         sta [AGS],y
         iny
         iny
         txa
         sta [AGS],y
         inc agn
         rts
agend    lda cverr
         bne :r0
         stz cvsty
         jsr agret              ; the paragraph that is always there
         jsr aguse
         lda cverr
         beq :go
:r0      rts
:go      lda agn
         sta cvagh+282+66+10
         sta cvagh+282+146+10
         ldx #0
:h       lda cvagh,x
         phx
         jsr cvput
         plx
         inx
         cpx #668
         bcc :h
         lda agn
         jsr :word
         stz agi                ; the table
:t       lda agi
         asl
         clc
         adc agi
         asl
         asl
         tay
         ldx #6
:t1      lda [AGS],y
         phx
         phy
         jsr :word
         ply
         plx
         iny
         iny
         dex
         bne :t1
         inc agi
         lda agi
         cmp agn
         bcc :t
         lda agn                ; the ruler
         sta cvagr
         ldx #0
:u       lda cvagr,x
         phx
         jsr cvput
         plx
         inx
         cpx #52
         bcc :u
         stz agi                ; the blocks
:b       lda agi
         asl
         asl
         tax
         lda agbp,x
         sta AGP
         lda agbp+2,x
         sta AGP+2
         lda [AGP]
         sta agu
         jsr :word              ; its length, as a long
         lda #0
         jsr :word
         ldy #0
:b1      lda [AGP],y
         phy
         jsr cvput
         ply
         iny
         cpy agu
         bcc :b1
         inc agi
         lda agi
         cmp agb
         bcc :b
         ldx #0                 ; no header, no footer
:f       lda cvagf,x
         phx
         jsr cvput
         plx
         inx
         cpx #cvagfe-cvagf
         bcc :f
         rts
:word    pha
         jsr cvput
         pla
         xba
         jmp cvput

* ---------------- AppleWorks GS, reading ----------------
aghead   lda #668               ; the header, the variables
         sta rdi
:h       jsr cvget
         bcs :bad
         dec rdi
         bne :h
         jsr :word
         bcs :bad
         sta rdn
         lda #0                 ; a byte for each paragraph: a page break?
         jsr stget
         bcs :e
         lda STN
         sta RDS
         lda STN+2
         sta RDS+2
         stz rdi
         stz rdsz               ; the last ruler
:p       lda rdi
         cmp rdn
         bcs :pd
         jsr :word
         jsr :word
         jsr :word
         bcs :bad
         ldy rdi
         sep #$20
         sta [RDS],y
         rep #$20
         tax                    ; (a page break has no ruler)
         jsr :word
         cpx #1
         beq :p1
         cmp rdsz
         bcc :p1
         sta rdsz
:p1      jsr :word
         jsr :word
         inc rdi
         bra :p
:pd      lda rdsz               ; the rulers, 52 bytes each
         inc
         sta rdsz
:r       ldx #52
:r1      phx
         jsr cvget
         plx
         bcs :bad
         dex
         bne :r1
         dec rdsz
         bne :r
         stz rdi
         stz rdu                ; bytes left in the block
         stz rdopen
         clc
         rts
:bad     lda #$FFFE
         sta cverr
:e       sec
         rts
:word    phx
         jsr cvget
         bcs :wx
         sta rdat
         jsr cvget
:wx      plx
         bcs :wr
         xba
         ora rdat
         clc
:wr      rts
agget    lda rdi
         cmp rdn
         bcc *+5
         jmp :end
         lda rdopen
         bne :in
         lda rdu
         bne :pa
         ldx #8                 ; a new block: long, size, used
:b       phx
         jsr cvget
         plx
         bcc *+5
         jmp :end
         cpx #4                 ; (the size of the block)
         bne :b1
         sta rdu
:b1      cpx #3
         bne :b2
         xba
         ora rdu
         sec
         sbc #4
         sta rdu
:b2      dex
         bne :b
         bra agget
:pa      ldx #7                 ; a paragraph: its first style
:p       phx
         jsr :byte
         plx
         bcs :end
         cpx #5
         bne :p1
         and #$00C7
         sta cvsty
:p1      dex
         bne :p
         inc rdopen
:in      jsr :byte
         bcs :end
         cmp #13
         beq :ret
         cmp #9
         beq :ok
         cmp #$20
         bcs :ok
         cmp #2
         beq :sty
         cmp #1
         beq :two
         cmp #3
         beq :one
         cmp #4
         beq :one
         bra :in                ; the page's number, the date, the time
:two     jsr :byte
:one     jsr :byte
         bcs :end
         bra :in
:sty     jsr :byte
         bcs :end
         and #$00C7
         sta cvsty
         bra :in
:ret     stz rdopen
         ldy rdi
         inc rdi
         lda [RDS],y
         and #$00FF
         cmp #1
         beq :pb
         lda rdi                ; the last Return is not the text's
         cmp rdn
         bcs :end
         lda #13
         bra :ok
:pb      lda #12
:ok      clc
         rts
:end     sec
         rts
:byte    dec rdu
         jmp cvget

* ---- data ----
cvsty    dw 0
cvosty   dw 0
cvpch    dw 0
cvsb     dw 0
cvsn     dw 0
rtdep    dw 0
rtskip   dw 0
rtsty    dw 0
rtuc     dw 0
rteat    dw 0
rtback   dw 0
rtbk     dw 0
rtn      dw 0
rthas    dw 0
rtneg    dw 0
rtact    dw 0
rtarg    dw 0
rtc      dw 0
rtw      ds 22
rtstk1   ds 128
rtstk2   ds 128
rtstk3   ds 128
tern     dw 0
ten      dw 0
tew      dw 0
tewr     dw 0
tei      dw 0
tem      dw 0
tel      adrl 0
terl     adrl 0
tenr     dw 0
test     dw 0
teip     dw 0
tero     dw 4
         dw 0
         adrl 0
         dw 1
         dw 1
terr     dw 4
         dw 0
         adrl 0
         adrl $8000
         adrl 0
terc     dw 1
         dw 0
wpc      dw 0
wpn      dw 0
wpnext   dw 0
wponce   dw 0
wpa      dw 0
wpb      dw 0
wpcol    dw 0
wppen    dw 0
wpwl     dw 0
wpwv     dw 0
wpw      ds 250
agn      dw 0
agb      dw 0
agu      dw 0
agst     dw 0
agat     dw 0
agsz     dw 0
agi      dw 0
agopen   dw 0
rdn      dw 0
rdi      dw 0
rdu      dw 0
rdat     dw 0
rdsz     dw 0
rdopen   dw 0
agbp     ds 400
agsrc    adrl 0
