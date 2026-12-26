* ---------------- shared folders: AE's mailbox (ports 028-02A) ----------------
* A PC program (PRODRIVE, TRANSFER, PCTQUIT) puts the linear address of a
* command block in ports 02A (low), 029 and 028 (high, bit 7 = go). The
* command byte is a ProDOS MLI call number; PCT.GS answers it with GS/OS
* calls, so the files can be on any volume GS/OS reads (ProDOS, HFS, ...).
* The status goes to byte 0 of the block, then port 028 is cleared.
* Block layouts (as AEPC.SYSTEM 2.04 reads them):
*   C0 CREATE    type, date (2), time (2), path      -> status
*   C1 DESTROY   path
*   C4 GET_FILE_INFO path   -> 1: type, aux (2), blocks used (2)
*   C5 ON_LINE              -> 1: 256 bytes, 16 per volume
*   C6 SET_PREFIX path      C7 GET_PREFIX -> 1: the prefix
*   C8 OPEN      path (one file or directory at a time)
*   CA READ, CB WRITE  count (3), PC address (3), high byte first
*                       -> 7: bytes moved (3), high byte first
*   CC CLOSE     AE quit (leaves PCT.GS)
* Paths are C strings. A directory is opened as ProDOS directory blocks
* made from GetDirEntry, so PRODRIVE lists HFS folders too. A name that
* is not a valid ProDOS name (longer than 15, spaces, ...) is shown as
* NAM~hhhh.EXT and found again by that name. hhhh comes from the whole name
* (synth), not from its place in the folder: HFS keeps its folders in
* alphabetical order, so places change with every new file. Two names with
* the same hhhh (very rare) are refused, never taken one for the other.
* GS/OS gets the paths with ':' between names: an HFS name may have a '/'.

MBP      = $20                  ; dp: long pointer to the data being copied
MBD      = $24                  ; dp: long pointer to the directory image
MBH      = $28                  ; dp: handle of the directory image

         mx %00
mbpoll   php
         sei
         jsr claim
         sep #$20
         ldal DUALRAM+$28
         sta mb_lin+2
         ldal DUALRAM+$29
         sta mb_lin+1
         ldal DUALRAM+$2A
         sta mb_lin
         rep #$20
         plp
         lda mb_lin+2
         and #$0080
         bne :go
         rts
:go      lda mb_lin+2
         and #$000F
         sta mb_lin+2
         jsr mbread
         stz mb_st
         lda mbuf
         and #$00FF
         sta mb_cmd
         ldx #0
:find    lda mbtab,x
         beq :unk
         cmp mb_cmd
         beq :hit
         inx
         inx
         inx
         inx
         bra :find
:hit     jsr (mbtab+2,x)
         bra :end
:unk     lda #$F2
         sta mb_st
:end     jsr mbdone
         inc nmb
         rts

mbtab    dw $C0,mbcreate
         dw $C1,mbdestroy
         dw $C4,mbinfo
         dw $C5,mbonline
         dw $C6,mbsetpfx
         dw $C7,mbgetpfx
         dw $C8,mbopen
         dw $CA,mbread_c
         dw $CB,mbwrite_c
         dw $CC,mbclose
         dw $AE,mbquit
         dw $A0,mbhello         ; PCT.GS's own commands (AEPC: error $F2)
         dw $A1,mbshare
         dw $CE,mbmark
         dw $D0,mbseteof
         dw $C2,mbrename
         dw 0

* the card pointer = block address + A
mbptr    clc
         adc mb_lin
         sep #$20
         stal PTR0
         xba
         stal PTR1
         lda mb_lin+2
         adc #0
         stal PTR2
         rep #$20
         rts

* the first 300 bytes of the block -> mbuf
mbread   php
         sei
         jsr claim
         lda #0
         jsr mbptr
         ldx #0
         sep #$20
:l       ldal PDATA
         sta mbuf,x
         inx
         cpx #300
         bcc :l
         rep #$20
         plp
         rts

* mbuf + mb_off, mb_len bytes -> the block at the same offset
mbwrite  lda mb_len
         beq :r
         php
         sei
         jsr claim
         lda mb_off
         jsr mbptr
         ldx mb_off
         ldy mb_len
         sep #$20
:l       lda mbuf,x
         stal PDATA
         inx
         dey
         bne :l
         rep #$20
         plp
:r       rts

* status -> byte 0, then port 028 cleared: the PC may go on
mbdone   php
         sei
         jsr claim
         lda #0
         jsr mbptr
         sep #$20
         lda mb_st
         stal PDATA
         lda #0
         stal DUALRAM+$28
         rep #$20
         plp
         rts

