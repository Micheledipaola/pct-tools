* GS Transporter Tools - Card > Settings...: GST.CONFIG in a window like a
* Control Panel: the GS Transporter icon on the left, the settings on the
* right (window and controls: rWindParam1 1 in res/gst.prez).
* Only the settings that were changed are rewritten: every other line of
* GST.CONFIG, comments too, stays as it was.

NK       = 13                   ; settings
SL       = 102                  ; a setting's text: length byte + 101
A_CFGERR = 14
A_NOTHD  = 17
A_NOFILE = 18

* The same code serves three windows: Settings (all but the last keyword,
* template 1), Exchange > Shared Folder... (the last one, template 3) and
* Exchange > 1.2 and 1.44 MB Images... (FLOPPYA and FLOPPYB, template 4).
sharewin lda #3
         ldx #NK*2-2
         ldy #NK*2
         bra setwin
hdwin    lda #4
         ldx #4
         ldy #8
         bra setwin
settings lda #1
         ldx #0
         ldy #NK*2-2
setwin   sta swtpl
         stx kmin
         sty kmax
         ldx #NK*2-2            ; nothing read yet: every text empty, so that
:z       ldy soff,x             ; Save sees changes only in this window's
         sep #$20
         lda #0
         sta sbase,y
         sta snew,y
         rep #$20
         dex
         dex
         bpl :z
         jsr cfgload            ; GST.CONFIG into cfbuf (cflen 0: none yet)
         pha
         pha
         pea 0                  ; the title: from the template
         pea 0
         pea 0                  ; refCon
         pea 0
         lda pbank              ; the content: our drawing routine
         pha
         pea setdraw
         pea 0                  ; the standard frame
         pea 0
         pea 2                  ; the template is a resource:
         pea 0                  ; rWindParam1 1, 3 or 4
         lda swtpl
         pha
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
         jsr setfill            ; GST.CONFIG into the controls
         lda #sbase             ; and back as text: what Save compares with
         jsr setread
         lda swtpl              ; the floppies: typing goes into A:, not
         cmp #4                 ; over the disk that is in B:
         bne :loop
         pha
         pha
         TOOL $2710             ; MakeNextCtlTarget
         pla
         pla
:loop    pha
         pha
         lda pbank
         pha
         pea taskrec
         pea 0                  ; no update, event or beep routines
         pea 0
         pea 0
         pea 0
         pea 0
         pea 0
         pea 0                  ; flags
         TOOL $640E             ; DoModalWindow: the control clicked
         pla
         sta hit
         pla
         lda hit
         cmp #1
         beq :save
         cmp #2
         beq :close
         cmp #20                ; the ... buttons, 20-24
         bcc :loop
         cmp #25
         bcs :loop
         jsr setpick
         bra :loop
:save    lda #snew
         jsr setread
         jsr hdcheck
         bcs :loop
         jsr setsave
         bcs :loop              ; not saved: the window stays
:close   lda swin+2
         pha
         lda swin
         pha
         TOOL $0B0E             ; CloseWindow
         rts

* hdcheck: in the 1.2 and 1.44 MB window (template 4), is each image that
* was changed there, and of one of these sizes? C set: no, after an alert
hdcheck  lda swtpl
         cmp #4
         beq :go
         clc
         rts
:go      ldx kmin
:k       stx sk
         lda soff,x
         clc
         adc #sbase
         tax
         ldy sk
         lda soff,y
         clc
         adc #snew
         sta sdst
         tay
         jsr peq
         bcc :n                 ; as it was (a 720K image too)
         ldx sdst
         lda: 0,x
         and #$00FF
         beq :n                 ; no disk
         sta gfpath
         sta cnt
         ldy #0
:c       lda: 1,x
         sep #$20
         sta gfpath+2,y
         sta sub0,y             ; (a C string for the alert)
         lda #0
         sta sub0+1,y
         rep #$20
         inx
         iny
         cpy cnt
         bcc :c
         lda #gfpath
         jsr dexist
         ldx #A_NOFILE
         bcs :bad
         ldx #A_NOTHD
         lda gfinfo+36          ; the length: $12C000 or $168000
         cmp #$C000
         bne :b
         lda gfinfo+38
         cmp #$0012
         beq :n
         bra :bad
:b       cmp #$8000
         bne :bad
         lda gfinfo+38
         cmp #$0016
         bne :bad
