* ---------------- settings panel (Option-Esc) ----------------
* The V30 is halted while the panel is open. The panel is an 80x25 text
* screen built in the 32 KB buffer ([4]) and drawn by drawtext; when it
* closes the PC's mode is set up again and everything is redrawn.
* Disk and network changes are saved in PCT.CONFIG and take effect at the
* next start; the speaker setting at once.

PNROWB   = 160                  ; bytes per row of the panel buffer

         mx %00
panel    stz pn_shr             ; with the Color Switch: Super Hi-Res
         lda shr_on             ; just while the panel is open
         bne :go
         lda vid_shr
         beq :tmp
         clc                    ; (SHR: only once the PC screen is up)
         rts
:tmp     jsr shrinit
         inc shr_on
         inc pn_shr
:go      php
         sei
         jsr claim
         sep #$20
         lda #$20               ; HALT
         stal CTLSET
         rep #$20
         plp
         lda #0                 ; the Color Switch: the IIgs's picture
         jsr cvput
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
         lda cvbit              ; and the PC's again
         jsr cvput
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
         lda pn_about           ; the About screen: Esc back to the PC,
         beq :ed                ; any other key back to Settings
         lda pn_key
         cmp #$1B
         bne :ab0
         inc pn_close
:ab0     stz pn_about
         rts
:ed      lda pn_edit
         beq :menu
         jmp pnedit
:menu    lda pn_key
         cmp #$0B               ; up arrow
         bne :m1
         lda pn_sel
         beq :mr
         dec pn_sel
:mr      rts
:m1      cmp #$0A               ; down arrow
         bne :m2
         lda pn_sel
         cmp #PNITEMS-1
         bcs :mr
         inc pn_sel
         rts
:m2      cmp #$08               ; left or right arrow: the other screen
         beq :tab
         cmp #$15
         bne :m3
:tab     inc pn_about
         rts
:m3      cmp #13                ; Return, space, + or -: the selected item
         beq :sel
         cmp #' '
         beq :sel
         cmp #'+'
         beq :sel
         cmp #'-'
         bne :m4
:sel     ldx pn_sel
         lda pnselk,x
         and #$00FF
         sta pn_key
:m4      stz pn_msg
         lda pn_key
         cmp #'a'
         bcc :up
         cmp #'z'+1
         bcs :up
         and #$DF               ; upper case
:up      cmp #$1B
         beq :close
         cmp #'D'
         bne *+5
         jmp :d2
         cmp #'1'
         bne *+5
         jmp :disk
         cmp #'2'
         bne *+5
         jmp :eth
         cmp #'V'
         bne *+5
         jmp :vid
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
:d2      lda #6                 ; D:'s path to edit
         sta pn_tgt
         ldx #0
         sep #$20
:d2c     cpx hd2name
         bcs :d2d
         lda hd2n_s,x
         sta pn_line,x
         inx
         bra :d2c
:d2d     rep #$20
         stx pn_len
         inc pn_edit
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
:vid     lda vid_cfg            ; SHR -> Color Switch -> auto -> SHR
         inc
         cmp #3
         bcc :vd
         lda #0
:vd      sta vid_cfg
         jmp vidcalc
:comp    lda comp_on            ; off -> auto -> on -> off
         inc
         cmp #3
         bcc :cp
         lda #0
:cp      sta comp_on
         rts
:spk     lda spk_off            ; both -> the speaker -> the AdLib -> off
         bne :sk1
         lda adl_off
         bne :sk2
         inc adl_off
         rts
:sk2     stz adl_off
         inc spk_off
         rts
:sk1     lda adl_off
         bne :sk3
         inc adl_off
         rts
:sk3     stz adl_off
         stz spk_off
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
         bne *+5
         jmp :off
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
         cmp #6
         beq :okd2
         jmp :okf
:okd2    ldx #0                 ; D: (an empty path: no D:)
         sep #$20
:c2      cpx pn_len
         bcs :c2d
         lda pn_line,x
         sta hd2n_s,x
         inx
         bra :c2
:c2d     rep #$20
         stx hd2name
         lda #m_pnext
         sta pn_msg
         stz pn_edit
         rts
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