* ---- the commands ----
mbcreate ldx #6
         jsr mkpath
         bcc *+5
         jmp mberr
         lda mbuf+1
         and #$00FF
         sta cr_type
         ldx #1                 ; type $0F: a folder (PCT.GS only; AEPC
         cmp #$0F               ; would make a file of that type)
         bne :st
         ldx #$0D
:st      stx cr_stor
         GSOS $2001;crp         ; CreateGS
         bcc *+5
         jmp mberr
         rts
mberr    and #$00FF
         sta mb_st
         rts

mbdestroy ldx #1
         jsr mkpath
         bcc *+5
         jmp mberr
         GSOS $2002;dsp         ; DestroyGS
         bcc *+5
         jmp mberr
* PRODRIVE replaces a file with DESTROY and CREATE of the same path: a
* made-up name is kept with the real one, for the CREATE (mapcomp)
         stz ds_comp
         lda mp_map
         cmp mp_comp
         bne :r
         sta ds_comp
         ldx #0
:c       lda mb_path,x
         sta ds_path,x
         inx
         inx
         cpx #258
         bcc :c
:r       rts

mbinfo   ldx #1
         jsr mkpath
         bcc *+5
         jmp mberr
         jsr gfinfo
         bcc *+5
         jmp mberr
         lda gf_type
         sta mbuf+1
         lda gf_aux
         sta mbuf+2
         lda gf_blocks
         sta mbuf+4
         lda gf_stor            ; a volume: total and used from Volume
         cmp #$0F
         bne :w
         jsr volfind
         bcs :w
         lda vl_total+2         ; more than 65535 blocks (HFS): 65535, and
         beq :t                 ; as many free as there are, up to that
         lda #$FFFF
         sta vl_total
:t       lda vl_free+2
         beq :fr
         lda #$FFFF
         sta vl_free
:fr      lda vl_total
         sta mbuf+2
         sec
         sbc vl_free
         sta mbuf+4
:w       lda #1
         sta mb_off
         lda #5
         sta mb_len
         jmp mbwrite

* the device holding the volume mb_path ("/NAME"): its block counts in
* vl_total and vl_free. C set if none.
volfind  lda #1
         sta di_num
:dev     GSOS $202C;dip         ; DInfoGS
         bcs :r
         GSOS $2008;volp        ; VolumeGS (device name -> volume name)
         bcs :next
         lda vn_len             ; ":NAME" against "/NAME"
         cmp mb_path
         bne :next
         ldx #1
         sep #$20
:c       cpx mb_path
         bcs :hit
         lda vn_txt,x
         jsr upper
         sta vf_c
         lda mb_path+2,x
         jsr upper
         cmp vf_c
         bne :ne
         inx
         bra :c
:hit     rep #$20
         clc
         rts
:ne      rep #$20
:next    inc di_num
         bra :dev
:r       rts

* GetFileInfo of mb_path
gfinfo   GSOS $2006;gfp         ; GetFileInfoGS
         rts

mbsetpfx ldx #1
         jsr mkpath
         bcc *+5
         jmp mberr
         jsr gfinfo
         bcc *+5
         jmp mberr
         lda gf_type
         cmp #$0F
         beq :ok
         lda #$4B               ; not a directory
         jmp mberr
:ok      ldx #0
         sep #$20
:c       cpx mb_path
         bcs :d
         lda mb_path+2,x
         sta mb_pfx+2,x
         inx
         cpx #120
         bcc :c
:d       lda #':'
         sta mb_pfx+2,x
         inx
         rep #$20
         stx mb_pfx
         rts

mbgetpfx ldx #0
         sep #$20
:c       cpx mb_pfx
         bcs :d
         lda mb_pfx+2,x
         cmp #':'               ; the PC's separator is '/'
         bne :p
         lda #'/'
:p       sta mbuf+1,x
         inx
         bra :c
:d       lda #0
         sta mbuf+1,x
         rep #$20
         inx
         stx mb_len
         lda #1
         sta mb_off
         jmp mbwrite

mbopen   jsr mbshut
         ldx #1
         jsr mkpath
         bcs :e
         jsr gfinfo
         bcs :e
         lda gf_type
         cmp #$0F
         bne :file
         jsr dirsynth
         bcs :e
         lda #1
         sta mb_open
         rts
:file    GSOS $2010;mop         ; OpenGS
         bcs :e
         lda mop_ref
         sta mb_ref
         lda #2
         sta mb_open
         rts
:e       jmp mberr

mbclose  jsr mbshut
         rts

* close what is open (file or directory image)
mbshut   lda mb_open
         beq :r
         cmp #2
         beq :f
         pei MBH+2              ; the directory image
         pei MBH
         TOOL $1002             ; DisposeHandle
         bra :z
:f       lda mb_ref
         sta mcl_ref
         GSOS $2014;mclp        ; CloseGS