:n       ldx sk
         inx
         inx
         cpx kmax
         bcs *+5
         jmp :k
         clc
         rts
:bad     lda #sub0
         sta subs
         lda pbank
         sta subs+2
         inc nsubs
         txa
         jsr alerts
         sec
         rts

* the window's content: its controls, the big icon, the line between
setdraw  phb
         phk
         plb
         jsr frame
         plb
         rtl
* the frame of Settings and Card Info: controls, big icon, a line
frame    pha
         pha
         TOOL $1C04             ; GetPort
         TOOL $1010             ; DrawControls
         lda pbank
         pha
         pea seticon
         pea 0                  ; normal
         pea 10                 ; x, y
         pea 12
         TOOL $0B12             ; DrawIcon
         pea 126
         pea 4
         TOOL $3A04             ; MoveTo
         pea 126
         pea 166
         TOOL $3C04             ; LineTo
         rts

* a ... button (20-23): a file for the box beside it (10-13); 24: a folder
* for box 15, chosen by opening it and "saving" there: the last name goes
setpick  cmp #24
         bne :file
         lda #15
         sta sedit
         lda #$1006             ; "Open the folder to share, then Save"
         ldx #shname
         jsr putfile
         bcc *+3
         rts
         ldx pathbuf+2
         sep #$20
:b       dex
         bmi :bd
         lda pathbuf+4,x
         cmp #':'
         beq :bd
         cmp #'/'
         bne :b
:bd      rep #$20
         txa
         bpl :b1
         lda #0
:b1      sta pathbuf+2
         bra :have
:file    sec
         sbc #10
         sta sedit
         lda #$1004             ; "Choose the disk image:"
         jsr getfile
         bcs :r
:have    lda pathbuf+2          ; the path as GST.CONFIG has it: / and
         cmp #101               ; upper case, 100 characters at most
         bcc :n
         lda #100
:n       sta cnt
         ldx #0
         sep #$20
:l       cpx cnt
         bcs :d
         lda pathbuf+4,x
         jsr pchar
         sta tmps+1,x
         inx
         bra :l
:d       txa
         sta tmps
         rep #$20
         ldx sedit
         lda #tmps
         jsr setlet
:r       rts

* ---- the controls ----
* LineEdit text: control X, Pascal string at A
setlet   sta stp
         stx sid
         lda swin+2
         pha
         lda swin
         pha
         pea 0
         lda sid
         pha
         lda pbank
         pha
         lda stp
         pha
         TOOL $3A10             ; SetLETextByID
         rts
getlet   sta stp
         stx sid
         lda swin+2
         pha
         lda swin
         pha
         pea 0
         lda sid
         pha
         lda pbank
         pha
         lda stp
         pha
         TOOL $3B10             ; GetLETextByID
         rts
* the value of control X: set to A / get into A
setval   sta stp
         stx sid
         lda stp
         pha
         lda swin+2
         pha
         lda swin
         pha
         pea 0
         lda sid
         pha
         TOOL $3C10             ; SetCtlValueByID
         rts
getval   stx sid
         pha
         lda swin+2
         pha
         lda swin
         pha
         pea 0
         lda sid
         pha
         TOOL $3D10             ; GetCtlValueByID
         pla
         rts

* radio button A on, the others of its three (41-43, 44-46, 47-49) off
radio    sta rsel
         sec
         sbc #41
         ldx #41
:g       cmp #3
         bcc :d
         sbc #3
         inx
         inx
         inx
         bra :g
:d       stx rfirst
:l       lda #0
         cpx rsel
         bne :v
         inc a
:v       phx
         jsr setval
         plx
         inx
         txa
         sec
         sbc rfirst
         cmp #3
         bcc :l
         rts

* ---- GST.CONFIG -> the controls ----
setfill  ldy kmin
:k       sty sk
         jsr kwfind             ; setting sk/2 (or its default) in vbuf
         ldx sk
         jsr (sfill,x)
         ldy sk
         iny
         iny
         cpy kmax
         bcc :k
         rts
sfill    dw fpath,fpath,fpath,fpath,fems,feth,fspk,fcomp,fprn,fcom,fvid,fadl,fshare

fpath    lda sk                 ; DISK, DISK2, FLOPPYA, FLOPPYB: boxes 10-13
         lsr
         clc
         adc #10
         tax
         lda #vbuf
         jmp setlet
