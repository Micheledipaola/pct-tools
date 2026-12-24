* ---------------- Ether: a network card's registers as PC ports ----------------
* The same ports as the ETHER driver under AEPC, so PCTPKT runs unchanged:
*   300-30F  the 16 registers $C080+slot*16 .. +$F (read/write)
*   310-315  block transfer: PC linear address (lo, mid, hi), count (lo,
*            hi), register (0-15). Not routed: they stay in the dual-ported
*            RAM, where the transfer reads them.
*   316      read: the slot; write 1: register -> PC memory,
*            write 2: PC memory -> register
*   317      write 1: an exchange with the card begins, 0: it is over.
* The PC's disks may be on the same card (a CoGS serves network disks to
* GS/OS): a GS/OS call must not fall in the middle of the PC's exchange
* (ethgate), nor the PC's accesses in the middle of a GS/OS call (gs_busy:
* they wait).
* The slot comes from PCT.CONFIG ("ETHER 4"). Without it the ports are not
* routed and PCTPKT reports no driver.

         mx %11
ethwr    lda acc_port
         cmp #$16
         beq ethblk
         cmp #$17
         beq :hold
         and #$0F
         ora eth_io
         tax
         lda acc_val
         stal $E0C000,x
         rts
:hold    lda acc_val
         sta eth_hold
         rep #$20
         lda tnow
         sta eth_ht
         sep #$20
         rts

ethrd    lda acc_port
         cmp #$16
         beq :slot
         cmp #$17
         beq :hold
         and #$0F
         ora eth_io
         tax
         ldal $E0C000,x
         rts
:slot    lda eth_slot
         rts
:hold    lda eth_hold
         rts
         mx %00

* before GS/OS calls: carry set = not now, the PC is in an exchange with
* the card (at most two seconds, then it is taken as lost). Clear: gs_busy
* is on, and the caller turns it off when it has finished
ethgate  php
         sei
         lda eth_hold
         and #$00FF
         beq :ok
         lda tnow
         sec
         sbc eth_ht
         cmp #120
         bcs :ok
         plp
         sec
         rts
:ok      stz eth_hold
         lda #1
         sta gs_busy
         plp
         clc
         rts
         mx %11

* port 316 written: a block transfer, from inside the card's service
ethblk   lda acc_val
         sta eth_cmd
         ldal DUALRAM+$310
         stal PTR0
         ldal DUALRAM+$311
         stal PTR1
         ldal DUALRAM+$312
         stal PTR2
         ldal DUALRAM+$315
         and #$0F
         ora eth_io
         sta eth_reg
         rep #$30
         mx %00
         ldal DUALRAM+$313
         tay
         ldx eth_reg
         sep #$20
         mx %10
         lda eth_cmd
         cmp #1
         beq :rd
         cmp #2
         beq :wr
         bra :done
:rd      cpy #0
         beq :done
:rl      ldal $E0C000,x
         stal PDATA
         dey
         bne :rl
         bra :done
:wr      cpy #0
         beq :done
:wl      ldal PDATA
         stal $E0C000,x
         dey
         bne :wl
:done    sep #$30
         mx %11
         rts
         mx %00

eth_slot dw 0
eth_hold dw 0
eth_ht   dw 0
gs_busy  dw 0
eth_io   dw 0
eth_cmd  dw 0
eth_reg  dw 0

