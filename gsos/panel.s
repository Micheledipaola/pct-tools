* ---------------- settings panel (Option-Esc) ----------------
* The V30 is halted while the panel is open. The panel is an 80x25 text
* screen built in the 32 KB buffer ([4]) and drawn by drawtext; when it
* closes the PC's mode is set up again and everything is redrawn.
* Disk and network changes are saved in PCT.CONFIG and take effect at the
* next start; the speaker setting at once.

PNROWB   = 160                  ; bytes per row of the panel buffer

         mx %00
panel    lda shr_on             ; only once the PC screen is up
         bne :go
         clc
         rts
:go      php
         sei
         jsr claim
         sep #$20
         lda #$20               ; HALT
         stal CTLSET
         rep #$20
         plp
         stz pn_edit
         stz pn_about
         stz pn_msg
         stz pn_quit
         stz smode              ; 80-column text for the panel
         jsr modeset
         lda 8                  ; draw from the panel buffer
         sta pn_s8
         lda 10
         sta pn_s10
         lda 4
         sta 8
         lda 6
         sta 10
:loop    jsr pnbuild
         jsr drawtext
:wait    jsr pnkey
         bcc :wait
         jsr pndo
         lda pn_close
         beq :loop
         lda pn_s8              ; back to the PC's own screen
         sta 8
         lda pn_s10
         sta 10
         lda #$FFFF
         sta smode              ; scrmode sets the PC's mode up again
         lda pn_quit
         bne :q
         php
         sei
         jsr claim
         sep #$20
         lda #$20               ; the V30 goes on
         stal CTLCLR
         rep #$20
         plp
         clc
         rts
:q       sec                    ; quit PCT.GS
         rts

* a key? C set, pn_key = ASCII
pnkey    sep #$20
         ldal $00C000
         bmi :k
         rep #$20
         clc
         rts
         mx %10
:k       and #$7F
         stal $00C010
         rep #$20
         and #$00FF
         sta pn_key
         sec
         rts

* act on pn_key
pndo     stz pn_close
         lda pn_about           ; the About page: any key goes back
         beq :ed
         stz pn_about
         rts
:ed      lda pn_edit
         beq :menu
         jmp pnedit
:menu    stz pn_msg
         lda pn_key
         cmp #'a'
         bcc :up
         cmp #'z'+1
         bcs :up
         and #$DF               ; upper case
:up      cmp #$1B
         beq :close
         cmp #'1'
         bne *+5
         jmp :disk
         cmp #'2'
         bne *+5
         jmp :eth
         cmp #'3'
         bne *+5
         jmp :spk
         cmp #'4'
         bne *+5
         jmp :prn
         cmp #'5'
         bne *+5
         jmp :com
         cmp #'6'
         bne *+5
         jmp :fla
         cmp #'7'
         bne *+5
         jmp :flb
         cmp #'8'
         bne *+5
         jmp :ems
         cmp #'9'
         bne *+5
         jmp :comp
         cmp #'S'
         bne *+5
         jmp :save
         cmp #'R'
         bne *+5
         jmp :rst
         cmp #'A'
         beq :ab
         cmp #'Q'
         beq :quit
         rts
:close   inc pn_close
         rts
:quit    inc pn_quit
         inc pn_close
         rts
:ab      inc pn_about
         rts
:fla     ldy #0                 ; a floppy's path to edit
         lda #2
         bra :fl
:flb     ldy #fdpb-fdpa
         lda #4
:fl      sta pn_tgt
         lda fdpa,y
         sta pn_len
         ldx #0
         sep #$20
:flc     cpx pn_len
         bcs :fld
         lda fdpa+2,y
         sta pn_line,x
         inx
         iny
         bra :flc
:fld     rep #$20
         inc pn_edit
         rts
:disk    stz pn_tgt
         ldx #0                 ; edit a copy of the path
         sep #$20
:dc      cpx hdname
         bcs :dd
         lda hdn_s,x
         sta pn_line,x
         inx
         bra :dc
:dd      rep #$20
         stx pn_len
         inc pn_edit
         rts
:eth     lda cf_eth             ; off, 1..7, off...
         inc
         cmp #8
         bcc :e1
         lda #0
:e1      cmp slot               ; not the PC Transporter's own slot
         bne :e2
         inc
         cmp #8
         bcc :e2
         lda #0
:e2      sta cf_eth
         lda #m_pnext
         sta pn_msg
         rts
:prn     jsr lpclose            ; off -> file -> printer port -> off
         lda lp_mode
         inc
         cmp #3
         bcc :p1
         lda #0