fems     ldx #w_off             ; EMS: pop-up 30, items $301-$308
         jsr vtok
         lda #$301
         bcc :s
         ldx #w_auto
         jsr vtok
         lda #$302
         bcc :s
         jsr vnum
         ldx #0
:t       cmp emskb,x
         beq :f
         inx
         inx
         cpx #12
         bcc :t
         lda #$302              ; another size: Auto (unless changed, the
         bra :s                 ; line stays as it is)
:f       txa
         lsr
         clc
         adc #$303
:s       ldx #30
         jmp setval
feth     lda vbuf               ; ETHER: pop-up 31, $311 off, $312-$318
         and #$00FF
         beq :off
         lda vbuf+1
         and #$00FF
         sec
         sbc #'1'
         cmp #7
         bcs :off
         inc a
         bra :s
:off     lda #0
:s       clc
         adc #$311
         ldx #31
         jmp setval
fspk     ldy #40                ; SPEAKER: check box 40
         bra fonoff
fadl     ldy #39                ; ADLIB: check box 39
fonoff   phy
         ldx #w_off
         jsr vtok
         lda #0
         bcc :s
         inc a
:s       plx
         jmp setval
* SHARE: "path X:": box 15, pop-up 33 ($331 = E: ... $336 = J:); "OFF path
* X:" keeps the folder but does not connect it: check box 34
fshare   lda #$331
         sta shl
         lda #1
         sta shon
         ldx #w_off
         jsr vtok
         bcs :on
         stz shon
         lda vbuf               ; without "OFF "
         and #$00FF
         sec
         sbc #4
         bcs :o1
         lda #0
:o1      sep #$20
         sta vbuf
         ldx #0
:o2      lda vbuf+5,x
         sta vbuf+1,x
         inx
         cpx #SL-6
         bcc :o2
         rep #$20
:on      ldx #34
         lda shon
         jsr setval
         lda vbuf
         and #$00FF
         cmp #4
         bcc :n
         tax                    ; does it end in " X:"?
         lda vbuf,x
         and #$00FF
         cmp #':'
         bne :n
         lda vbuf-2,x
         and #$00FF
         cmp #' '
         bne :n
         lda vbuf-1,x
         and #$00FF
         jsr upc
         sec
         sbc #'E'
         cmp #6
         bcs :c
         adc #$331
         sta shl
:c       dex                    ; the path without it
         dex
:t       dex
         beq :n1
         lda vbuf,x
         and #$00FF
         cmp #' '
         beq :t
:n1      sep #$20
         txa
         sta vbuf
         rep #$20
:n       ldx #15
         lda #vbuf
         jsr setlet
         lda shl
         ldx #33
         jmp setval
fcomp    ldx #w_off             ; COMPOSITE: 41 off, 42 auto, 43 on
         jsr vtok
         lda #41
         bcc :r
         ldx #w_on
         jsr vtok
         lda #43
         bcc :r
         lda #42
:r       jmp radio
fprn     ldx #w_off             ; PRINTER: 44 off, 45 port, 46 a file (14)
         jsr vtok
         lda #44
         bcc :r
         ldx #w_port1
         jsr vtok
         lda #45
         bcc :r
         ldx #14
         lda #vbuf
         jsr setlet
         lda #46
         jmp radio
:r       pha                    ; the file box: the usual name
         ldx #14
         lda #lptdef
         jsr setlet
         pla
         jmp radio
fcom     ldx #w_port2           ; COM1: 47 off, 48 modem port, 49 printer
         jsr vtok
         lda #48
         bcc :r
         ldx #w_port1
         jsr vtok
         lda #49
         bcc :r
         lda #47
:r       jmp radio

fvid     ldx #w_switch          ; VIDEO: pop-up 32, $321 SHR, $322 the
         jsr vtok               ; Color Switch, $323 auto
         lda #$322
         bcc :s
         ldx #w_auto
         jsr vtok
         lda #$323
         bcc :s
         lda #$321
:s       ldx #32
         jmp setval

* ---- the controls -> text, at A (sbase or snew) ----
setread  sta sdst0
         ldy kmin
:k       sty sk
         lda sdst0
         clc
         adc soff,y
         sta sdst
         ldx sk
         jsr (sread,x)
         ldy sk
         iny
         iny
         cpy kmax
         bcc :k
         rts