:z       stz mb_open
:r       rts

mbquit   lda #1
         sta mb_quit
         rts

* ---- PCT.GS's own commands: a PC program finds them with $A0 ----
* A1 SHARE      -> 1: the SHARE line of GST.CONFIG (C string, may be empty)
* A0 HELLO      -> 1: version, 2: what is there (bit 0 SET_MARK, 1 SET_EOF,
*                  2 RENAME, 3 CREATE of folders with type $0F)
* CE SET_MARK   position (3, high first): the open file's mark
* D0 SET_EOF    size (3, high first): the open file's size
* C2 RENAME     old path, new path (C strings; may move within a volume)
mbhello  lda #$0F04
         sta mbuf+1
         lda #1
         sta mb_off
         lda #2
         sta mb_len
         jmp mbwrite

mbshare  ldx #0
         lda shr_s              ; "OFF path X:": kept, not connected
         cmp #'OF'
         bne :on
         lda shr_s+2
         cmp #'F '
         bne :on
         lda #0
         sta mbuf+1
         inc
         sta mb_len
         sta mb_off
         jmp mbwrite
:on      sep #$20
:c       lda shr_s,x
         sta mbuf+1,x
         inx
         cmp #0
         bne :c
         rep #$20
         stx mb_len
         lda #1
         sta mb_off
         jmp mbwrite

* the 3 bytes at mbuf+1 (high first) -> mk_pos
mb3      lda mbuf+2
         xba
         sta mk_pos
         lda mbuf+1
         and #$00FF
         sta mk_pos+2
         rts

mbmark   jsr mb3
         lda mb_open
         cmp #2
         beq :f
         cmp #1
         beq :d
         lda #$43               ; nothing open
         jmp mberr
:d       lda mk_pos             ; the folder image
         cmp mb_dlen
         bcc :d1
         lda mb_dlen
:d1      sta mb_dpos
         rts
:f       lda mb_ref
         sta smk_ref
         lda mk_pos
         sta smk_pos
         lda mk_pos+2
         sta smk_pos+2
         GSOS $2016;smkp        ; SetMarkGS
         bcc :r
         jmp mberr
:r       rts

mbseteof jsr mb3
         lda mb_open
         cmp #2
         beq :f
         lda #$43
         jmp mberr
:f       lda mb_ref
         sta seof_ref
         lda mk_pos
         sta seof_pos
         lda mk_pos+2
         sta seof_pos+2
         GSOS $2018;seofp       ; SetEOFGS
         bcc :r
         jmp mberr
:r       rts

mbrename ldx #1                 ; the old path -> mb_path2
         jsr mkpath
         bcc :o
         jmp mberr
:o       ldx #0
:c       lda mb_path,x
         sta mb_path2,x
         inx
         inx
         cpx #258
         bcc :c
         ldx #1                 ; the new path follows the old one's 0
         sep #$20
:z       lda mbuf,x
         beq :zd
         inx
         cpx #290
         bcc :z
:zd      rep #$20
         inx
         jsr mkpath
         bcc :n
         jmp mberr
:n       GSOS $2004;chgp        ; ChangePathGS
         bcc :r
         jmp mberr
:r       rts

* READ (CA) and WRITE (CB)
mbread_c lda #1
         bra mbrw
mbwrite_c lda #0
mbrw     sta rw_rd
         lda mbuf+2             ; count, high byte first
         xba
         sta rw_left            ; (mid, lo) -> word
         lda mbuf+1
         and #$00FF
         sta rw_left+2
         lda mbuf+5
         xba
         sta rw_pc
         lda mbuf+4
         and #$00FF
         sta rw_pc+2
         stz rw_tot
         stz rw_tot+2
         lda mb_open
         bne :loop
         lda #$43               ; no file open
         sta mb_st
         jmp :end
:loop    lda rw_left
         ora rw_left+2
         bne :more
         jmp :end
:more    lda rw_left+2          ; n = min(left, 32768)
         bne :big
         lda rw_left
         cmp #$8000
         bcc :n
:big     lda #$8000
:n       sta rw_n
         lda mb_open
         cmp #1
         bne :file
* the directory image
         lda rw_rd
         bne :dr
         lda #$4E               ; writing a directory: access error
         jmp :err
:dr      lda mb_dlen
         sec
         sbc mb_dpos
         bne :av
         lda rw_tot
         ora rw_tot+2
         bne :x
         lda #$4C               ; end of file
         jmp :err
:x       jmp :end
:av      cmp rw_n
         bcs :dn
         sta rw_n
:dn      lda MBD
         clc
         adc mb_dpos
         sta MBP
         lda MBD+2
         sta MBP+2
         lda rw_n
         sta cp_len
         jsr cput
         lda mb_dpos
         clc
         adc rw_n
         sta mb_dpos
         lda rw_n
         sta rw_t
         bra :acc