:p1      sta lp_mode
         cmp #2
         bne :p2
         lda lp_baud
         sta sc_baud
         jsr baudtc
         ldx #1
         jsr sccinit
:p2      jmp lpstat16
:com     lda c1_on              ; off -> modem port -> printer port -> off
         beq :cm
         lda c1_ch
         bne :coff
         lda #1
         sta c1_ch
         bra :cinit
:coff    stz c1_on
         rts
:cm      lda #1
         sta c1_on
         stz c1_ch
:cinit   lda #10
         ldx c1_ch
         jsr sccinit
         lda #m_pncom
         sta pn_msg
         rts
:ems     ldx #0                 ; off, auto, 512K, 1M, 2M, 4M, 8M, 12M, off
:em1     lda emssteps,x
         cmp ems_kb
         beq :em2
         inx
         inx
         cpx #16
         bcc :em1
         ldx #14                ; another value: back to off
:em2     inx
         inx
         cpx #16
         bcc :em3
         ldx #0
:em3     lda emssteps,x
         sta ems_kb
         lda #m_pnems
         sta pn_msg
         rts
:comp    lda comp_on            ; off -> auto -> on -> off
         inc
         cmp #3
         bcc :cp
         lda #0
:cp      sta comp_on
         rts
:spk     lda spk_off
         eor #1
         sta spk_off
         rts
:rst     sep #$30               ; Control-Alt-Delete to the PC
         mx %11
         lda #$1D
         jsr kq_put
         lda #$38
         jsr kq_put
         lda #$53
         jsr kq_put
         lda #$D3
         jsr kq_put
         lda #$B8
         jsr kq_put
         lda #$9D
         jsr kq_put
         rep #$30
         mx %00
         inc pn_close
         rts
:save    jsr cfgsave
         rts

* the line editor for the disk path
pnedit   lda pn_key
         cmp #$1B               ; Esc: as it was
         beq :off
         cmp #13                ; Return: take it
         beq :ok
         cmp #$7F
         beq :del
         cmp #8                 ; left arrow / backspace
         beq :del
         cmp #' '
         bcc :r
         ldx pn_len
         cpx #99
         bcs :r
         sep #$20
         sta pn_line,x
         rep #$20
         inc pn_len
:r       rts
:del     lda pn_len
         beq :r
         dec pn_len
         rts
:ok      lda pn_tgt
         beq :okd
         jmp :okf
:okd     lda pn_len
         beq :off
         ldx #0
         sep #$20
:c       cpx pn_len
         bcs :cd
         lda pn_line,x
         sta hdn_s,x
         inx
         bra :c
:cd      rep #$20
         stx hdname
         lda #m_pnext
         sta pn_msg
:off     stz pn_edit
         rts
:okf     ldy #0                 ; a floppy: the new image goes in now
         cmp #2
         beq :f1
         ldy #fdpb-fdpa