sread    dw rpath,rpath,rpath,rpath,rems,reth,rspk,rcomp,rprn,rcom,rvid,radl,rshare

rpath    lda sk
         lsr
         clc
         adc #10
         tax
         lda sdst
         jmp getlet
rems     ldx #30
         jsr getval
         sec
         sbc #$301
         cmp #8
         bcc :i
         lda #0
:i       asl
         tax
         lda emsp,x
rput     tax                    ; the Pascal string at A is the setting
         ldy sdst
         jmp pcopy
reth     ldx #31
         jsr getval
         sec
         sbc #$311
         beq :off
         cmp #8
         bcs :off
         clc
         adc #'0'
         sep #$20
         sta p_dig+1
         rep #$20
         lda #p_dig
         bra rput
:off     lda #p_off
         bra rput
rshare   ldx #15                ; none: an empty line, that is no line
         lda sdst
         jsr getlet
         ldx sdst
         lda: 0,x
         and #$00FF
         bne *+5
         jmp :r
         cmp #93
         bcc :l
         lda #93
:l       pha
         ldx #33
         jsr getval
         sec
         sbc #$331
         clc
         adc #'E'
         sta shl
         pla
         tay
         clc
         adc sdst
         tax
         sep #$20
         lda #' '
         sta: 1,x
         lda shl
         sta: 2,x
         lda #':'
         sta: 3,x
         rep #$20
         tya
         clc
         adc #3
         ldx sdst
         sep #$20
         sta: 0,x
         rep #$20
         ldx #34
         jsr getval
         tay
         bne :r
         lda sdst               ; not connected: "OFF " in front
         tax
         lda: 0,x
         and #$00FF
         sta cnt
         clc
         adc sdst
         tax
         sep #$20
:mv      lda: 0,x               ; from the last character down
         sta: 4,x
         dex
         dec cnt
         bne :mv
         lda: 0,x
         clc
         adc #4
         sta: 0,x
         lda #'O'
         sta: 1,x
         lda #'F'
         sta: 2,x
         sta: 3,x
         lda #' '
         sta: 4,x
         rep #$20
:r       rts
radl     ldx #39
         bra ronoff
rspk     ldx #40
ronoff   jsr getval
         tax
         lda #p_on
         cpx #0
         beq *+5
         jmp rput
         lda #p_off
         brl rput
rcomp    ldx #41
         jsr getval
         tax
         lda #p_off
         cpx #0
         beq *+5
         jmp rput
         ldx #43
         jsr getval
         tax
         lda #p_on
         cpx #0
         beq *+5
         jmp rput
         lda #p_auto
         brl rput
rputb    tax                    ; (rput, within reach)
         ldy sdst
         jmp pcopy
rprn     ldx #44
         jsr getval
         tax
         lda #p_off
         cpx #0
         bne rputb
         ldx #45
         jsr getval
         tax
         lda #p_port1
         cpx #0
         bne rputb
         ldx #14                ; a file: its name (none: off)
         lda sdst
         jsr getlet
         ldx sdst
         lda: 0,x
         and #$00FF
         bne :r
         lda #p_off
         bra rputb
:r       rts
rvid     ldx #32
         jsr getval
         tax
         lda #p_switch
         cpx #$322
         beq :p
         lda #p_auto
         cpx #$323
         beq :p
         lda #p_shr
:p       jmp rput
rcom     ldx #48
         jsr getval
         tax
         lda #p_port2
         cpx #0
         bne rputb
         ldx #49
         jsr getval
         tax
         lda #p_port1
         cpx #0
         bne :p
         lda #p_off
:p       jmp rputb

* ---- Save: rewrite the changed settings' lines ----
setsave  ldy #0                 ; which settings changed
         stz nchg
:c       sty sk
         lda soff,y
         clc
         adc #sbase
         tax
         lda soff,y
         clc
         adc #snew
         tay
         jsr peq                ; C clear: the same
         ldy sk
         lda #0
         rol a
         sta chg,y
         clc
         adc nchg
         sta nchg
         lda #0
         sta emit,y
         sta have,y
         iny
         iny
         cpy #NK*2
         bcc :c
         lda nchg
         bne :go
         clc                    ; nothing changed: nothing to write
         rts