* ---------------- PCT.CONFIG ----------------
* A text file next to PCT.GS, one setting per line (# starts a comment):
*   DISK /VOLUME/FOLDER/MSDOSVOL    the PC's hard disk image
*   ETHER 4                          the slot of the network card
*   EMS 1024 [LOW]                   expanded memory in KB (see ems.s)
*   COMPOSITE AUTO                   CGA composite colours: OFF, AUTO, ON
*   VIDEO SHR                        the PC's picture: SHR, SWITCH, AUTO
cfgread  lda 4                  ; read it into the 32 KB buffer
         sta cfr_buf
         lda 6
         sta cfr_buf+2
         GSOS $2010;cfop        ; OpenGS GST.CONFIG, next to the program
         bcc :op
         lda #cfname1           ; or in the startup disk's GST folder:
         sta cfop+4             ; then the panel saves it there too
         GSOS $2010;cfop
         bcs :old
         ldx #0
         sep #$20
:cp      lda cfname1,x
         sta cfname,x
         inx
         cpx #cfname0-cfname1
         bcc :cp
         rep #$20
         lda #cfname
         sta cfop+4
         bra :op
:old     lda #cfname0           ; not there: the old PCT.CONFIG
         sta cfop+4
         GSOS $2010;cfop
         php
         lda #cfname            ; saving always writes GST.CONFIG
         sta cfop+4
         plp
         bcs :r
:op
         lda cfop_ref
         sta cfr_ref
         sta cfc_ref
         GSOS $2012;cfrp        ; ReadGS
         GSOS $2014;cfcp        ; CloseGS
         lda cfr_tr
         sta cf_len
         jsr cfparse
         inc cf_found
:r       lda eth_slot           ; the panel starts from these
         sta cf_eth
         lda eth_slot           ; register base: $80 + slot * 16
         asl
         asl
         asl
         asl
         ora #$80
         sta eth_io
         rts

cfparse  sep #$20
         mx %10
         ldy #0
:line    cpy cf_len
         bcc *+5
         jmp :done
         jsr cfsp
         ldx #0
         jsr cfkw
         bcc *+5
         jmp :eth
         ldx #kw_disk2-kwtab    ; DISK2 before DISK
         jsr cfkw
         bcc *+5
         jmp :disk2
         ldx #kw_disk-kwtab
         jsr cfkw
         bcc *+5
         jmp :disk
         stz cf_snd
         ldx #kw_spk2-kwtab
         jsr cfkw
         bcc *+5
         jmp :spk
         inc cf_snd
         ldx #kw_adl-kwtab
         jsr cfkw
         bcc *+5
         jmp :spk
         ldx #kw_prn-kwtab
         jsr cfkw
         bcc *+5
         jmp :prn
         ldx #kw_fa-kwtab
         jsr cfkw
         bcc :nfa
         ldx #0
         jmp :fl
:nfa     ldx #kw_fb-kwtab
         jsr cfkw
         bcc :nfb
         ldx #fdpb-fdpa
         jmp :fl
:nfb     ldx #kw_com-kwtab
         jsr cfkw
         bcc :sk0
         jmp :com
:sk0     ldx #kw_ems-kwtab
         jsr cfkw
         bcc :sk1
         jmp :ems
:sk1     ldx #kw_share-kwtab    ; SHARE path [X:]: for PRODRIVE /S
         jsr cfkw
         bcc :sk1w
         jsr cfsp
         ldx #0
:sh      cpy cf_len
         bcs :shd
         lda [4],y
         cmp #13
         beq :shd
         cmp #10
         beq :shd
         sta shr_s,x
         inx
         iny
         cpx #110
         bcc :sh
:shd     cpx #0                 ; no trailing spaces
         beq :she
         lda shr_s-1,x
         cmp #' '
         bne :she
         dex
         bra :shd
:she     stz shr_s,x
         jmp :skip
:sk1w    ldx #kw_video-kwtab
         jsr cfkw
         bcc :sk1v
         jsr cfsp               ; VIDEO SHR / SWITCH / AUTO
         ldx #kw_switch-kwtab
         jsr cfkw
         bcc :vi1
         lda #1
         sta vid_cfg
         jmp :skip
:vi1     ldx #kw_auto-kwtab
         jsr cfkw
         bcc :vi2
         lda #2
         sta vid_cfg
         jmp :skip
:vi2     stz vid_cfg            ; SHR (or anything else)
         jmp :skip
:sk1v    ldx #kw_comp-kwtab
         jsr cfkw
         bcc :sk2
         jsr cfsp               ; COMPOSITE OFF / AUTO / ON
         ldx #kw_off-kwtab
         jsr cfkw
         bcc :cp1
         stz comp_on
         jmp :skip
:cp1     ldx #kw_auto-kwtab
         jsr cfkw
         bcc :cp2
         lda #1
         sta comp_on
         jmp :skip
:cp2     ldx #kw_on-kwtab
         jsr cfkw
         bcc :sk2
         lda #2
         sta comp_on
:sk2     jmp :skip
:ems     jsr cfsp               ; EMS n (KB) [LOW] / EMS AUTO / EMS OFF
         ldx #kw_auto-kwtab
         jsr cfkw
         bcc :emn
         rep #$20
         lda #$FFFF
         sta ems_kb
         sep #$20
         jmp :skip
:emn     jsr cfnum
         rep #$20
         lda cf_num
         sta ems_kb
         sep #$20
         jsr cfsp
         ldx #kw_low-kwtab
         jsr cfkw
         bcc :em2
         lda #1
         sta ems_low
:em2     jmp :skip
:prn     jsr cfsp               ; PRINTER OFF / PORT1 [baud] / a file
         ldx #kw_off-kwtab
         jsr cfkw
         bcc :p1
         stz lp_mode
         jmp :skip
:p1      ldx #kw_port1-kwtab
         jsr cfkw
         bcc :p2
         lda #2
         sta lp_mode
         jsr cfsp
         jsr cfnum
         rep #$20
         lda cf_num
         beq :p1d
         sta lp_baud
:p1d     sep #$20
         jmp :skip
:p2      lda #1
         sta lp_mode
         ldx #0
:pc      cpy cf_len
         bcs :pd
         lda [4],y
         cmp #13
         beq :pd
         cmp #10
         beq :pd
         sta lpp_s,x
         inx
         iny
         cpx #100
         bcc :pc
:pd      cpx #0
         beq :pz
         lda lpp_s-1,x
         cmp #' '
         bne :pz
         dex
         bra :pd
:pz      cpx #0
         bne :pk
         jmp :skip
:pk      stx lp_path
         jmp :skip
:fl      stx cf_t               ; FLOPPYA / FLOPPYB path -> fdpa / fdpb
         jsr cfsp
         ldx cf_t
:flc     cpy cf_len
         bcs :fld
         lda [4],y
         cmp #13
         beq :fld
         cmp #10
         beq :fld
         sta fdpa+2,x
         inx
         iny
         bra :flc
:fld     cpx cf_t               ; no trailing spaces
         beq :flz
         lda fdpa+1,x
         cmp #' '
         bne :flz
         dex
         bra :fld
:flz     rep #$20
         txa
         sec
         sbc cf_t
         ldx cf_t
         sta fdpa,x
         sep #$20
         jmp :skip
:com     jsr cfsp               ; COM1 OFF / PORT2 / PORT1
         ldx #kw_off-kwtab
         jsr cfkw
         bcc :c1
         stz c1_on
         jmp :skip
:c1      ldx #kw_port1-kwtab
         jsr cfkw
         bcc :c2
         lda #1
         sta c1_ch
         sta c1_on
         jmp :skip
:c2      ldx #kw_port2-kwtab
         jsr cfkw
         bcs :c3
         jmp :skip
:c3      stz c1_ch
         lda #1
         sta c1_on
         jmp :skip
:spk     jsr cfsp               ; SPEAKER OFF, ADLIB OFF
         cpy cf_len
         bcc *+5
         jmp :done
         lda [4],y
         jsr upper
         cmp #'O'
         beq *+5
         jmp :skip
         iny
         cpy cf_len
         bcc *+5
         jmp :done
         lda [4],y
         jsr upper
         cmp #'F'
         beq *+5
         jmp :skip
         lda cf_snd
         bne :adl
         inc spk_off
         brl :skip
:adl     inc adl_off
         brl :skip
:eth     jsr cfsp
         cpy cf_len
         bcc *+5
         jmp :done
         lda [4],y
         cmp #'1'
         bcc :skip
         cmp #'8'
         bcs :skip
         and #$07
         sta eth_slot
         bra :skip
:disk    jsr cfsp
         ldx #0
:dc      cpy cf_len
         bcs :dd
         lda [4],y
         cmp #13
         beq :dd
         cmp #10
         beq :dd
         sta hdn_s,x
         inx
         iny
         cpx #100
         bcc :dc
:dd      cpx #0                 ; no trailing spaces
         beq :skip
         lda hdn_s-1,x
         cmp #' '
         bne :ds
         dex
         bra :dd
:ds      stx hdname
         bra :skip
:disk2   jsr cfsp
         ldx #0
:d2c     cpy cf_len
         bcs :d2d
         lda [4],y
         cmp #13
         beq :d2d
         cmp #10
         beq :d2d
         sta hd2n_s,x
         inx
         iny
         cpx #100
         bcc :d2c
:d2d     cpx #0
         beq :d2s
         lda hd2n_s-1,x
         cmp #' '
         bne :d2s
         dex
         bra :d2d
:d2s     stx hd2name
:skip    cpy cf_len             ; on to the next line
         bcs :done
         lda [4],y
         iny
         cmp #13
         bne *+5
         jmp :line
         cmp #10
         bne *+5
         jmp :line
         bra :skip
:done    rep #$20
         mx %00
         rts

         mx %10
* a decimal number at Y -> cf_num
cfnum    stz cf_num
         stz cf_num+1
:l       cpy cf_len
         bcs :r
         lda [4],y
         cmp #'0'
         bcc :r
         cmp #'9'+1
         bcs :r
         rep #$20
         and #$000F
         pha
         lda cf_num             ; * 10 + the digit
         asl
         sta cf_t
         asl
         asl
         clc
         adc cf_t
         clc
         adc 1,s
         sta cf_num
         pla
         sep #$20
         iny
         bra :l
:r       rts

cfsp     cpy cf_len
         bcs :r
         lda [4],y
         cmp #' '
         beq :n
         cmp #9
         bne :r
:n       iny
         bra cfsp
:r       rts

* the keyword at kwtab+X? (any case) C set and Y past it if so
cfkw     phy
:l       lda kwtab,x
         beq :hit
         sta cf_c
         cpy cf_len
         bcs :no
         lda [4],y
         jsr upper
         cmp cf_c
         bne :no
         inx
         iny
         bra :l
:no      ply
         clc
         rts
:hit     plx
         sec
         rts
         mx %00

kwtab    asc 'ETHER',00
kw_disk  asc 'DISK',00
kw_disk2 asc 'DISK2',00
kw_spk2  asc 'SPEAKER',00
kw_adl   asc 'ADLIB',00
kw_prn   asc 'PRINTER',00
kw_com   asc 'COM1',00
kw_fa    asc 'FLOPPYA',00
kw_fb    asc 'FLOPPYB',00
kw_off   asc 'OFF',00
kw_port1 asc 'PORT1',00
kw_port2 asc 'PORT2',00
kw_ems   asc 'EMS',00
kw_comp  asc 'COMPOSITE',00
kw_auto  asc 'AUTO',00
kw_on    asc 'ON',00
kw_low   asc 'LOW',00
kw_video asc 'VIDEO',00
kw_share asc 'SHARE',00
kw_shr   asc 'SHR',00
kw_switch asc 'SWITCH',00
cf_len   dw 0
cf_num   dw 0
cf_t     dw 0
cf_c     dw 0
cf_found dw 0
cf_snd   dw 0
shr_s    ds 112                 ; SHARE as written (none: empty)
cfop     dw 3
cfop_ref dw 0
         adrl cfname
         dw 1
cfname   strl '1:GST.CONFIG'
         ds 8                   ; (room for */GST/GST.CONFIG)
cfname1  strl '*/GST/GST.CONFIG'
cfname0  strl '1:PCT.CONFIG'          ; the old name, read if GST.CONFIG is not there
cfrp     dw 4
cfr_ref  dw 0
cfr_buf  adrl 0
         adrl 3072              ; up to 3 KB of settings and comments
cfr_tr   adrl 0
cfcp     dw 1
cfc_ref  dw 0