* a file
:file    lda mb_ref
         sta mrw_ref
         lda 4                  ; the 32 KB buffer
         sta mrw_buf
         lda 6
         sta mrw_buf+2
         lda rw_n
         sta mrw_req
         stz mrw_req+2
         lda rw_rd
         beq :wr
         GSOS $2012;mrwp        ; ReadGS
         bcc :rok
         cmp #$4C               ; end of file after some bytes: no error
         bne :err
         lda mrw_tr
         beq :eof
:rok     lda 4
         sta MBP
         lda 6
         sta MBP+2
         lda mrw_tr
         sta cp_len
         jsr cput
         bra :got
:eof     lda #$4C
         bra :err
:wr      lda 4
         sta MBP
         lda 6
         sta MBP+2
         lda rw_n
         sta cp_len
         jsr cget
         GSOS $2013;mrwp        ; WriteGS
         bcs :err
:got     lda mrw_tr
         sta rw_t
:acc     lda rw_tot             ; total += t, left -= n
         clc
         adc rw_t
         sta rw_tot
         bcc :a1
         inc rw_tot+2
:a1      lda rw_left
         sec
         sbc rw_n
         sta rw_left
         bcs :a2
         dec rw_left+2
:a2      lda rw_t
         cmp rw_n
         bne :end               ; short: the end of the file
         jmp :loop
:err     and #$00FF
         sta mb_st
:end     lda rw_tot+2           ; bytes moved -> 7, high byte first
         sta mbuf+7
         lda rw_tot
         xba
         sta mbuf+8
         lda #7
         sta mb_off
         lda #3
         sta mb_len
         jmp mbwrite

* copy cp_len bytes between [MBP] and PC memory at rw_pc (which moves on):
* cput to the PC, cget from it. 256 bytes per interrupt-off piece.
cput     lda #0
         bra ccopy
cget     lda #1
ccopy    sta cp_dir
         ldy #0
:sect    cpy cp_len
         bcs :r
         php
         sei
         jsr claim
         tya
         clc
         adc rw_pc
         sep #$20
         stal PTR0
         xba
         stal PTR1
         lda rw_pc+2
         adc #0
         stal PTR2
         ldx #256
         lda cp_dir
         bne :g
:p       cpy cp_len
         bcs :e
         lda [MBP],y
         stal PDATA
         iny
         dex
         bne :p
         bra :e
:g       cpy cp_len
         bcs :e
         ldal PDATA
         sta [MBP],y
         iny
         dex
         bne :g
:e       rep #$20
         plp
         bra :sect
:r       lda rw_pc
         clc
         adc cp_len
         sta rw_pc
         bcc :x
         inc rw_pc+2
:x       rts

* ON_LINE: the volumes GS/OS has, 16 bytes each from byte 1
mbonline ldx #0
         lda #0
:z       sta mbuf+1,x
         inx
         inx
         cpx #256
         bcc :z
         stz ol_n
         lda #1
         sta di_num
:dev     GSOS $202C;dip         ; DInfoGS
         bcc *+5
         jmp :done
         GSOS $2008;volp        ; VolumeGS (device name -> volume name)
         bcs :next
         lda ol_n               ; record = mbuf+1 + n*16
         asl
         asl
         asl
         asl
         tax
         stx ol_x
         lda vn_len             ; name without the leading separator
         sta ol_len
         ldy #0
         sep #$20
         lda vn_txt
         cmp #':'
         beq :sk
         cmp #'/'
         bne :cp
:sk      iny
:cp      cpy ol_len
         bcs :cd
         lda vn_txt,y
         sta mbuf+2,x
         inx
         iny
         txa
         sec
         sbc ol_x
         cmp #15
         bcc :cp
:cd      txa
         sec
         sbc ol_x
         sta ol_len             ; name length
         lda ol_n               ; drive (bit 7) and slot (bits 4-6)
         lsr
         inc
         and #$07
         asl
         asl
         asl
         asl
         sta ol_u
         lda ol_n
         lsr
         ror
         and #$80
         ora ol_u
         ora ol_len
         ldx ol_x
         sta mbuf+1,x
         rep #$20
         inc ol_n
         lda ol_n
         cmp #15
         bcs :done
:next    inc di_num
         brl :dev
:done    lda #1
         sta mb_off
         lda #256
         sta mb_len
         jmp mbwrite

* ---- paths ----
* the C string at mbuf+X -> mb_path (GS/OS string), relative to the
* prefix unless it starts with '/'; NAM~hhhh components mapped back to
* the real names. C set with A = error.
mkpath   sep #$20
         mx %10
         ldy #$FFFF
         sty mp_map             ; no component mapped yet
         ldy #0
         stz mp_tilde
         lda mbuf,x
         cmp #'/'
         beq :abs
         phx
         ldx #0