:go      ldx #0                 ; which settings have a line
:h       cpx cflen
         bcs :hd
         stx ls2
         jsr whichk
         bcs :hn
         tax
         lda #1
         sta have,x
:hn      ldx ls2
         jsr nextln
         bra :h
:hd      stz oy
         ldx #0                 ; every line: a changed setting's line is
:l       cpx cflen              ; replaced (once), the others copied
         bcs :rest
         stx ls2
         jsr whichk
         bcs :cmt
         tax
         lda chg,x
         beq :copy
:rep     lda emit,x
         bne :skip
         inc emit,x
         stx kk
         jsr emitk
:skip    ldx ls2
         jsr nextln
         bra :l
:cmt     ldx ls2                ; "#KEYWORD ...": where a setting that
         jsr hashk              ; had no line goes
         bcs :copy
         tax
         lda chg,x
         beq :copy
         lda have,x
         beq :rep
:copy    ldx ls2
         jsr nextln
         stx ls4
         ldx ls2
:cp      cpx ls4
         bcs :l
         lda cfbuf,x
         phx
         jsr outb
         plx
         inx
         bra :cp
:rest    ldx #0                 ; settings that had no line: at the end
:r       stx kk
         lda chg,x
         beq :rn
         lda emit,x
         bne :rn
         ldy oy                 ; after a Return
         beq :re
         lda cfout-1,y
         and #$00FF
         cmp #13
         beq :re
         cmp #10
         beq :re
         lda #13
         jsr outb
:re      jsr emitk
:rn      ldx kk
         inx
         inx
         cpx #NK*2
         bcc :r
         lda cfnew              ; write it: a new file if there was none
         beq :op
         GSOS $2001;crcfg       ; CreateGS 1:GST.CONFIG, text
         bcs :err
         stz cfnew
:op      GSOS $2010;cfopen
         bcs :err
         lda cfref
         sta cfwref
         sta cfeofref
         sta cfmref
         sta cfclose+2
         GSOS $2016;cfmark      ; from the start
         lda oy
         sta cfwrite+8
         GSOS $2013;cfwrite
         bcs :err2
         lda oy
         sta cfeof+6
         GSOS $2018;cfeof       ; and no longer than that
         bcs :err2
         GSOS $2014;cfclose
         clc
         rts
:err2    pha
         GSOS $2014;cfclose
         pla
:err     ldx #sub0              ; the GS/OS error, in hex
         jsr hex4
         lda #sub0
         sta subs
         lda pbank
         sta subs+2
         inc nsubs
         lda #A_CFGERR
         jsr alerts
         sec
         rts

* the line of setting kk/2: "KEYWORD value", Return (no value: no line)
emitk    ldx kk
         lda soff,x
         clc
         adc #snew
         sta sdst
         tax
         lda: 0,x
         and #$00FF
         bne :go
         rts
:go      ldx kk
         jsr kofs
         tax
:k       lda kwtab,x
         and #$00FF
         beq :kd
         phx
         jsr outb
         plx
         inx
         bra :k
:kd      lda #' '
         jsr outb
         ldx sdst
         lda: 0,x
         and #$00FF
         sta cnt
:v       inx
         lda: 0,x
         phx
         jsr outb
         plx
         dec cnt
         bne :v
         lda #13
         jmp outb
outb     ldy oy                 ; a byte into cfout
         sep #$20
         sta cfout,y
         rep #$20
         iny
         sty oy
         rts

* ---- reading GST.CONFIG ----
* cfgload: GST.CONFIG into cfbuf; cfopen names it for Save. In the tools'
* folder (as GS.TRANSPORTER looks first), else */GST, else */SYSTEM;
* none: Save makes 1:GST.CONFIG.
cfgload  stz cflen
         stz cfnew
         jsr cfgopen
         bcc :op
         lda #cfname0
         sta cfopen+4
         inc cfnew
         rts
:op      lda cfref
         sta cfrref
         sta cfclose+2
         GSOS $2012;cfread
         lda cfread+12
         sta cflen
         GSOS $2014;cfclose
         rts
* cfgopen: opens the first GST.CONFIG there is (cfopen, cfref); C set: none
cfgopen  ldx #0
:t       lda cfnames,x
         beq :no
         sta cfopen+4
         phx
         GSOS $2010;cfopen
         plx
         bcc :r
         inx
         inx
         bra :t