:f1      tya
         sta pn_row             ; (the string's offset)
         ldx #0
         sep #$20
:f2      cpx pn_len
         bcs :f3
         lda pn_line,x
         sta fdpa+2,y
         iny
         inx
         bra :f2
:f3      rep #$20
         ldy pn_row
         lda pn_len
         sta fdpa,y
         lda pn_tgt
         lsr
         dec
         tax                    ; 0 A:, 1 B:
         jsr fdopen
         jsr fdtable
         lda #m_pnfl
         sta pn_msg
         stz pn_edit
         rts

* ---- the panel's text ----
pnbuild  ldy #0                 ; clear: grey spaces
         lda #$0720
:cl      sta [8],y
         iny
         iny
         cpy #4000
         bcc :cl
         lda pn_about
         beq :main
         jmp pnabout
:main    lda #$7020             ; title bar, inverse
         ldy #0
:tb      sta [8],y
         iny
         iny
         cpy #PNROWB
         bcc :tb
         lda #$70
         sta pn_attr
         ldx #m_pntitle
         ldy #0*PNROWB+2
         jsr pnstr
         lda #$0F
         sta pn_attr
         ldx #m_pnname
         ldy #2*PNROWB+2
         jsr pnstr
         lda #$07
         sta pn_attr
         ldx #m_pncopy
         ldy #3*PNROWB+2
         jsr pnstr
         ldx #m_pn1
         ldy #5*PNROWB+4
         jsr pnstr
         ldx #m_pn2
         ldy #6*PNROWB+4
         jsr pnstr
         ldx #m_pn3
         ldy #7*PNROWB+4
         jsr pnstr
         ldx #m_pn4
         ldy #8*PNROWB+4
         jsr pnstr
         ldx #m_pn5
         ldy #9*PNROWB+4
         jsr pnstr
         ldx #m_pn6
         ldy #10*PNROWB+4
         jsr pnstr
         ldx #m_pn7
         ldy #11*PNROWB+4
         jsr pnstr
         ldx #m_pn8
         ldy #12*PNROWB+4
         jsr pnstr
         ldx #m_pn9
         ldy #13*PNROWB+4
         jsr pnstr
         ldx #m_pnS
         ldy #14*PNROWB+4
         jsr pnstr
         ldx #m_pnR
         ldy #15*PNROWB+4
         jsr pnstr
         ldx #m_pnA
         ldy #16*PNROWB+4
         jsr pnstr
         ldx #m_pnQ
         ldy #17*PNROWB+4
         jsr pnstr
         ldx #m_pnE
         ldy #18*PNROWB+4
         jsr pnstr
         lda #$0F                ; the values, bright
         sta pn_attr
         ldx #hdn_s             ; 1: the disk path
         lda hdname
         ldy #5*PNROWB+80
         jsr pnstrn
         ldx #fdpa+2            ; 6, 7: the floppy images
         lda fdpa
         cmp #38
         bcc :fa
         lda #38
:fa      ldy #10*PNROWB+80
         jsr pnstrn
         ldx #fdpb+2
         lda fdpb
         cmp #38
         bcc :fb
         lda #38
:fb      ldy #11*PNROWB+80
         jsr pnstrn
         lda pn_edit            ; the line being edited, over its value
         bne :edl
         jmp :v2
:edl     ldx pn_tgt
         lda pnrows,x
         sta pn_row
         tay                    ; clear the value's place first
         lda #$0720
         ldx #40
:clv     sta [8],y
         iny
         iny
         dex
         bne :clv
         ldx #pn_line
         lda pn_len
         ldy pn_row
         jsr pnstrn
         lda pn_len             ; the cursor: an inverse space
         asl
         clc
         adc pn_row
         tay
         lda #$7020
         sta [8],y
         lda #$07
         sta pn_attr
         ldx #m_pnedit
         ldy #19*PNROWB+4
         jsr pnstr
         lda #$0F
         sta pn_attr
:v2      lda cf_eth             ; 2: the network
         bne :es
         ldx #m_pnoff
         ldy #6*PNROWB+80
         jsr pnstr
         bra :v3
:es      ldx #m_pnslot
         ldy #6*PNROWB+80
         jsr pnstr
         lda cf_eth
         ora #$0F30
         ldy #6*PNROWB+80+10
         sta [8],y
:v3      ldx #m_pnon            ; 3: the speaker
         lda spk_off
         beq :v3a
         ldx #m_pnoff
:v3a     ldy #7*PNROWB+80
         jsr pnstr
         lda lp_mode            ; 4: the printer
         bne :v4a
         ldx #m_pnoff
         ldy #8*PNROWB+80
         jsr pnstr
         bra :v5
:v4a     cmp #2
         beq :v4p
         ldx #m_pnfile
         ldy #8*PNROWB+80
         jsr pnstr
         ldx #lpp_s
         lda lp_path
         cmp #35
         bcc :v4n
         lda #35
:v4n     jsr pnstrn
         bra :v5
:v4p     ldx #m_pnpp
         ldy #8*PNROWB+80
         jsr pnstr
:v5      ldx #m_pnoff           ; 5: COM1
         lda c1_on
         beq :v5a
         ldx #m_pnmp
         lda c1_ch
         beq :v5a
         ldx #m_pnpp
:v5a     ldy #9*PNROWB+80
         jsr pnstr
         ldx #m_pnoff           ; 8: EMS (from the next start)
         lda ems_kb
         beq :v8
         ldx #m_pnauto8
         cmp #$FFFF
         beq :v8
         jsr emsdec
         ldx #ems_s
:v8      ldy #12*PNROWB+80
         jsr pnstr
         lda ems_n              ; in use now, if not the same
         asl
         asl
         asl
         asl
         cmp ems_kb
         beq :v8d
         jsr emsdec
         ldx #m_pnnow
         ldy #12*PNROWB+92
         jsr pnstr
         ldx #ems_s
         jsr pnstr
         ldx #m_pnrp
         jsr pnstr
:v8d     ldx #m_pnoff           ; 9: composite colours
         lda comp_on
         beq :v9
         ldx #m_pnauto
         cmp #1
         beq :v9
         ldx #m_pnon
:v9      ldy #13*PNROWB+80
         jsr pnstr
         lda #$07
         sta pn_attr
         lda pn_msg             ; the last message
         beq :r
         tax
         ldy #21*PNROWB+4
         jsr pnstr
         lda pn_err
         beq :r
         stz pn_err
         lda pn_errn            ; error number in hex after it
         jsr pnhex
:r       rts

pnabout  lda #$0F
         sta pn_attr
         ldx #m_ab1
         ldy #3*PNROWB+8
         jsr pnstr
         lda #$07
         sta pn_attr
         ldx #m_ab2
         ldy #4*PNROWB+8
         jsr pnstr
         ldx #m_ab3
         ldy #5*PNROWB+8
         jsr pnstr
         ldx #m_ab4
         ldy #7*PNROWB+8
         jsr pnstr
         ldx #m_ab5
         ldy #8*PNROWB+8
         jsr pnstr
         ldx #m_ab6
         ldy #9*PNROWB+8
         jsr pnstr
         ldx #m_ab7
         ldy #11*PNROWB+8
         jsr pnstr
         ldx #m_ab8
         ldy #12*PNROWB+8
         jsr pnstr
         ldx #m_ab9
         ldy #13*PNROWB+8
         jsr pnstr
         ldx #hw_s
         ldy #15*PNROWB+8
         jsr pnstr
         lda hwx                ; the AppleSqueezer, if there is one
         clc
         adc #hw_s
         tax
         ldy #16*PNROWB+8
         jsr pnstr
         ldx #m_ab10
         ldy #18*PNROWB+8
         jsr pnstr
         rts

* zero-ended string at X -> the panel at offset Y, attribute pn_attr;
* Y ends after it
pnstr    sep #$20
:l       lda: 0,x
         beq :e
         sta [8],y
         iny
         lda pn_attr
         sta [8],y
         iny
         inx
         bra :l
:e       rep #$20
         rts

* A characters at X -> the panel at offset Y
pnstrn   sta pn_n
         sep #$20
:l       lda pn_n
         beq :e
         lda: 0,x
         sta [8],y
         iny
         lda pn_attr
         sta [8],y
         iny
         inx
         dec pn_n
         bra :l
:e       rep #$20
         rts

* A (byte) in hex -> the panel at offset Y
pnhex    sta pn_n
         lsr
         lsr
         lsr
         lsr
         jsr :d
         lda pn_n
:d       and #$000F
         cmp #10
         bcc :n
         adc #6
:n       adc #'0'
         ora #$0700
         sta [8],y
         iny
         iny
         rts

* ---- PCT.CONFIG written back ----
cfgsave  ldx #0                 ; the text, in the 32 KB buffer after the
         ldy #4000              ; panel: from cfg_head, then the settings
:h       lda cfg_head,x
         and #$00FF
         beq :hd
         jsr cfput
         inx
         bra :h
:hd      ldx #0
:k1      lda kw_disk,x          ; DISK path
         and #$00FF
         beq :k1d
         jsr cfput
         inx
         bra :k1
:k1d     lda #' '
         jsr cfput
         ldx #0
:p       cpx hdname
         bcs :pd
         lda hdn_s,x
         and #$00FF
         jsr cfput
         inx
         bra :p
:pd      lda #13
         jsr cfput
         lda hd2name            ; DISK2 path, if any
         beq :pd2
         ldx #0
:q1      lda kw_disk2,x
         and #$00FF
         beq :q1d
         jsr cfput
         inx
         bra :q1
:q1d     lda #' '
         jsr cfput
         ldx #0
:q2      cpx hd2name
         bcs :q2d
         lda hd2n_s,x
         and #$00FF
         jsr cfput
         inx
         bra :q2
:q2d     lda #13
         jsr cfput
:pd2     lda cf_eth             ; ETHER n (or a comment)
         bne :e
         lda #'#'
         jsr cfput
:e       ldx #0
:k2      lda kwtab,x
         and #$00FF
         beq :k2d
         jsr cfput
         inx
         bra :k2
:k2d     lda #' '
         jsr cfput
         lda cf_eth
         bne :e2
         lda #4                 ; the usual slot, as an example
:e2      ora #'0'
         jsr cfput
         lda #13
         jsr cfput
         lda spk_off            ; SPEAKER OFF
         beq :w
         ldx #0
:k3      lda kw_spk,x
         and #$00FF
         beq :k3d
         jsr cfput
         inx
         bra :k3
:k3d     ldx #0
:k4      lda m_off,x
         and #$00FF
         beq :k4d
         jsr cfput
         inx
         bra :k4
:k4d     lda #13
         jsr cfput
:w       ldx #0                 ; PRINTER
:k5      lda kw_prn,x
         and #$00FF
         beq :k5d
         jsr cfput
         inx
         bra :k5
:k5d     lda #' '
         jsr cfput
         lda lp_mode
         bne :k6
         ldx #kw_off
         jsr cfputs
         bra :k8
:k6      cmp #2
         beq :k7
         ldx #0
:k6l     cpx lp_path
         bcs :k8
         lda lpp_s,x
         and #$00FF
         jsr cfput
         inx
         bra :k6l
:k7      ldx #kw_port1
         jsr cfputs
         lda #' '
         jsr cfput
         lda lp_baud
         jsr cfdec
:k8      lda #13
         jsr cfput
         ldx #kw_fa             ; FLOPPYA, FLOPPYB
         jsr cfputs
         lda #' '
         jsr cfput
         ldx #0
:fa      cpx fdpa
         bcs :fad
         lda fdpa+2,x
         and #$00FF
         jsr cfput
         inx
         bra :fa
:fad     lda #13
         jsr cfput
         ldx #kw_fb
         jsr cfputs
         lda #' '
         jsr cfput
         ldx #0
:fb      cpx fdpb
         bcs :fbd
         lda fdpb+2,x
         and #$00FF
         jsr cfput
         inx
         bra :fb
:fbd     lda #13
         jsr cfput
         ldx #kw_com            ; COM1
         jsr cfputs
         lda #' '
         jsr cfput
         ldx #kw_off
         lda c1_on
         beq :k9
         ldx #kw_port2
         lda c1_ch
         beq :k9
         ldx #kw_port1
:k9      jsr cfputs
         lda #13
         jsr cfput
         ldx #kw_ems            ; EMS n [LOW] / EMS OFF
         jsr cfputs
         lda #' '
         jsr cfput
         lda ems_kb
         bne :ke
         ldx #kw_off
         jsr cfputs
         bra :ke2
:ke      cmp #$FFFF
         bne :ke1
         ldx #kw_auto
         jsr cfputs
         bra :ke2
:ke1     jsr cfdec
         lda ems_low
         beq :ke2
         lda #' '
         jsr cfput
         ldx #kw_low
         jsr cfputs
:ke2     lda #13
         jsr cfput
         ldx #kw_comp           ; COMPOSITE OFF / AUTO / ON
         jsr cfputs
         lda #' '
         jsr cfput
         ldx #kw_off
         lda comp_on
         beq :kc
         ldx #kw_auto
         cmp #1
         beq :kc
         ldx #kw_on
:kc      jsr cfputs
         lda #13
         jsr cfput
         tya
         sec
         sbc #4000
         sta cfw_req
         lda 4
         clc
         adc #4000
         sta cfw_buf
         lda 6
         sta cfw_buf+2
         GSOS $2002;cfdp        ; DestroyGS (no matter if it is not there)
         GSOS $2001;cfcrp       ; CreateGS, a text file
         bcs :err
         GSOS $2010;cfop2       ; OpenGS
         bcs :err
         lda cfop2_ref
         sta cfw_ref
         sta cfc_ref
         GSOS $2013;cfwp        ; WriteGS
         php
         pha
         GSOS $2014;cfcp        ; CloseGS
         pla
         plp
         bcs :err
         lda #m_pnsaved
         sta pn_msg
         rts
:err     and #$00FF
         sta pn_errn
         lda #m_pnserr
         sta pn_msg
         inc pn_err
         rts

* the zero-ended string at X -> [4] + Y
cfputs   lda: 0,x
         and #$00FF
         beq :r
         jsr cfput
         inx
         bra cfputs
:r       rts

* A (word) in decimal -> [4] + Y
cfdec    ldx #0                 ; digits, lowest first, on the stack
:d       sta pd_n
         stz pd_q
:div     lda pd_n               ; pd_n / 10
         cmp #10
         bcc :dd
         sbc #10
         sta pd_n
         inc pd_q
         bra :div
:dd      pha                    ; the remainder
         inx
         lda pd_q
         bne :d
:out     pla
         ora #'0'
         jsr cfput
         dex
         bne :out
         rts
pd_n     dw 0
pd_q     dw 0

* A (byte) -> [4] + Y, Y moves on
cfput    sep #$20
         sta [4],y
         rep #$20
         iny
         rts

* ---- data ----
pn_s8    dw 0
pn_s10   dw 0
pn_key   dw 0
pn_edit  dw 0
pn_about dw 0
pn_close dw 0
pn_quit  dw 0
pn_msg   dw 0
pn_err   dw 0
pn_errn  dw 0
pn_attr  dw 0
pn_n     dw 0
pn_len   dw 0
pn_line  ds 100
pn_tgt   dw 0                   ; 0 the hard disk, 2 A:, 4 B:
pn_row   dw 0
pnrows   dw 5*PNROWB+80,10*PNROWB+80,11*PNROWB+80
cf_eth   dw 0
spk_off  dw 0
cfdp     dw 1
         adrl cfname
cfcrp    dw 3
         adrl cfname
         dw $C3
         dw $04                 ; TXT
cfop2    dw 3
cfop2_ref dw 0
         adrl cfname
         dw 2                   ; write
cfwp     dw 4
cfw_ref  dw 0
cfw_buf  adrl 0
cfw_req  adrl 0
         adrl 0
cfg_head asc '# GST.CONFIG - written by GS Transporter (Open Apple-Esc changes it)',0D,00
kw_spk   asc 'SPEAKER ',00
m_off    asc 'OFF',00
m_pntitle asc 'GS Transporter 0.6 - Settings',00
m_pnname asc 'GS Transporter - the PC Transporter under GS/OS',00
m_pncopy asc '(C) 2026 Michele Di Paola - MIT License - github.com/Micheledipaola/pct-tools',00
m_pn1    asc '1   Hard disk image (DISK)',00
m_pn2    asc '2   Network card for Ether (ETHER)',00
m_pn3    asc '3   PC speaker',00
m_pn4    asc '4   Printer, LPT1 (PRINTER)',00
m_pn5    asc '5   Serial port, COM1 (COM1)',00
m_pn6    asc '6   Floppy A: image (FLOPPYA)',00
m_pn7    asc '7   Floppy B: image (FLOPPYB)',00
m_pn8    asc '8   EMS memory in the IIgs (EMS)',00
m_pn9    asc '9   CGA composite colours (COMPOSITE)',00
m_pnauto8 asc 'auto',00
m_pnauto asc 'auto (640 x 200 with colour burst)',00
m_pnnow  asc '(now ',00
m_pnrp   asc ')',00
m_pnems  asc 'Save, then start GS Transporter again: the EMS size changes then.',00
emssteps dw 0,$FFFF,512,1024,2048,4096,8192,12288
m_pnfl   asc 'Floppy changed. Another size (360K/720K): restart the PC (R).',00
m_pnfile asc 'file ',00
m_pnpp   asc 'printer port',00
m_pnmp   asc 'modem port',00
m_pncom  asc 'Restart the PC (R) so that DOS finds COM1.',00
m_pnS    asc 'S   Save these settings in GST.CONFIG',00
m_pnR    asc 'R   Restart the PC (Control-Alt-Delete)',00
m_pnA    asc 'A   About GS Transporter',00
m_pnQ    asc 'Q   Quit GS Transporter',00
m_pnE    asc 'Esc Back to the PC',00
m_pnedit asc 'Type the path of the image, then Return (Esc: leave it as it was).',00
m_pnoff  asc 'off',00
m_pnon   asc 'on',00
m_pnslot asc 'slot ',00
m_pnext  asc 'Save, then start GS Transporter again: disk and network change then.',00
m_pnsaved asc 'Saved in GST.CONFIG. The disk and the network change at the next start.',00
m_pnserr asc 'GST.CONFIG could not be written. GS/OS error $',00
m_ab1    asc 'GS Transporter 0.6 - the PC Transporter under GS/OS',00
m_ab2    asc '(C) 2026 Michele Di Paola',00
m_ab3    asc 'MIT License - github.com/Micheledipaola/pct-tools',00
m_ab4    asc 'Runs MS-DOS on the Applied Engineering PC Transporter in place of',00
m_ab5    asc 'AEPC.SYSTEM: hard disk, screen, keyboard, mouse, clock, shared',00
m_ab6    asc 'folders (PRODRIVE) and the network (Ether + PCTPKT).',00
m_ab7    asc 'Thanks to Applied Engineering for the PC Transporter, to Daniel',00
m_ab8    asc 'Hepper for font8x8 (public domain, the screen font) and to',00
m_ab9    asc 'Michael Brutman for mTCP.',00
m_ab10   asc 'Press any key.',00