:pp      cpx mb_pfx
         bcs :ppd
         lda mb_pfx+2,x
         sta mb_path+2,y
         inx
         iny
         bra :pp
:ppd     plx
:abs     sty mp_comp
:ch      lda mbuf,x
         beq :end
         cmp #'/'
         beq :sep
         cmp #'~'
         bne :st
         sta mp_tilde
:st      sta mb_path+2,y
         inx
         iny
         cpy #250
         bcc :ch
         rep #$20
         lda #$40               ; invalid path
         sec
         rts
         mx %10
:sep     jsr :fix
         bcs :err
         lda #':'
         sta mb_path+2,y
         iny
         inx
         sty mp_comp
         bra :ch
:end     jsr :fix
         bcs :err
         rep #$20
         mx %00
         sty mb_path
         clc
         rts
         mx %10
:err     rep #$20
         mx %00
         sec
         rts
         mx %10
:fix     lda mp_tilde
         bne :map
         clc
         rts
:map     stz mp_tilde
         sty mp_end
         phx
         rep #$20
         mx %00
         jsr mapcomp
         sep #$20
         mx %10
         plx
         ldy mp_end
         rts
         mx %00

* mb_path[mp_comp..mp_end) is a made-up name: look for the entry of the
* parent folder that gets that name and put its real name there. The whole
* folder is read: two entries with that name are an error, not the first.
* C set with A = error; mp_end = the new end.
mapcomp  stz mp_real
         lda mp_end
         sec
         sbc mp_comp
         sta mp_clen
         lda mp_comp            ; parent = mb_path up to the separator
         dec
         bne *+5                ; the volume list: nothing to map
         jmp :nf
         sta mp_par
         tax
         sep #$20
:c       dex
         lda mb_path+2,x
         sta mp_par+2,x
         cpx #0
         bne :c
         rep #$20
         GSOS $2010;mpop        ; OpenGS the parent
         bcc :o
         rts
:o       lda mpop_ref
         sta gde_ref
         sta mcl_ref
:next    lda #1
         sta gde_base
         sta gde_disp
         GSOS $201C;gdep        ; GetDirEntryGS
         bcs :eod
         jsr synth
         jsr syncmp
         bne :next
         lda mp_real
         bne :dup
         ldx #0                 ; found: its real name -> mp_real
:s       lda gd_len,x
         sta mp_real,x
         inx
         inx
         cpx #258
         bcc :s
         bra :next
:dup     GSOS $2014;mclp
         brl :nf
:eod     GSOS $2014;mclp        ; CloseGS
         lda mp_real
         bne :put
* not there: a CREATE of what was just destroyed gets its real name back
         lda mb_cmd
         cmp #$C0
         bne :nf
         lda ds_comp
         beq :nf
         cmp mp_comp
         bne :nf
         tax                    ; the same folder?
         sep #$20
:sf      dex
         lda ds_path+2,x
         cmp mb_path+2,x
         bne :nf8
         cpx #0
         bne :sf
         ldx ds_comp            ; the real name -> gd_txt, mp_real
         ldy #0
:g       cpx ds_path
         bcs :gd
         lda ds_path+2,x
         sta gd_txt,y
         sta mp_real+2,y
         inx
         iny
         bra :g
:gd      rep #$20
         sty gd_len
         sty mp_real
         jsr synth
         jsr syncmp
         bne :nf
:put     ldx mp_comp            ; the real name in its place
         ldy #0
         sep #$20
:rn      cpy mp_real
         bcs :rd
         lda mp_real+2,y
         sta mb_path+2,x
         inx
         iny
         cpx #250
         bcc :rn
         rep #$20               ; too long
         lda #$40
         sec
         rts
:rd      rep #$20
         stx mp_end
         lda mp_comp
         sta mp_map
         clc
         rts
:nf8     rep #$20
:nf      lda #$46               ; file not found
         sec
         rts

* is mb_syn the name at mb_path[mp_comp], mp_clen long? Z set: yes
syncmp   lda mb_syn
         and #$00FF
         cmp mp_clen
         bne :r
         ldx mp_comp
         ldy #0
         sep #$20
:c       lda mb_path+2,x
         jsr upper
         cmp mb_syn+1,y
         bne :n
         inx
         iny
         cpy mp_clen
         bcc :c
         rep #$20
         lda #0
         rts
:n       rep #$20
         lda #1
:r       rts

* the name an entry gets: gd_txt as it is if it is a valid ProDOS name,
* else NAM~hhhh.EXT: up to 3 letters or digits of it, 4 base-36 digits of
* two hashes of all of it (capitals and small letters alike), the extension.
* -> mb_syn (length byte, then the name)
synth    sep #$20
         mx %10
         ldx gd_len
         beq :mk
         cpx #16
         bcs :mk
         ldy #0