:no      sec
:r       rts

* kwfind: setting sk/2's text, from its last line in cfbuf, into vbuf
kwfind   ldx sk
         lda dflt,x             ; without a line: its default
         tax
         ldy #vbuf
         jsr pcopy
         ldx sk
         jsr kofs
         sta kofs0
         ldx #0
:l       cpx cflen
         bcs :r
         stx ls2
         lda kofs0
         jsr lmatch
         bcs :n
         jsr getv
:n       ldx ls2
         jsr nextln
         bra :l
:r       rts
* kofs: X = setting * 2 -> A = its keyword in kwtab (10 bytes each)
kofs     txa
         asl
         asl
         stx t2
         clc
         adc t2
         rts
* whichk: the setting (* 2, in A) whose keyword starts the line at X;
* C set: none
whichk   stx ls3
         ldy #0
:k       sty kk
         ldx kk
         jsr kofs
         ldx ls3
         jsr lmatch
         bcc :y
         ldy kk
         iny
         iny
         cpy #NK*2
         bcc :k
         sec
         rts
:y       lda kk
         rts
* lmatch: the line at X starts with keyword kwtab+A (any case, after
* spaces), then a space or the end? C clear: yes, X just after it
lmatch   sta kw0
:sp      cpx cflen
         bcs :no
         lda cfbuf,x
         and #$00FF
         cmp #' '
         beq :s1
         cmp #9
         bne :kw
:s1      inx
         bra :sp
:kw      ldy kw0
:c       lda kwtab,y
         and #$00FF
         beq :end
         sta tch
         cpx cflen
         bcs :no
         lda cfbuf,x
         and #$00FF
         jsr upc
         cmp tch
         bne :no
         inx
         iny
         bra :c
:end     cpx cflen
         bcs :yes
         lda cfbuf,x
         and #$00FF
         cmp #' '
         beq :yes
         cmp #9
         beq :yes
         cmp #13
         beq :yes
         cmp #10
         beq :yes
:no      sec
         rts
:yes     clc
         rts
* getv: the rest of the line at X (no spaces around it) into vbuf
getv     cpx cflen
         bcs :g
         lda cfbuf,x
         and #$00FF
         cmp #' '
         beq :s
         cmp #9
         bne :g
:s       inx
         bra getv
:g       ldy #0
:c       cpx cflen
         bcs :t
         lda cfbuf,x
         and #$00FF
         cmp #13
         beq :t
         cmp #10
         beq :t
         cpy #100
         bcs :t
         sep #$20
         sta vbuf+1,y
         rep #$20
         inx
         iny
         bra :c
:t       cpy #0
         beq :d
         lda vbuf,y             ; the last character
         and #$00FF
         cmp #' '
         beq :tr
         cmp #9
         bne :d
:tr      dey
         bra :t
:d       sep #$20
         tya
         sta vbuf
         rep #$20
         rts
* hashk: the line at X is # and a keyword (no space between)? C clear:
* A = the setting * 2
hashk    cpx cflen
         bcs :no
         lda cfbuf,x
         and #$00FF
         cmp #' '
         beq :s
         cmp #9
         beq :s
         cmp #'#'
         bne :no
         inx
         cpx cflen
         bcs :no
         lda cfbuf,x
         and #$00FF
         cmp #'A'
         bcc :no
         jmp whichk
:s       inx
         bra hashk
:no      sec
         rts
* nextln: X to the start of the next line
nextln   cpx cflen
         bcs :r
         lda cfbuf,x
         and #$00FF
         inx
         cmp #13
         beq :r
         cmp #10
         bne nextln
:r       rts
upc      cmp #'a'
         bcc :r
         cmp #'z'+1
         bcs :r
         and #$DF
:r       rts
* vtok: the first word of vbuf is the C string at X (any case)? C clear: yes
vtok     lda vbuf
         and #$00FF
         sta vl
         ldy #0
:c       lda: 0,x
         and #$00FF
         beq :e
         sta tch
         cpy vl
         bcs :no
         lda vbuf+1,y
         and #$00FF
         jsr upc
         cmp tch
         bne :no
         inx
         iny
         bra :c
:e       cpy vl
         bcs :yes
         lda vbuf+1,y
         and #$00FF
         cmp #' '
         beq :yes