* ---- the panel's text, like a PC BIOS setup ----
* Blue bars at the top (title, the two screens' tabs) and the bottom, a
* grey frame between: on the left the settings, on the right the help for
* the selected one and the keys. A text row has 4 colours at most: grey,
* blue, white.
pnbuild  ldy #0                 ; blue bars, grey inside
         lda #$1F20
:c1      sta [8],y
         iny
         iny
         cpy #2*PNROWB
         bcc :c1
         lda #$7120
:c2      sta [8],y
         iny
         iny
         cpy #24*PNROWB
         bcc :c2
         lda #$1F20
:c3      sta [8],y
         iny
         iny
         cpy #25*PNROWB
         bcc :c3
         lda #$1F
         sta pn_attr
         ldx #m_pntitle
         ldy #PNTITLEC*2
         jsr pnstr
         ldx #m_pncopy
         ldy #24*PNROWB+2
         jsr pnstr
         ldx #m_pntab1
         ldy #1*PNROWB+4
         jsr pnstr
         ldx #m_pntab2
         ldy #1*PNROWB+24
         jsr pnstr
         ldy #1*PNROWB+4        ; the screen in use: its tab grey
         ldx #10
         lda pn_about
         beq :t1
         ldy #1*PNROWB+24
         ldx #7
:t1      lda #$71
         jsr pnhl
         jsr pnframe
         lda #$71
         sta pn_attr
         lda pn_about
         beq :main
         jmp pnabout
:main    ldx #m_pnpct           ; information
         ldy #3*PNROWB+6
         jsr pnstr
         ldx #m_pnslot
         ldy #3*PNROWB+48
         jsr pnstr
         lda slot
         ora #$7130
         sta [8],y
         ldx #m_pnemsu
         ldy #4*PNROWB+6
         jsr pnstr
         ldx #m_pnoff
         lda ems_n
         beq :eu
         asl
         asl
         asl
         asl
         jsr emsdec
         ldx #ems_s
:eu      ldy #4*PNROWB+48
         jsr pnstr
         ldx #0                 ; the settings' names
:lb      phx
         lda pnlab,x
         pha
         lda pnselo,x
         clc
         adc #6
         tay
         plx
         jsr pnstr
         plx
         inx
         inx
         cpx #PNITEMS*2
         bcc :lb
         ldy #6*PNROWB+48       ; their values
         ldx #hdn_s
         lda hdname
         jsr pnpath
         ldy #7*PNROWB+48
         ldx #hd2n_s
         lda hd2name
         jsr pnpath
         ldy #8*PNROWB+48
         ldx #fdpa+2
         lda fdpa
         jsr pnpath
         ldy #9*PNROWB+48
         ldx #fdpb+2
         lda fdpb
         jsr pnpath
         ldx #m_pnoff           ; EMS from the next start
         lda ems_kb
         beq :v4
         ldx #m_pnauto8
         cmp #$FFFF
         beq :v4
         jsr emsdec
         ldx #ems_s
:v4      ldy #10*PNROWB+48
         jsr pnsval
         ldx #m_snd3            ; the sound
         lda spk_off
         beq :v5s
         ldx #m_snd1
         lda adl_off
         beq :v5
         ldx #m_pnoff
         bra :v5
:v5s     lda adl_off
         beq :v5
         ldx #m_snd2
:v5      ldy #11*PNROWB+48
         jsr pnsval
         ldx #m_pnoff
         lda comp_on
         beq :v6
         ldx #m_pnauto8
         cmp #1
         beq :v6
         ldx #m_pnon
:v6      ldy #12*PNROWB+48
         jsr pnsval
         ldy #13*PNROWB+48      ; the printer
         lda lp_mode
         bne :v7a
         ldx #m_pnoff
         jsr pnsval
         bra :v8
:v7a     cmp #2
         bne :v7f
         ldx #m_pnpp
         jsr pnsval
         bra :v8
:v7f     jsr pnlb
         ldx #m_pnfile
         jsr pnstr
         ldx #lpp_s
         lda lp_path
         cmp #21
         bcc :v7n
         lda #21
:v7n     jsr pnstrn
         jsr pnrb
:v8      ldx #m_pnoff           ; COM1
         lda c1_on
         beq :v8a
         ldx #m_pnmp
         lda c1_ch
         beq :v8a
         ldx #m_pnpp
:v8a     ldy #14*PNROWB+48
         jsr pnsval
         ldy #15*PNROWB+48      ; the network card
         lda cf_eth
         bne :v9s
         ldx #m_pnoff
         jsr pnsval
         bra :scr
:v9s     jsr pnlb
         ldx #m_pnslot
         jsr pnstr
         lda cf_eth
         ora #$0030
         jsr pnch
         jsr pnrb
:scr     ldx #m_pnshr           ; where the picture goes
         lda vid_cfg
         beq :vv
         ldx #m_pnsw
         cmp #1
         beq :vv
         ldx #m_pnvas
         lda vid_shr
         bne :vv
         ldx #m_pnvaw
:vv      ldy #16*PNROWB+48
         jsr pnsval
:help    lda #3                 ; the help, on the right
         sta pw_r
         lda #55
         sta pw_c
         lda #24
         sta pw_w
         lda #12
         sta pw_h
         ldx #m_pnedit
         lda pn_edit
         bne :h1
         lda pn_sel
         asl
         tax
         lda pnhelp,x
         tax
:h1      jsr pnwrap
         ldx #0                 ; the keys
         ldy #16*PNROWB+110
:lg      phx
         phy
         lda pnleg,x
         tax
         jsr pnstr
         pla
         clc
         adc #PNROWB
         tay
         plx
         inx
         inx
         cpx #14
         bcc :lg
         lda pn_sel             ; the selected setting: white on blue
         asl
         tax
         lda pnselo,x
         clc
         adc #2
         tay
         ldx #52
         lda #$1F
         jsr pnhl
         lda pn_edit
         bne :ed
         lda pn_msg             ; the last message, under the settings
         beq :r
         ldx #21
         stx pw_r
         ldx #2
         stx pw_c
         ldx #50
         stx pw_w
         ldx #2
         stx pw_h
         tax
         jsr pnwrap
         lda pn_err
         beq :r
         stz pn_err
         lda pn_errn            ; error number in hex after it
         jsr pnhex
:r       rts
:ed      lda #$1F20             ; the path being typed: 2 lines of 50
         ldy #21*PNROWB+4
         ldx #50
:f1      sta [8],y
         iny
         iny
         dex
         bne :f1
         ldy #22*PNROWB+4
         ldx #50
:f2      sta [8],y
         iny
         iny
         dex
         bne :f2
         ldx #0
         ldy #21*PNROWB+4
:ec      cpx pn_len
         bcs :cur
         cpx #50
         bne :e1
         ldy #22*PNROWB+4
:e1      lda pn_line,x
         and #$00FF
         ora #$1F00
         sta [8],y
         iny
         iny
         inx
         bra :ec
:cur     cpx #50
         bne :e2
         ldy #22*PNROWB+4
:e2      lda #$7120             ; the cursor
         sta [8],y
         rts

* the frame: rows 2-23; on the Settings screen also the line between the
* two sides (column 53) and the lines over the keys and the message
pnframe  ldy #2*PNROWB
         lda #$71DA
         sta [8],y
         lda #$71C4
         ldx #78
:t       iny
         iny
         sta [8],y
         dex
         bne :t
         iny
         iny
         lda #$71BF
         sta [8],y
         ldy #23*PNROWB
         lda #$71C0
         sta [8],y
         lda #$71C4
         ldx #78
:b       iny
         iny
         sta [8],y
         dex
         bne :b
         iny
         iny
         lda #$71D9
         sta [8],y
         ldy #3*PNROWB
:s       lda #$71B3
         sta [8],y
         tya
         clc
         adc #158
         tay
         lda #$71B3
         sta [8],y
         tya
         clc
         adc #PNROWB-158
         tay
         cpy #23*PNROWB
         bcc :s
         lda pn_about
         beq :div
         rts
:div     ldy #2*PNROWB+106
         lda #$71C2
         sta [8],y
         ldy #23*PNROWB+106
         lda #$71C1
         sta [8],y
         ldy #3*PNROWB+106
:d       lda #$71B3
         sta [8],y
         tya
         clc
         adc #PNROWB
         tay
         cpy #23*PNROWB
         bcc :d
         ldy #15*PNROWB+106     ; over the keys
         lda #$71C3
         sta [8],y
         lda #$71C4
         ldx #25
:h       iny
         iny
         sta [8],y
         dex
         bne :h
         iny
         iny
         lda #$71B4
         sta [8],y
         ldy #20*PNROWB         ; over the message
         lda #$71C3
         sta [8],y
         lda #$71C4
         ldx #52
:h2      iny
         iny
         sta [8],y
         dex
         bne :h2
         iny
         iny
         lda #$71B4
         sta [8],y
         rts

* X cells from offset Y get attribute A
pnhl     sep #$20
:l       iny
         sta [8],y
         iny
         dex
         bne :l
         rep #$20
         rts

* "[" path "]": X = the characters, A = how many (0: "[none]"), Y = where
pnpath   sta pn_len2
         jsr pnlb
         lda pn_len2
         bne :p
         ldx #m_pnnone
         jsr pnstr
         bra pnrb
:p       cmp #27
         bcc :q
         sec                    ; too long: "..." and its last 23
         sbc #23
         stx pn_n
         clc
         adc pn_n
         pha
         ldx #m_pndots
         jsr pnstr
         plx
         lda #23
:q       jsr pnstrn
         bra pnrb
* "[" string at X "]"
pnsval   jsr pnlb
         jsr pnstr
         bra pnrb
pnlb     lda #'['
         bra pnch
pnrb     lda #']'
* one character A at Y
pnch     sep #$20
         sta [8],y
         iny
         lda pn_attr
         sta [8],y
         iny
         rep #$20
         rts

* zero-ended text at X, word-wrapped in the box at row pw_r, column pw_c,
* pw_w wide and pw_h high; Return (13) starts a new line. Y ends after it.
pnwrap   stx pw_p
         stz pw_x
         stz pw_y
         jsr pwpos
:word    ldx pw_p
         lda: 0,x
         and #$00FF
         bne *+5
         jmp :end
         cmp #13
         bne :sp
         inc pw_p
         jsr pwnl
         bcs :end
         bra :word
:sp      cmp #' '
         bne :w
         inc pw_p               ; a space, unless at the start of a line
         lda pw_x
         beq :word
         cmp pw_w
         bcs :word
         lda #' '
         jsr pwput
         bra :word
:w       ldy #0                 ; the word's length
:wl      lda: 0,x
         and #$00FF
         beq :wd
         cmp #' '
         beq :wd
         cmp #13
         beq :wd
         inx
         iny
         bra :wl
:wd      tya
         clc
         adc pw_x
         cmp pw_w
         bcc :fit
         beq :fit
         lda pw_x               ; too long for this line: the next one
         beq :fit
         jsr pwnl
         bcs :end
:fit     ldx pw_p
         lda: 0,x
         and #$00FF
         beq :word
         cmp #' '
         beq :word
         cmp #13
         beq :word
         inc pw_p
         ldx pw_x               ; longer than a whole line: broken
         cpx pw_w
         bcc :fp
         pha
         jsr pwnl
         pla
         bcs :end
:fp      jsr pwput
         bra :fit
:end     ldy pw_o
         rts
pwput    sep #$20
         ldy pw_o
         sta [8],y
         iny
         lda pn_attr
         sta [8],y
         iny
         rep #$20
         sty pw_o
         inc pw_x
         rts
pwnl     stz pw_x               ; C set if the box is full
         inc pw_y
         lda pw_y
         cmp pw_h
         bcs :r
         jsr pwpos
         clc
:r       rts
pwpos    lda pw_r               ; (pw_r + pw_y) * 160 + pw_c * 2
         clc
         adc pw_y
         asl
         asl
         asl
         asl
         asl
         sta pw_o
         asl
         asl
         clc
         adc pw_o
         sta pw_o
         lda pw_c
         asl
         clc
         adc pw_o
         sta pw_o
         rts

pnabout  ldx #0                 ; the lines, each at its row
:l       phx
         lda pnabr,x
         tay
         lda pnabt,x
         tax
         jsr pnstr
         plx
         inx
         inx
         cpx #PNABN*2
         bcc :l
         lda hwx                ; the AppleSqueezer, if there is one
         clc
         adc #hw_s
         tax
         ldy #21*PNROWB+8
         jsr pnstr
         rts
PNABN    = 17
pnabt    dw m_ab1,m_ab2,m_ab3,m_ab4,m_ab5,m_ab6,m_ab7,m_ab8,m_ab9,m_ab9b
         dw m_ab11,m_ab12,m_ab13,m_ab15,m_ab14,hw_s,m_ab10
pnabr    dw 3*PNROWB+8,4*PNROWB+8,5*PNROWB+8
         dw 7*PNROWB+8,8*PNROWB+8,9*PNROWB+8
         dw 11*PNROWB+8,12*PNROWB+8,13*PNROWB+8,14*PNROWB+8
         dw 15*PNROWB+8,16*PNROWB+8,17*PNROWB+8,18*PNROWB+8,19*PNROWB+8
         dw 20*PNROWB+8,22*PNROWB+8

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
         ora #$7100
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
         ldx #kw_video          ; VIDEO SHR / SWITCH / AUTO
         jsr cfputs
         lda #' '
         jsr cfput
         ldx #kw_shr
         lda vid_cfg
         beq :kv
         ldx #kw_switch
         cmp #1
         beq :kv
         ldx #kw_auto
:kv      jsr cfputs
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
:w       lda adl_off            ; ADLIB OFF
         beq :w1
         ldx #kw_adl
         jsr cfputs
         lda #' '
         jsr cfput
         ldx #kw_off
         jsr cfputs
         lda #13
         jsr cfput
:w1      ldx #0                 ; PRINTER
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
         lda shr_s              ; SHARE
         and #$00FF
         beq :nsh
         ldx #kw_share
         jsr cfputs
         lda #' '
         jsr cfput
         ldx #shr_s
         jsr cfputs
         lda #13
         jsr cfput
:nsh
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
pn_shr   dw 0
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
pn_sel   dw 0
pn_len2  dw 0
pw_p     dw 0
pw_x     dw 0
pw_y     dw 0
pw_r     dw 0
pw_c     dw 0
pw_w     dw 0
pw_h     dw 0
pw_o     dw 0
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
m_pntitle asc 'GS Transporter 0.8 Setup',00
PNTITLEC = 28
m_pncopy asc '(C) 2026 Michele Di Paola - MIT License - github.com/Micheledipaola/pct-tools',00
m_pntab1 asc ' Settings ',00
m_pntab2 asc ' About ',00
m_pnpct  asc 'PC Transporter',00
m_pnemsu asc 'EMS memory in use',00
m_pnnone asc 'none',00
m_pndots asc '...',00
m_pnauto8 asc 'auto',00
* the settings: names, rows (offsets), keys (as typed), help
PNITEMS  = 14
pnlab    dw m_pl0,m_pl1,m_pl2,m_pl3,m_pl4,m_pl5,m_pl6,m_pl7,m_pl8,m_pl9
         dw m_pl13,m_pl10,m_pl11,m_pl12
pnselo   dw 6*PNROWB,7*PNROWB,8*PNROWB,9*PNROWB,10*PNROWB,11*PNROWB
         dw 12*PNROWB,13*PNROWB,14*PNROWB,15*PNROWB,16*PNROWB
         dw 17*PNROWB,18*PNROWB,19*PNROWB
pnselk   asc '1D67839452VSRQ'
         dfb 0
pnhelp   dw m_ph0,m_ph1,m_ph2,m_ph3,m_ph4,m_ph5,m_ph6,m_ph7,m_ph8,m_ph9
         dw m_ph13,m_ph10,m_ph11,m_ph12
pnleg    dw m_pk1,m_pk2,m_pk3,m_pk4,m_pk5,m_pk6,m_pk7
m_pl0    asc 'Hard disk C:',00
m_pl1    asc 'Hard disk D:',00
m_pl2    asc 'Floppy A:',00
m_pl3    asc 'Floppy B:',00
m_pl4    asc 'EMS memory',00
m_pl5    asc 'Sound',00
m_snd1   asc 'AdLib',00
m_snd2   asc 'PC speaker',00
m_snd3   asc 'AdLib + speaker',00
m_pl6    asc 'Composite colours',00
m_pl7    asc 'Printer (LPT1)',00
m_pl8    asc 'Serial port (COM1)',00
m_pl9    asc 'Network card (Ether)',00
m_pl10   asc 'Save settings',00
m_pl11   asc 'Restart the PC',00
m_pl12   asc 'Quit GS Transporter',00
m_pl13   asc 'PC screen',00
m_ph0    asc 'The hard disk image the PC starts from (DISK). Return, then type its ProDOS path; a disk in two files: path + path2.',0D,0D
         asc 'Changes at the next start.',00
m_ph1    asc 'A second hard disk, D: (DISK2). Return, then its path (or path + path2); empty: no D:.',0D,0D
         asc 'Changes at the next start.',00
m_ph2    asc 'The 360K, 720K, 1.2M or 1.44M image used as floppy A: (FLOPPYA). Return, then type its path.',0D,0D
         asc 'Changes at once; to FORMAT another size restart the PC.',00
m_ph3    asc 'The 360K, 720K, 1.2M or 1.44M image used as floppy B: (FLOPPYB). Return, then type its path.',0D,0D
         asc 'Changes at once; to FORMAT another size restart the PC.',00
m_ph4    asc 'Expanded memory in the IIgs RAM, for PCTEMS.SYS (EMS): off, auto or a size.',0D,0D
         asc 'Changes at the next start.',00
m_ph5    asc 'An AdLib card (ADLIB) and the PC speaker (SPEAKER), both on the IIgs',27,'s Ensoniq.',0D,0D
         asc 'Changes at once.',00
m_ph6    asc 'CGA 640 x 200 graphics shown in colour, like on a composite monitor (COMPOSITE): off, auto (with colour burst) or on.',00
m_ph7    asc 'LPT1 (PRINTER): off, into a file, or out of the IIgs printer port.',00
m_ph8    asc 'COM1: off, on the IIgs modem port or on the printer port.',0D,0D
         asc 'Restart the PC so that DOS finds it.',00
m_ph9    asc 'The network card in the IIgs for the Ether bridge and PCTPKT (ETHER): its slot, or off.',0D,0D
         asc 'Changes at the next start.',00
m_ph10   asc 'Write these settings in GST.CONFIG, next to GS Transporter.',00
m_ph11   asc 'Control-Alt-Delete to the PC, then back to it.',00
m_ph12   asc 'Leave GS Transporter and go back to GS/OS.',00
m_ph13   asc 'Where the PC',27,'s picture goes (VIDEO): Super Hi-Res, the Color Switch (the card',27,'s own monitor output: the IIgs gives all its time to the PC), or auto: Super Hi-Res with an accelerator (7 MHz or more).',0D,0D
         asc 'Changes at once.',00
m_pnshr  asc 'Super Hi-Res',00
m_pnsw   asc 'Color Switch',00
m_pnvas  asc 'auto: Super Hi-Res',00
m_pnvaw  asc 'auto: Color Switch',00
m_pk1    dfb $18,$19
         asc '     Select item',00
m_pk2    dfb $1B,$1A
         asc '     Select screen',00
m_pk3    asc 'Return Change',00
m_pk4    asc 'S      Save',00
m_pk5    asc 'R      Restart the PC',00
m_pk6    asc 'Q      Quit',00
m_pk7    asc 'Esc    Back to the PC',00
m_pnems  asc 'Save, then start GS Transporter again: the EMS size changes then.',00
emssteps dw 0,$FFFF,512,1024,2048,4096,8192,12288
m_pnfl   asc 'Floppy changed. To FORMAT another size, restart the PC (R).',00
m_pnfile asc 'file ',00
m_pnpp   asc 'printer port',00
m_pnmp   asc 'modem port',00
m_pncom  asc 'Restart the PC (R) so that DOS finds COM1.',00
m_pnedit asc 'Type the ProDOS path of the image (below), then Return.',0D,0D
         asc 'Esc: leave it as it was.',00
m_pnoff  asc 'off',00
m_pnon   asc 'on',00
m_pnslot asc 'slot ',00
m_pnext  asc 'Save, then start GS Transporter again: disk and network change then.',00
m_pnsaved asc 'Saved in GST.CONFIG. The disk and the network change at the next start.',00
m_pnserr asc 'GST.CONFIG could not be written. GS/OS error $',00
m_ab1    asc 'GS Transporter 0.8 - the PC Transporter under GS/OS',00
m_ab2    asc '(C) 2026 Michele Di Paola',00
m_ab3    asc 'MIT License - github.com/Micheledipaola/pct-tools',00
m_ab4    asc 'Runs MS-DOS on the Applied Engineering PC Transporter on an Apple',00
m_ab5    asc 'IIgs, in place of AEPC.SYSTEM: hard disk, screen, keyboard, mouse,',00
m_ab6    asc 'clock, shared folders (PRODRIVE) and the network (Ether + PCTPKT).',00
m_ab7    asc 'Thanks to Applied Engineering for the PC Transporter, to R. Belmont',00
m_ab8    asc 'and Peter Ferrie for its emulation in MAME, to portwally for',00
m_ab9    asc 'EmuBuddy, to Daniel Hepper for font8x8 (public domain, the screen',00
m_ab9b   asc 'font) and to Michael Brutman for mTCP; and to the whole wonderful',00
m_ab11   asc 'Apple II community, which tirelessly uses and builds hardware and',00
m_ab12   asc 'software for computers that should have been gone last century,',00
m_ab13   asc 'and instead still show how much they had, and have, to give.',00
m_ab14   asc ' ',00
m_ab15   asc 'Apple II Forever!',00
m_ab10   asc 'Esc: back to the PC.   Any other key: back to Settings.',00