:v       lda gd_txt,y
         jsr upper
         sta mb_syn+1,y
         cpy #0
         beq :first
         cmp #'.'
         beq :vn
         jsr isalnum
         bcc :mk
         bra :vn
:first   jsr isalpha
         bcc :mk
:vn      iny
         cpy gd_len
         bcc :v
         tya
         sta mb_syn
         rep #$20
         mx %00
         rts
         mx %10
:mk      ldx #0                 ; the last dot (not the first char)
         stx sy_dot
         ldy #1
:d       cpy gd_len
         bcs :dd
         lda gd_txt,y
         cmp #'.'
         bne :dn
         sty sy_dot
:dn      iny
         bra :d
:dd      ldx sy_dot
         bne :hx
         ldx gd_len
:hx      stx sy_bend
         stz sy_h1              ; the hashes: h1 = h1 * 33 + c,
         stz sy_h1+1            ; h2 = (h2 rol 3 eor c) + h1
         stz sy_h2
         stz sy_h2+1
         stz sy_ch+1
         ldx #0
:h       cpx gd_len
         bcs :hd
         lda gd_txt,x
         jsr upper
         sta sy_ch
         rep #$20
         mx %00
         lda sy_h1
         asl
         asl
         asl
         asl
         asl
         clc
         adc sy_h1
         clc
         adc sy_ch
         sta sy_h1
         lda sy_h2
         asl
         adc #0
         asl
         adc #0
         asl
         adc #0
         eor sy_ch
         clc
         adc sy_h1
         sta sy_h2
         sep #$20
         mx %10
         inx
         bra :h
:hd      rep #$20
         mx %00
         lda sy_h1
         ldy #0
         jsr dig2
         lda sy_h2
         ldy #2
         jsr dig2
         sep #$20
         mx %10
         ldy #0
         ldx #0
:b       cpy sy_bend
         bcs :bd
         cpx #3
         bcs :bd
         lda gd_txt,y
         jsr upper
         jsr isalnum
         bcc :bs
         sta mb_syn+1,x
         inx
:bs      iny
         bra :b
:bd      cpx #0
         bne :t
         lda #'X'
         sta mb_syn+1
         inx
:t       lda #'~'
         sta mb_syn+1,x
         inx
         ldy #0
:t1      lda sy_c,y
         sta mb_syn+1,x
         inx
         iny
         cpy #4
         bcc :t1
         ldy sy_dot             ; the extension, up to 3 characters
         beq :fin
         stx sy_out
         lda #'.'
         sta mb_syn+1,x
         inx
         iny
         stz sy_ecnt
:e       cpy gd_len
         bcs :ed
         lda sy_ecnt
         cmp #3
         bcs :ed
         lda gd_txt,y
         jsr upper
         jsr isalnum
         bcc :es
         sta mb_syn+1,x
         inx
         inc sy_ecnt
:es      iny
         bra :e
:ed      lda sy_ecnt
         bne :fin
         ldx sy_out             ; no extension after all
:fin     txa
         sta mb_syn
         rep #$20
         mx %00
         rts

* A (mod 1296) -> two base-36 digits at sy_c+Y
dig2     cmp #1296
         bcc :k
         sbc #1296
         bra dig2
:k       ldx #0
:d       cmp #36
         bcc :v
         sbc #36
         inx
         bra :d
:v       jsr dig36
         sep #$20
         sta sy_c+1,y
         rep #$20
         txa
         jsr dig36
         sep #$20
         sta sy_c,y
         rep #$20
         rts

dig36    cmp #10
         bcc :n
         adc #'A'-11            ; (carry set)
         rts
:n       adc #'0'
         rts

         mx %10
upper    cmp #'a'
         bcc :r
         cmp #'z'+1
         bcs :r
         and #$DF
:r       rts
isalpha  cmp #'A'
         bcc :no
         cmp #'Z'+1
         bcs :no
         sec
         rts
:no      clc
         rts
isalnum  jsr isalpha
         bcs :r
         cmp #'0'
         bcc :no
         cmp #'9'+1
         bcs :no
         sec
:r       rts
:no      clc
         rts
         mx %00

* ---- a directory as ProDOS directory blocks ----
* mb_path (a folder) -> MBH/MBD, mb_dlen bytes: a header entry, then one
* 39-byte entry per item, 13 per 512-byte block. C set with A = error.
dirsynth lda #1
         sta mop_acc
         GSOS $2010;mop         ; OpenGS the folder
         stz mop_acc
         bcc :o
         rts