:no      sec
         rts
:yes     clc
         rts
* vnum: the number at the start of vbuf
vnum     stz num
         lda vbuf
         and #$00FF
         sta vl
         ldy #0
:l       cpy vl
         bcs :r
         lda vbuf+1,y
         and #$00FF
         sec
         sbc #'0'
         cmp #10
         bcs :r
         sta t2
         lda num
         asl
         sta t3
         asl
         asl
         clc
         adc t3
         adc t2
         sta num
         iny
         bra :l
:r       lda num
         rts
* Pascal strings: copy the one at X to Y; compare them (C clear: the same)
pcopy    lda: 0,x
         and #$00FF
         inc a
         sta cnt
:l       lda: 0,x
         sep #$20
         sta: 0,y
         rep #$20
         inx
         iny
         dec cnt
         bne :l
         rts
peq      lda: 0,x
         and #$00FF
         inc a
         sta cnt
:l       lda: 0,x
         eor: 0,y
         and #$00FF
         bne :ne
         inx
         iny
         dec cnt
         bne :l
         clc
         rts
:ne      sec
         rts

* ---- data ----
swin     adrl 0
swtpl    dw 0
kmin     dw 0
kmax     dw 0
shon     dw 0
shl      dw 0
shname   dw 11
         asc 'This.folder'
hit      dw 0
sedit    dw 0
stp      dw 0
sid      dw 0
rsel     dw 0
rfirst   dw 0
sk       dw 0
kk       dw 0
kw0      dw 0
kofs0    dw 0
sdst     dw 0
sdst0    dw 0
cnt      dw 0
tch      dw 0
vl       dw 0
num      dw 0
t2       dw 0
t3       dw 0
ls2      dw 0
ls3      dw 0
ls4      dw 0
oy       dw 0
nchg     dw 0
cfnew    dw 0
chg      ds NK*2
emit     ds NK*2
have     ds NK*2
* the keywords, 10 bytes each, in the order of the settings
kwtab    asc 'DISK',00,00,00,00,00,00
         asc 'DISK2',00,00,00,00,00
         asc 'FLOPPYA',00,00,00
         asc 'FLOPPYB',00,00,00
         asc 'EMS',00,00,00,00,00,00,00
         asc 'ETHER',00,00,00,00,00
         asc 'SPEAKER',00,00,00
         asc 'COMPOSITE',00
         asc 'PRINTER',00,00,00
         asc 'COM1',00,00,00,00,00,00
         asc 'VIDEO',00,00,00,00,00
         asc 'ADLIB',00,00,00,00,00
         asc 'SHARE',00,00,00,00,00
* without a line in GST.CONFIG (as GS.TRANSPORTER starts)
dflt     dw p_none,p_none,p_none,p_none,p_off,p_off,p_on,p_auto,lptdef,p_off,p_shr,p_on,p_none
soff     dw 0,SL,SL*2,SL*3,SL*4,SL*5,SL*6,SL*7,SL*8,SL*9,SL*10,SL*11,SL*12
emskb    dw 512,1024,2048,4096,8192,12288
emsp     dw p_off,p_auto,p_512,p_1024,p_2048,p_4096,p_8192,p_12288
w_off    asc 'OFF',00
w_auto   asc 'AUTO',00
w_switch asc 'SWITCH',00
w_on     asc 'ON',00
w_port1  asc 'PORT1',00
w_port2  asc 'PORT2',00
p_none   dfb 0
p_off    str 'OFF'
p_on     str 'ON'
p_auto   str 'AUTO'
p_shr    str 'SHR'
p_switch str 'SWITCH'
p_port1  str 'PORT1'
p_port2  str 'PORT2'
p_dig    str '0'
p_512    str '512'
p_1024   str '1024'
p_2048   str '2048'
p_4096   str '4096'
p_8192   str '8192'
p_12288  str '12288'
lptdef   str '1:LPT1.TXT'
cfnames  dw cfname0,cfname,cfname2,0
cfname0  dw 12
         asc '1:GST.CONFIG'
crcfg    dw 4                   ; CreateGS: a text file
         adrl cfname0
         dw $C3
         dw $04
         adrl 0
vbuf     ds SL
tmps     ds SL
sbase    ds SL*NK               ; the settings as the window opened
snew     ds SL*NK               ; and at Save