:o       lda mop_ref
         sta gde_ref
         sta mcl_ref
         stz gde_entry
         stz gde_base           ; base 0, displacement 0: how many entries
         stz gde_disp
         GSOS $201C;gdep
         lda gde_entry
         inc                    ; + the header
         ldx #0
:div     inx                    ; blocks = ceil(n / 13)
         sec
         sbc #13
         beq :dv
         bpl :div
:dv      cpx #120               ; at most 120 blocks (1559 items)
         bcc :dk
         ldx #120
:dk      stx sy_blocks
         txa
         xba
         asl
         sta mb_dlen
         pha                    ; NewHandle(mb_dlen, userID, locked+fixed)
         pha
         pea 0
         lda mb_dlen
         pha
         lda userid
         pha
         pea $C018
         pea 0
         pea 0
         TOOL $0902
         pla
         sta MBH
         pla
         sta MBH+2
         bcc :h
         GSOS $2014;mclp
         lda #$54               ; out of memory
         sec
         rts
:h       ldy #2
         lda [MBH],y
         sta MBD+2
         lda [MBH]
         sta MBD
         ldy #0                 ; clear it
         lda #0
:clr     sta [MBD],y
         iny
         iny
         cpy mb_dlen
         bcc :clr
         ldy #4                 ; the header entry
         lda #$E3
         sep #$20
         sta [MBD],y
         rep #$20
         ldy #5
         lda #$4944             ; "DIR"
         sta [MBD],y
         ldy #7
         lda #$0052
         sta [MBD],y
         ldy #4+$1F
         lda #$0D27             ; entry length 39, 13 per block
         sta [MBD],y
         lda sy_blocks          ; capacity: 13 per block - the header
         asl
         adc sy_blocks
         asl
         asl
         adc sy_blocks          ; *13
         dec
         sta sy_cap
         lda #4+39              ; the first item's place
         sta sy_off
         lda #1
         sta sy_slot
         stz sy_k
:item    lda sy_k
         cmp sy_cap
         bcs :end
         lda #1
         sta gde_base
         sta gde_disp
         GSOS $201C;gdep
         bcs :end
         jsr synth
         jsr dentry
         inc sy_k
         lda sy_off
         clc
         adc #39
         sta sy_off
         inc sy_slot
         lda sy_slot
         cmp #13
         bcc :item
         stz sy_slot            ; next block: entries from +4
         lda sy_off
         and #$FE00
         clc
         adc #512+4
         sta sy_off
         bra :item
:end     GSOS $2014;mclp
         stz mb_dpos
         clc
         rts

* one entry at MBD+sy_off from the GetDirEntry results and mb_syn
dentry   ldx #1                 ; storage type
         lda gde_type
         cmp #$0F
         bne :f
         ldx #$0D
         bra :s
:f       lda gde_flags
         bpl :sz
         ldx #5                 ; with a resource fork
         bra :s
:sz      lda gde_eof+2
         bne :t3
         lda gde_eof
         cmp #513
         bcc :s
         ldx #2
         bra :s
:t3      ldx #2                 ; sapling up to 128 KB, then tree
         cmp #2
         bcc :s
         ldx #3
:s       txa
         asl
         asl
         asl
         asl
         sep #$20
         ora mb_syn
         ldy sy_off
         sta [MBD],y
         ldx mb_syn             ; the name (length: one byte)
         stx sy_nlen
         stz sy_nlen+1
         ldx #0
:n       cpx sy_nlen
         bcs :nd
         iny
         lda mb_syn+1,x
         sta [MBD],y
         inx
         bra :n
:nd      lda gde_type
         ldy sy_off
         phy
         rep #$20
         tya
         clc
         adc #$10
         tay
         sep #$20
         lda gde_type
         sta [MBD],y            ; +10 type
         rep #$20
         iny
         iny
         iny                    ; +13 blocks used
         lda gde_blocks
         sta [MBD],y
         iny
         iny                    ; +15 eof (3)
         lda gde_eof
         sta [MBD],y
         iny
         iny
         sep #$20
         lda gde_eof+2
         sta [MBD],y
         rep #$20
         iny                    ; +18 created
         ldx #gde_cdt-gde_cdt
         jsr pdate
         sta [MBD],y
         iny
         iny
         lda pd_time
         sta [MBD],y
         iny
         iny                    ; +1C version, +1D min version
         iny
         iny                    ; +1E access
         sep #$20
         lda gde_access
         sta [MBD],y
         rep #$20
         iny                    ; +1F aux type
         lda gde_aux
         sta [MBD],y
         iny
         iny                    ; +21 modified
         ldx #gde_mdt-gde_cdt
         jsr pdate
         sta [MBD],y
         iny
         iny
         lda pd_time
         sta [MBD],y
         ply
         rts

* the GS/OS time record at gde_cdt+X -> A = ProDOS date, pd_time
pdate    lda gde_cdt+3,x        ; year since 1900
         and #$00FF
:y       cmp #100
         bcc :yk
         sbc #100
         bra :y
:yk      xba
         asl                    ; year << 9
         sta pd_time
         lda gde_cdt+5,x        ; month 0-11
         and #$00FF
         inc
         asl
         asl
         asl
         asl
         asl
         ora pd_time
         sta pd_tmp
         lda gde_cdt+4,x        ; day 0-30
         and #$00FF
         inc
         ora pd_tmp
         pha
         lda gde_cdt+2,x        ; hour
         and #$00FF
         xba
         sta pd_time
         lda gde_cdt+1,x        ; minute
         and #$00FF
         ora pd_time
         sta pd_time
         pla
         rts

* ---- data ----
mb_lin   adrl 0
mb_cmd   dw 0
mb_st    dw 0
mb_off   dw 0
mb_len   dw 0
mb_open  dw 0                   ; 0 nothing, 1 a directory image, 2 a file
mb_ref   dw 0
mb_quit  dw 0
mb_dlen  dw 0
mb_dpos  dw 0
nmb      dw 0
mp_tilde dw 0
mp_comp  dw 0
mp_end   dw 0
mp_clen  dw 0
mp_map   dw 0                   ; the last component mapped (its mp_comp)
ds_comp  dw 0                   ; what DESTROY took away: its component
rw_rd    dw 0
rw_left  adrl 0
rw_pc    adrl 0
rw_tot   adrl 0
rw_n     dw 0
rw_t     dw 0
cp_len   dw 0
cp_dir   dw 0
ol_n     dw 0
ol_x     dw 0
ol_len   dw 0
ol_u     dw 0
sy_dot   dw 0
sy_bend  dw 0
sy_out   dw 0
sy_ecnt  dw 0
sy_h1    dw 0
sy_h2    dw 0
sy_ch    dw 0
sy_c     ds 4
sy_blocks dw 0
sy_cap   dw 0
sy_off   dw 0
sy_slot  dw 0
sy_k     dw 0
sy_nlen  dw 0
pd_time  dw 0
pd_tmp   dw 0
mb_syn   ds 17
mk_pos   adrl 0
smkp     dw 3                   ; SetMarkGS
smk_ref  dw 0
         dw 0
smk_pos  adrl 0
seofp    dw 3                   ; SetEOFGS
seof_ref dw 0
         dw 0
seof_pos adrl 0
chgp     dw 2                   ; ChangePathGS
         adrl mb_path2
         adrl mb_path
mb_path2 dw 0
         ds 256
crp      dw 5                   ; CreateGS
         adrl mb_path
         dw $C3
cr_type  dw 0
         adrl 0
cr_stor  dw 1
dsp      dw 1                   ; DestroyGS
         adrl mb_path
gfp      dw 10                  ; GetFileInfoGS
         adrl mb_path
         dw 0
gf_type  dw 0
gf_aux   adrl 0
gf_stor  dw 0
         ds 16
         adrl 0
gf_eof   adrl 0
gf_blocks adrl 0
vf_c     dw 0
mop      dw 3                   ; OpenGS
mop_ref  dw 0
         adrl mb_path
mop_acc  dw 0
mpop     dw 3                   ; OpenGS of a parent folder
mpop_ref dw 0
         adrl mp_par
         dw 1
mclp     dw 1                   ; CloseGS
mcl_ref  dw 0
mrwp     dw 4                   ; ReadGS / WriteGS
mrw_ref  dw 0
mrw_buf  adrl 0
mrw_req  adrl 0
mrw_tr   adrl 0
gdep     dw 13                  ; GetDirEntryGS
gde_ref  dw 0
gde_flags dw 0
gde_base dw 0
gde_disp dw 0
         adrl gdbuf
gde_entry dw 0
gde_type dw 0
gde_eof  adrl 0
gde_blocks adrl 0
gde_cdt  ds 8
gde_mdt  ds 8
gde_access dw 0
gde_aux  adrl 0
dip      dw 2                   ; DInfoGS
di_num   dw 1
         adrl dibuf
volp     dw 4                   ; VolumeGS by device name
         adrl dibuf+2
         adrl vnbuf
vl_total adrl 0
vl_free  adrl 0
gdbuf    dw 260                 ; result buffers: size, then the string
gd_len   dw 0
gd_txt   ds 256
dibuf    dw 36
         dw 0
         ds 32
vnbuf    dw 260
vn_len   dw 0
vn_txt   ds 256
mb_pfx   dw 0
         ds 130
mp_par   dw 0
         ds 256
mb_path  dw 0
         ds 256
mp_real  dw 0
         ds 256
ds_path  dw 0
         ds 256
mbuf     ds 300
