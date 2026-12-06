* GS Transporter Tools - PC hard disk images: New Disk Image, Enlarge Disk.
* The same steps as tools/pcdisk.py (its reference, checked with mtools).
* A disk: 4 heads, 17 sectors, one partition from sector 17; up to 963
* cylinders (65484 sectors: the PC's 16-bit sector number). More than
* 32767 blocks: two ProDOS files, NAME and NAME.2, the second going on
* after the first (GS Transporter: DISK path + path.2).
* Files are made sparse: SetEOF first, then only what has data is written.

* direct page (the application's own)
FATO     = $40                  ; old FAT, long pointer
FATN     = $44                  ; new FAT
BUF      = $48                  ; 32 KB buffer
HTMP     = $4C

A_NEWSIZE = 3
A_ENSIZE = 4
A_DONE   = 5
A_ERR    = 6
A_TOOLONG = 7
A_NOTPC  = 8
A_SMALL  = 9
A_CFGOK  = 10
A_NOCFG  = 11
A_FULL   = 12
A_NOROOM = 13
CYL16    = 481                  ; 32708 blocks: one file
CYL24    = 722
CYL32    = 963
P1BLK    = 32767                ; blocks in the first file

* ---------------- New Disk Image ----------------
newdisk  stz nsubs
         lda #A_NEWSIZE
         jsr alert
         ldx #CYL16
         cmp #0
         beq :c
         ldx #CYL32
         cmp #1
         beq :c
         rts
:c       stx n_cyl
         lda #$1001             ; Save as...
         ldx #nm_new
         jsr putfile
         bcc :go
         rts
:go      jsr wait
         jsr memget
         bcs :err
         jsr nlay_new           ; the new disk's layout
         jsr mkparts            ; create and open the file(s)
         bcs :err
         jsr bufclr             ; the MBR
         jsr mbr_entry
         lda #0
         jsr nwrite1
         bcs :err
         jsr bufclr             ; the boot sector
         jsr bootnew
         lda #17
         jsr nwrite1
         bcs :err
         jsr bufclr             ; each FAT's first sector
         jsr fat01
         lda #18
         jsr nwrite1
         bcs :err
         lda n_spf
         clc
         adc #18
         jsr nwrite1
         bcs :err
         jsr closeall
         jsr memfree
         jsr arrow
         jmp done
:err     jmp failed

* ---------------- Enlarge Disk ----------------
enlarge  lda #$1002             ; Open...
         jsr getfile
         bcc :go
         rts
:go      jsr wait
         jsr memget
         bcc :m
         jmp failed
:m       jsr openold
         bcc :o
         jmp failed
:o       jsr readbpb            ; the old partition
         bcc :b
         jmp notpc
:b       jsr readfat            ; its FAT, and how much is in use
         bcc :b2
         jmp failed
:b2      jsr arrow
         jsr subold             ; *0 its name, *1 its size in MB, *2 in use
         lda #A_ENSIZE
         jsr alerts
         ldx #CYL24
         cmp #0
         beq :c
         ldx #CYL32
         cmp #1
         beq :c
         jsr closeall
         jmp memfree
:c       stx n_cyl
         jsr nlay_old           ; the same clusters, a longer FAT
         bcc :l
         jmp :why
:l       lda #$1003             ; Save as...
         ldx #nm_big
         jsr putfile
         bcc :p
         jsr closeall
         jmp memfree
:p       jsr room               ; enough room there? else nothing starts
         bcc :p1
         jsr closeall
         jsr memfree
         jmp noroom
:p1      jsr wait
         jsr mkparts
         bcc :p2
         jmp failed
:p2      jsr copyall
         bcc :ok
         jmp failed
:ok      jsr closeall
         jsr memfree
         jsr arrow
         jmp done
:why     pha                    ; not bigger (1) or clusters too small (2)
         jsr closeall
         jsr memfree
         jsr arrow
         pla
         cmp #2
         beq :sm
         jmp notpc2
:sm      jsr subold
         lda #A_SMALL
         jmp alerts

* ---- the new layout ----
* new disk: cluster size from its size, 1 reserved, 2 FATs, 512 root entries
nlay_new jsr ntotal
         lda #1
         ldx n_part
         cpx #16385
         bcc :s
         lda #2
         cpx #32769
         bcc :s
         lda #4
:s       sta g_spc
         lda #1
         sta g_res
         lda #2
         sta g_nfat
         lda #32
         sta g_rsec             ; 512 entries
         lda #512
         sta g_rootn
         lda #$F8
         sta g_media
         lda #17
         sta o_pstart
         jsr layout
         rts
* enlarge: the old disk's cluster size, reserved, FATs and root
nlay_old jsr ntotal
         lda n_tot
         cmp o_end              ; must be bigger than the old disk
         beq :nb
         bcs :1
:nb      lda #1
         sec
         rts
:1       lda o_pstart
         cmp #17                ; (our partitions start at 17)
         beq :2
         lda #1
         sec
         rts
:2       lda o_clus             ; clusters of one sector, more than
         cmp #32500             ; 32700: the FAT would pass 64 KB
         bcc :3
:sm      lda #2
         sec
         rts
:3       jsr layout
         lda n_clus
         cmp #32500
         bcs :sm
         cmp o_clus
         bcs :4
         lda #1
         sec
         rts
:4       clc
         rts
* n_tot = cylinders * 68; n_part = n_tot - 17 (sectors in the partition)
ntotal   lda n_cyl
         ldx #0
         stz n_tot
:m       lda n_tot
         clc
         adc n_cyl
         sta n_tot
         inx
         cpx #68
         bcc :m
         lda n_tot
         sec
         sbc #17
         sta n_part
         rts
* n_spf, n_bits, n_clus for n_part sectors with g_spc, g_res, g_nfat, g_rsec
layout   lda #1
         sta n_spf
:loop    lda n_spf              ; sectors used before the data
         ldx g_nfat
         stz lt
:f       clc
         adc lt
         sta lt
         lda n_spf
         dex
         bne :f
         lda lt
         sta n_fats
         clc
         adc g_res
         adc g_rsec
         sta n_data             ; (from the partition's start)
         lda n_part
         sec
         sbc n_data
         ldx g_spc              ; / cluster size (a power of two)
:d       cpx #2
         bcc :dd
         lsr
         pha
         txa
         lsr
         tax
         pla
         bra :d
:dd      sta n_clus
         ldx #16
         cmp #4085
         bcs :b
         ldx #12
:b       stx n_bits
         lda n_clus             ; bytes of FAT
         clc
         adc #2
         cpx #16
         bne :12
         asl
         bra :n
:12      sta lt                 ; * 1.5, rounded up
         lsr
         adc lt
:n       clc
         adc #511
         xba                    ; / 512
         and #$00FF
         lsr
         cmp n_spf
         beq :ok
         bcc :ok
         sta n_spf
         bra :loop
:ok      rts

* ---- files ----
* create NAME (and NAME.2) for n_tot sectors, sparse, and open them
mkparts  stz n_r2
         stz n_two
         stz n_made
         lda #P1BLK
         sta n_b1
         lda n_tot
         cmp #P1BLK+1
         bcc :one
         jsr name2              ; two files: NAME.2
         bcc :two2
         lda #A_TOOLONG
         jsr alert
         lda #0                 ; (no other message)
         sec
         rts
:two2    inc n_two
         bra :two
:one     lda n_tot
         sta n_b1
:two     lda #pathbuf+2         ; the first file
         sta crpath
         sta oppath
         lda pbank
         sta crpath+2
         sta oppath+2
         GSOS $2001;crparm      ; CreateGS
         bcs :e
         inc n_made
         GSOS $2010;opparm      ; OpenGS
         bcs :e
         lda opref
         sta n_r1
         lda n_b1               ; its length
         jsr seteof
         bcs :e
         lda n_tot
         cmp #P1BLK+1
         bcc :ok
         lda #path2+0
         sta crpath
         sta oppath
         GSOS $2001;crparm
         bcs :e
         GSOS $2010;opparm
         bcs :e
         lda opref
         sta n_r2
         lda n_tot
         sec
         sbc #P1BLK
         jsr seteof
         bcs :e
:ok      clc
         rts
:e       sec
         rts
* SetEOF of opref to A blocks
seteof   sta lt
         lda opref
         sta eofref
         lda lt                 ; bytes = blocks * 512
         xba
         asl
         and #$FE00
         sta eofpos
         lda lt
         asl
         xba
         and #$00FF
         sta eofpos+2
         GSOS $2018;eofparm     ; SetEOFGS
         rts
* path2 = the path + ".2"; C set if the name would pass 15 characters
name2    ldx pathbuf+2          ; length
         ldy #0                 ; the last name's length
:l       cpx #0
         beq :c
         lda pathbuf+3,x
         and #$00FF
         cmp #':'
         beq :c
         cmp #'/'
         beq :c
         iny
         dex
         bra :l
:c       cpy #14
         bcc :ok
         sec
         rts
:ok      ldx #0
         sep #$20
:cp      cpx pathbuf+2
         bcs :cd
         lda pathbuf+4,x
         sta path2+2,x
         inx
         bra :cp
:cd      lda #'.'
         sta path2+2,x
         lda #'2'
         sta path2+3,x
         rep #$20
         inx
         inx
         stx path2
         clc
         rts
closeall ldx #0                 ; our disk files (not CloseGS 0: that
:l       lda o_r1,x             ; would close our own resource fork too)
         beq :n
         sta clref
         phx
         GSOS $2014;clparm
         plx
         stz o_r1,x
:n       inx
         inx
         cpx #8
         bcc :l
         rts

* ---- the old disk ----
* open the chosen file (and NAME.2 if it is there), read only
openold  lda #pathbuf+2
         sta oppath
         lda pbank
         sta oppath+2
         lda #1
         sta opacc
         GSOS $2010;opparm
         bcs :e
         lda opref
         sta o_r1
         sta gepref
         GSOS $2019;gepparm     ; GetEOFGS: blocks in the first file
         bcs :e
         lda geppos+1
         lsr
         sta o_b1
         lda geppos+3
         lsr
         bcc :n
         lda o_b1
         ora #$8000
         sta o_b1
:n       stz o_r2
         jsr name2              ; NAME.2?
         bcs :ok
         lda #path2
         sta oppath
         GSOS $2010;opparm
         bcs :ok                ; (not there: one file)
         lda opref
         sta o_r2
:ok      lda #3
         sta opacc
         clc
         rts
:e       pha
         lda #3
         sta opacc
         pla
         sec
         rts
* MBR and boot sector of the old disk; C set if it is not a FAT partition
readbpb  lda #0
         jsr oread1
         bcc *+5
         jmp :no
         ldy #510
         lda [BUF],y
         cmp #$AA55
         beq *+5
         jmp :no
         ldy #446+8             ; the first partition's start
         lda [BUF],y
         sta o_pstart
         ldy #446+12
         lda [BUF],y
         clc
         adc o_pstart
         sta o_end              ; sectors to its end
         lda o_pstart
         jsr oread1
         bcc *+5
         jmp :no
         ldy #11
         lda [BUF],y
         cmp #512
         beq *+5
         jmp :no
         ldy #13
         lda [BUF],y
         and #$00FF
         bne *+5
         jmp :no
         sta g_spc
         ldy #14
         lda [BUF],y
         sta g_res
         ldy #16
         lda [BUF],y
         and #$00FF
         sta g_nfat
         bne *+5
         jmp :no
         ldy #17
         lda [BUF],y
         sta g_rootn
         lsr                    ; root sectors = entries / 16
         lsr
         lsr
         lsr
         sta g_rsec
         ldy #21
         lda [BUF],y
         and #$00FF
         sta g_media
         ldy #22
         lda [BUF],y
         sta o_spf
         beq :no
         ldy #19
         lda [BUF],y
         bne :t
         ldy #32
         lda [BUF],y
:t       sta o_tot
         lda o_spf              ; data starts after FATs and root
         ldx g_nfat
         stz lt
:f       clc
         adc lt
         sta lt
         lda o_spf
         dex
         bne :f
         lda lt
         sta o_fats
         clc
         adc g_res
         adc g_rsec
         sta o_data
         lda o_tot
         sec
         sbc o_data
         ldx g_spc
:d       cpx #2
         bcc :dd
         lsr
         pha
         txa
         lsr
         tax
         pla
         bra :d
:dd      sta o_clus
         ldx #16
         cmp #4085
         bcs :b
         ldx #12
:b       stx o_bits
         clc
         rts
:no      sec
         rts

* ---- room on the chosen volume ----
* C set if the volume of pathbuf has fewer free blocks than the copy
* writes: the sectors in use, the FATs and root, the files' index blocks
* and a margin. If GS/OS cannot tell, C clear (the copy is tried).
room     lda o_used             ; sectors in use
         ldx g_spc
:m       cpx #2
         bcc :md
         asl
         pha
         txa
         lsr
         tax
         pla
         bra :m
:md      sta lt
         lsr                    ; + index blocks (one per 256) and more
         lsr
         lsr
         lsr
         lsr
         lsr
         lsr
         clc
         adc lt
         adc n_fats
         adc g_rsec
         adc #16                ; MBR, boot, key blocks, margin
         bcc :n
         lda #$FFFF
:n       sta r_need
         ldx #0                 ; the volume's name: up to the second
         ldy #0                 ; separator (":VOL:NAME" -> ":VOL")
         sep #$20
:v       cpx pathbuf+2
         bcs :vd
         lda pathbuf+4,x
         cmp #':'
         beq :sep
         cmp #'/'
         bne :c
:sep     cpx #0
         bne :vd
:c       sta r_vol+2,x
         inx
         bra :v
:vd      rep #$20
         stx r_vol
         lda pbank
         sta r_gdn+4
         sta r_di+6
         sta r_vo+4
         sta r_vo+8
         GSOS $2020;r_gdn       ; GetDevNumber
         bcs :ok
         lda r_gdnum
         sta r_dinum
         GSOS $202C;r_di        ; DInfo: the device's name
         bcs :ok
         GSOS $2008;r_vo        ; Volume: its free blocks
         bcs :ok
         lda r_free+2
         bne :ok                ; (more than 65535 free: room enough)
         lda r_free
         cmp r_need
         bcc :no
:ok      clc
         rts
:no      sec
         rts
* "the copy needs *0 MB, there are *1 MB free; nothing was written"
noroom   jsr arrow
         lda #sub0
         sta subs
         lda #sub1
         sta subs+4
         lda pbank
         sta subs+2
         sta subs+6
         lda r_need
         clc
         adc #2047
         bcc :a
         lda #$FFFF
:a       xba
         and #$00FF
         lsr
         lsr
         lsr
         ldx #sub0
         jsr dec2
         lda r_free             ; MB free, rounded down
         xba
         and #$00FF
         lsr
         lsr
         lsr
         ldx #sub1
         jsr dec2
         inc nsubs
         lda #A_NOROOM
         jmp alerts
r_need   dw 0
r_gdn    dw 2
         adrl r_vol
r_gdnum  dw 0
r_di     dw 2
r_dinum  dw 0
         adrl r_dname
r_vo     dw 4
         adrl r_dname+2
         adrl r_vname
         adrl 0                 ; total blocks
r_free   adrl 0
r_vol    dw 0
         ds 34
r_dname  dw 36                  ; device name: buffer size, length, name
         dw 0
         ds 32
r_vname  dw 36
         dw 0
         ds 32

* ---- copying (Enlarge) ----
* the old FAT into FATO; o_used = clusters in use, o_need = MB they fill
readfat  lda o_pstart
         clc
         adc g_res
         sta io_lba
         lda o_spf
         sta io_cnt
         lda FATO
         sta io_buf
         lda FATO+2
         sta io_buf+2
         jsr oread
         bcc :1
         rts
:1       stz o_used
         lda #2
         sta cl_c
:l       lda o_clus
         clc
         adc #2
         cmp cl_c
         beq :d
         bcc :d
         jsr usedo
         bcc :n
         inc o_used
:n       inc cl_c
         bra :l
:d       lda o_used             ; sectors in use, then MB (rounded up)
         ldx g_spc
:m       cpx #2
         bcc :md
         asl
         pha
         txa
         lsr
         tax
         pla
         bra :m
:md      clc
         adc #2047+64           ; (+ FATs and root, roughly)
         bcc :mb
         lda #$FFFF
:mb      xba
         and #$00FF
         lsr
         lsr
         lsr
         sta o_need
         clc
         rts

copyall  jsr newfat             ; FATN from the old FAT (readfat)
         lda #0                 ; the MBR, with the new partition
         jsr oread1
         bcc :2
         rts
:2       jsr mbr_entry
         lda #0
         jsr nwrite1
         bcc :3
         rts
:3       lda o_pstart           ; the boot sector, with the new sizes
         jsr oread1
         bcc :4
         rts
:4       jsr bootfix
         lda #17
         jsr nwrite1
         bcc :5
         rts
:5       ldx #0                 ; the FATs
:fl      phx
         stx lt2
         lda n_spf
         stz lt
:fm      cpx #0
         beq :fx
         clc
         adc lt
         sta lt
         lda n_spf
         dex
         bra :fm
:fx      lda lt
         clc
         adc #17
         adc g_res
         sta io_lba
         lda n_spf
         sta io_cnt
         lda FATN
         sta io_buf
         lda FATN+2
         sta io_buf+2
         jsr nwrite
         plx
         bcc :fn
         rts
:fn      inx
         cpx g_nfat
         bcc :fl
         lda o_pstart           ; the root directory
         clc
         adc g_res
         adc o_fats
         sta io_lba
         lda g_rsec
         sta io_cnt
         jsr bufio
         jsr oread
         bcc :6
         rts
:6       lda #17
         clc
         adc g_res
         adc n_fats
         sta io_lba
         lda g_rsec
         sta io_cnt
         jsr bufio
         jsr nwrite
         bcc :7
         rts
:7       jmp clusters
* the clusters in use, in runs of up to 32 KB, to the same cluster numbers
clusters lda #2
         sta cl_c
:next    lda o_clus
         clc
         adc #2
         sta lt
         lda cl_c
         cmp lt
         bcc :look
         clc
         rts
:look    jsr usedo              ; in use?
         bcs :run
         inc cl_c
         bra :next
:run     lda cl_c               ; the run: as long as clusters are in use
         sta cl_s
         stz cl_n
         lda #64                ; sectors in 32 KB / cluster size
         ldx g_spc
:d       cpx #2
         bcc :dd
         lsr
         pha
         txa
         lsr
         tax
         pla
         bra :d
:dd      sta cl_max
:r       inc cl_n
         inc cl_c
         lda cl_n
         cmp cl_max
         bcs :go
         lda cl_c
         cmp lt
         bcs :go
         jsr usedo
         bcs :r
:go      lda cl_s               ; sectors from the data area: (s-2)*spc
         sec
         sbc #2
         ldx g_spc
:m       cpx #2
         bcc :md
         asl
         pha
         txa
         lsr
         tax
         pla
         bra :m
:md      sta cl_off
         lda cl_n               ; count * spc
         ldx g_spc
:m2      cpx #2
         bcc :m2d
         asl
         pha
         txa
         lsr
         tax
         pla
         bra :m2
:m2d     sta io_cnt
         sta cl_cnt
         lda o_pstart
         clc
         adc o_data
         adc cl_off
         sta io_lba
         jsr bufio
         jsr oread
         bcc :w
         rts
:w       lda #17
         clc
         adc n_data
         adc cl_off
         sta io_lba
         lda cl_cnt
         sta io_cnt
         jsr bufio
         jsr nwrite
         bcc :n2
         rts
:n2      jmp :next
* cluster cl_c in use on the old disk (not free, not bad)? C set if so
usedo    lda cl_c
         jsr fatget
         beq :no
         ldx o_bits
         cpx #16
         beq :16
         cmp #$0FF7
         beq :no
         sec
         rts
:16      cmp #$FFF7
         beq :no
         sec
         rts
:no      clc
         rts
* the new FAT from the old one: same entries, FAT12 marks made FAT16
newfat   jsr fatnclr
         lda #2
         sta cl_c
:l       lda o_clus
         clc
         adc #2
         sta lt
         lda cl_c
         cmp lt
         bcs :r
         jsr fatget
         beq :n
         ldx o_bits
         cpx #12
         bne :put
         ldx n_bits
         cpx #16
         bne :put
         cmp #$0FF8             ; end of chain
         bcc :b
         lda #$FFFF
         bra :put
:b       cmp #$0FF7             ; bad
         bne :put
         lda #$FFF7
:put     tax
         lda cl_c
         jsr fatput
:n       inc cl_c
         bra :l
:r       rts
* A = entry of the old FAT (FATO) -> A (Z if 0)
fatget   ldx o_bits
         cpx #16
         bne :12
         asl
         tay
         lda [FATO],y
         rts
:12      sta lt3
         lsr
         clc
         adc lt3
         tay
         lda [FATO],y
         ldx lt3
         pha
         txa
         lsr
         pla
         bcc :ev
         lsr
         lsr
         lsr
         lsr
         rts
:ev      and #$0FFF
         rts
* entry A of the new FAT (FATN) = X
fatput   stx lt3
         ldx n_bits
         cpx #16
         bne :12
         asl
         tay
         lda lt3
         sta [FATN],y
         rts
:12      sta lt4
         lsr
         clc
         adc lt4
         tay
         lda lt4
         lsr
         bcc :ev
         lda [FATN],y           ; odd: the top 12 bits
         and #$000F
         sta lt4
         lda lt3
         asl
         asl
         asl
         asl
         ora lt4
         sta [FATN],y
         rts
:ev      lda [FATN],y           ; even: the low 12 bits
         and #$F000
         sta lt4
         lda lt3
         and #$0FFF
         ora lt4
         sta [FATN],y
         rts
* FATN all zero, then entries 0 and 1
fatnclr  lda n_spf
         xba
         asl                    ; bytes
         tay
         lda #0
:z       dey
         dey
         sta [FATN],y
         bne :z
         cpy #0
         bne :z
fat01i   lda g_media
         ora #$FF00
         tax
         lda n_bits
         cmp #16
         beq :16
         txa
         and #$0FFF
         tax
:16      lda #0
         jsr fatput
         ldx #$FFFF
         lda #1
         jmp fatput
* the first sector of a new, empty FAT (in BUF)
fat01    lda BUF
         sta FATN
         lda BUF+2
         sta FATN+2
         jmp fat01i

* ---- sectors ----
* the MBR's partition entry for n_tot sectors (in BUF, kept otherwise)
mbr_entry ldy #446
         lda #$0180             ; active, head 1... (CHS of sector 17)
         sta [BUF],y
         ldy #448
         lda #$0001             ; sector 1, cylinder 0
         sta [BUF],y
         lda n_tot              ; the end's CHS
         dec
         jsr chs
         ldy #450
         lda #$04               ; FAT16 (or 1: FAT12)
         ldx n_bits
         cpx #16
         beq :t
         lda #$01
:t       sep #$20
         sta [BUF],y
         iny
         lda chs_h
         sta [BUF],y
         iny
         lda chs_s
         sta [BUF],y
         iny
         lda chs_c
         sta [BUF],y
         rep #$20
         ldy #454
         lda #17
         sta [BUF],y
         ldy #456
         lda #0
         sta [BUF],y
         ldy #458
         lda n_part
         sta [BUF],y
         ldy #460
         lda #0
         sta [BUF],y
         ldy #462               ; no other partitions
:z       sta [BUF],y
         iny
         iny
         cpy #510
         bcc :z
         lda #$AA55
         sta [BUF],y
         rts
* A = sector -> chs_h, chs_s, chs_c (BIOS form)
chs      ldx #0
:c       cmp #68
         bcc :h
         sbc #68
         inx
         bra :c
:h       stx chs_cy
         ldx #0
:hh      cmp #17
         bcc :s
         sbc #17
         inx
         bra :hh
:s       inc
         sta lt
         stx chs_h
         lda chs_cy
         lsr
         lsr
         and #$00C0
         ora lt
         sta chs_s
         lda chs_cy
         and #$00FF
         sta chs_c
         rts
* the old boot sector (in BUF) with the new partition's sizes
bootfix  ldy #19
         lda n_part
         sta [BUF],y
         ldy #32
         lda #0
         sta [BUF],y
         ldy #34
         sta [BUF],y
         ldy #22
         lda n_spf
         sta [BUF],y
         ldy #38                ; extended boot record: its FAT name
         lda [BUF],y
         and #$00FF
         cmp #$29
         bne :r
         jsr fsname
:r       rts
* "FAT16   " or "FAT12   " at 54
fsname   ldy #54
         lda #$4146             ; "FA"
         sta [BUF],y
         ldy #56
         lda #$3154             ; "T1"
         sta [BUF],y
         ldy #58
         lda #$2036             ; "6 "
         ldx n_bits
         cpx #16
         beq :e
         lda #$2032             ; "2 "
:e       sta [BUF],y
         ldy #60
         lda #$2020
         sta [BUF],y
         rts
* a boot sector for an empty disk (BUF zeroed): it only says there is no system
bootnew  ldx #0
         ldy #0
:c       lda bootimg,x          ; jump, name, the code and the message
         sta [BUF],y
         inx
         inx
         iny
         iny
         cpy #bootend-bootimg
         bcc :c
         ldy #11                ; the BPB
         lda #512
         sta [BUF],y
         sep #$20
         ldy #13
         lda g_spc
         sta [BUF],y
         rep #$20
         ldy #14
         lda g_res
         sta [BUF],y
         sep #$20
         ldy #16
         lda g_nfat
         sta [BUF],y
         rep #$20
         ldy #17
         lda g_rootn
         sta [BUF],y
         ldy #19
         lda n_part
         sta [BUF],y
         sep #$20
         ldy #21
         lda g_media
         sta [BUF],y
         rep #$20
         ldy #22
         lda n_spf
         sta [BUF],y
         ldy #24
         lda #17
         sta [BUF],y
         ldy #26
         lda #4
         sta [BUF],y
         ldy #28
         lda #17
         sta [BUF],y
         ldy #36
         lda #$0080             ; drive 80
         sta [BUF],y
         ldy #38
         lda #$0029             ; extended boot record
         sta [BUF],y
         ldy #43                ; no label
         ldx #0
:lb      lda nolabel,x
         sta [BUF],y
         inx
         inx
         iny
         iny
         cpx #12
         bcc :lb
         jsr fsname
         ldy #510
         lda #$AA55
         sta [BUF],y
         rts
nolabel  asc 'NO NAME    '
         dfb $46                ; (the F of FAT, rewritten)
* zero BUF's first 512 bytes
bufclr   ldy #510
         lda #0
:z       sta [BUF],y
         dey
         dey
         bpl :z
         rts
bufio    lda BUF
         sta io_buf
         lda BUF+2
         sta io_buf+2
         rts
* one sector A of the old disk into BUF
oread1   sta io_lba
         lda #1
         sta io_cnt
         jsr bufio
* io_cnt sectors from io_lba of the old disk into io_buf
oread    lda o_r1
         sta io_r1
         lda o_r2
         sta io_r2
         lda o_b1
         sta io_b1
         lda #$2012             ; ReadGS
         bra dskio
* one sector A of BUF to the new disk
nwrite1  sta io_lba
         lda #1
         sta io_cnt
         jsr bufio
nwrite   lda n_r1
         sta io_r1
         lda n_r2
         sta io_r2
         lda n_b1
         sta io_b1
         lda #$2013             ; WriteGS
* io_cnt sectors at io_lba <-> io_buf, cut where the first file ends
dskio    sta io_call
:l       lda io_cnt
         bne :1
         clc
         rts
:1       cmp #64
         bcc :2
         lda #64
:2       sta io_n
         lda io_lba
         cmp io_b1
         bcs :p2
         sta io_sec             ; in the first file
         clc
         adc io_n
         cmp io_b1
         bcc :f1
         beq :f1
         lda io_b1
         sec
         sbc io_lba
         sta io_n
:f1      lda io_r1
         bra :g
:p2      sec                    ; in the second one
         sbc io_b1
         sta io_sec
         lda io_r2
:g       sta mkref
         sta rwref
         lda io_sec             ; mark = sector * 512
         xba
         asl
         and #$FE00
         sta mkpos
         lda io_sec
         asl
         xba
         and #$00FF
         sta mkpos+2
         GSOS $2016;mkparm      ; SetMarkGS
         bcs :e
         lda io_n               ; bytes
         xba
         asl
         sta rwlen
         stz rwlen+2
         lda io_buf
         sta rwbuf
         lda io_buf+2
         sta rwbuf+2
         lda io_call
         cmp #$2013
         beq :w
         GSOS $2012;rwparm
         bcs :e
         bra :n
:w       GSOS $2013;rwparm
         bcs :e
:n       lda rwlen              ; on to the next piece
         clc
         adc io_buf
         sta io_buf
         bcc :a
         inc io_buf+2
:a       lda io_lba
         clc
         adc io_n
         sta io_lba
         lda io_cnt
         sec
         sbc io_n
         sta io_cnt
         jmp :l
:e       sec
         rts

* ---- memory: FATO, FATN (64 KB each), BUF (32 KB), locked ----
memget   lda #0
         ldx #$0001             ; 64 KB
         jsr mhandle
         bcs :e
         sta hfato
         stx hfato+2
         stz FATO+0             ; (deref below)
         lda #0
         ldx #$0001
         jsr mhandle
         bcs :e
         sta hfatn
         stx hfatn+2
         lda #$8000
         ldx #0
         jsr mhandle
         bcs :e
         sta hbuf
         stx hbuf+2
         ldy #hfato             ; the pointers
         ldx #FATO
         jsr deref
         ldy #hfatn
         ldx #FATN
         jsr deref
         ldy #hbuf
         ldx #BUF
         jsr deref
         clc
:e       rts
* NewHandle of X:A bytes -> X:A the handle
mhandle  sta lt
         stx lt2
         pha
         pha
         lda lt2
         pha
         lda lt
         pha
         lda userid
         pha
         pea $C018              ; locked, fixed, not across banks, not special
         pea 0
         pea 0
         TOOL $0902             ; NewHandle
         pla
         plx
         rts
* the handle at Y (our bank) -> the pointer into direct page X
deref    lda: 0,y
         sta HTMP
         lda: 2,y
         sta HTMP+2
         ldy #2
         lda [HTMP],y
         sta 2,x
         lda [HTMP]
         sta 0,x
         rts
memfree  ldx #hfato
         jsr mfree
         ldx #hfatn
         jsr mfree
         ldx #hbuf
mfree    lda: 2,x
         ora: 0,x
         beq :r
         lda: 2,x
         pha
         lda: 0,x
         pha
         stz: 0,x
         stz: 2,x
         TOOL $1002             ; DisposeHandle
:r       rts

* ---- dialogs ----
* SFPutFile2: prompt rPString A, the name at X (class 1); C set: cancelled
putfile  sta pf_prompt
         stx pf_name
         lda #260
         sta pathbuf
         pea 120                ; where
         pea 40
         pea 2                  ; the prompt is a resource
         pea 0
         lda pf_prompt
         pha
         pea 0                  ; the name: a pointer (class 1)
         lda pbank
         pha
         lda pf_name
         pha
         lda pbank
         pha
         pea sfreply
         TOOL $0F17
         lda sfgood
         beq :c
         clc
         rts
:c       sec
         rts
* SFGetFile2: prompt rPString A; C set: cancelled
getfile  sta pf_prompt
         lda #260
         sta pathbuf
         pea 120
         pea 40
         pea 2
         pea 0
         lda pf_prompt
         pha
         pea 0                  ; no filter
         pea 0
         pea 0                  ; no type list: every file can be chosen,
         pea 0                  ; and readbpb says if it is not a PC disk
         lda pbank
         pha
         pea sfreply
         TOOL $0E17
         lda sfgood
         beq :c
         clc
         rts
:c       sec
         rts
wait     TOOL $0A12             ; WaitCursor
         rts
arrow    TOOL $CA04             ; InitCursor
         rts

* ---- messages ----
failed   sta errno
         jsr closeall
         jsr memfree
         lda n_made             ; a half-made disk: removed
         beq :k
         stz n_made
         lda #pathbuf+2
         sta dspath
         lda pbank
         sta dspath+2
         GSOS $2002;dsparm      ; DestroyGS
         lda n_two
         beq :k
         lda #path2
         sta dspath
         GSOS $2002;dsparm
:k       jsr arrow
         lda errno
         cmp #$0048             ; volume full
         bne :e
         lda #sub0
         sta subs
         lda pbank
         sta subs+2
         lda o_need
         ldx #sub0
         jsr dec2
         inc nsubs
         lda #A_FULL
         jmp alerts
:e
         lda errno              ; *0 = the error in hex
         bne :m
         rts
:m
         ldx #sub0
         jsr hex4
         lda #sub0
         sta subs
         lda pbank
         sta subs+2
         inc nsubs
         lda #A_ERR
         jmp alerts
notpc    jsr closeall
         jsr memfree
         jsr arrow
notpc2   jsr subold
         lda #A_NOTPC
         jmp alerts
* *0 the old file's name, *1 its size in MB (sectors / 2048)
subold   ldx #pathbuf+4
         ldy pathbuf+2
         jsr cname
         lda #sub0
         sta subs
         lda pbank
         sta subs+2
         sta subs+6
         lda #sub1
         sta subs+4
         lda o_end
         clc
         adc #1024
         xba
         lsr
         lsr
         lsr
         and #$001F
         ldx #sub1
         jsr dec2
         lda #sub2
         sta subs+8
         lda pbank
         sta subs+10
         lda o_need
         ldx #sub2
         jsr dec2
         inc nsubs
         rts
* the name after the last : or / of the path at X (Y long) -> sub0
cname    stx lt                 ; start
         tya
         clc
         adc lt
         sta lt2                ; end
         tax
:b       cpx lt
         beq :c
         dex
         lda: 0,x
         and #$00FF
         cmp #':'
         beq :n
         cmp #'/'
         bne :b
:n       inx
:c       ldy #0
:cp      cpx lt2
         bcs :d
         lda: 0,x
         sep #$20
         sta sub0,y
         rep #$20
         inx
         iny
         cpy #63
         bcc :cp
:d       sep #$20
         lda #0
         sta sub0,y
         rep #$20
         rts
* the done alert: *0 = "path" or "path + path.2"; Use it as C: -> GST.CONFIG
done     ldy #0
         ldx #0
         sep #$20
:a       cpx pathbuf+2
         bcs :ad
         lda pathbuf+4,x
         jsr pchar
         sta sub0,y
         inx
         iny
         bra :a
:ad      rep #$20
         lda n_two
         beq :z
         sep #$20
         ldx #0
:b       lda plus,x
         sta sub0,y
         iny
         inx
         cpx #3
         bcc :b
         ldx #0
:c       cpx path2
         bcs :cd
         lda path2+2,x
         jsr pchar
         sta sub0,y
         inx
         iny
         bra :c
:cd      rep #$20
:z       sep #$20
         lda #0
         sta sub0,y
         rep #$20
         sty diskln
         lda #sub0
         sta subs
         lda pbank
         sta subs+2
         inc nsubs
         lda #A_DONE
         jsr alerts
         cmp #0
         beq :use
         rts
:use     jmp usecfg

* a path's character as GST.CONFIG writes it: / for :, upper case (8-bit A)
         mx %10                 ; (called with an 8-bit A)
pchar    cmp #':'
         bne :u
         lda #'/'
:u       cmp #'a'
         bcc :r
         cmp #'z'+1
         bcs :r
         and #$DF
:r       rts
         mx %00

* AlertWindow with substitution strings (C strings, subs); nsubs cleared
alerts   sta aid
         pha
         pea 4                  ; awResource, C strings
         lda pbank
         pha
         pea subs
         pea 0
         lda aid
         pha
         TOOL $590E
         pla
         stz nsubs
         rts

* ---- GST.CONFIG: DISK sub0 ----
usecfg   lda #cfname
         sta cfopen+4
         GSOS $2010;cfopen      ; */GST/GST.CONFIG
         bcc :op
         lda #cfname2
         sta cfopen+4
         GSOS $2010;cfopen      ; or */SYSTEM/GST.CONFIG
         bcc :op
         jmp :no
:op
         lda cfref
         sta cfrref
         sta cfwref
         sta cfeofref
         sta cfmref
         GSOS $2012;cfread      ; at most 8 KB
         bcc *+5
         jmp :no2
         lda cfread+12          ; bytes read
         sta cflen
         ldx #0                 ; a line starting "DISK " (not DISK2)
:f       cpx cflen
         bcs :new
         txa
         beq :t
         lda cfbuf-1,x
         and #$00FF
         cmp #13
         bne :nx
:t       lda cfbuf,x            ; "DI"
         cmp #$4944
         bne :nx
         lda cfbuf+2,x          ; "SK"
         cmp #$4B53
         bne :nx
         lda cfbuf+4,x
         and #$00FF
         cmp #' '
         beq :hit
:nx      inx
         bra :f
:new     ldx #0                 ; none: the line goes at the start
         stx cf_a
         stx cf_b
         bra :put
:hit     stx cf_a               ; the old line: from cf_a to its end
:e       cpx cflen
         bcs :ed
         lda cfbuf,x
         and #$00FF
         cmp #13
         beq :ed
         inx
         bra :e
:ed      stx cf_b
:put     ldx #0                 ; out: the start, DISK path, the rest
         ldy #0
:o1      cpx cf_a
         bcs :o2
         lda cfbuf,x
         jsr cfo
         inx
         bra :o1
:o2      phx
         ldx #0
:o3      lda kwdisk,x
         and #$00FF
         beq :o4
         jsr cfo
         inx
         bra :o3
:o4      ldx #0
:o5      cpx diskln
         bcs :o6
         lda sub0,x
         jsr cfo
         inx
         bra :o5
:o6      plx
         lda cf_a
         cmp cf_b
         bne :o7
         lda #13                ; a new line: its own Return
         jsr cfo
:o7      ldx cf_b
:o8      cpx cflen
         bcs :o9
         lda cfbuf,x
         jsr cfo
         inx
         bra :o8
:o9      sty cfwrite+8          ; write it all back, then the new length
         GSOS $2016;cfmark
         GSOS $2013;cfwrite
         bcs :no2
         lda cfwrite+8
         sta cfeof+6
         GSOS $2018;cfeof
         GSOS $2014;cfclose
         lda #A_CFGOK
         bra :msg
:no2     GSOS $2014;cfclose
:no      lda #A_NOCFG
:msg     pha
         lda #sub0
         sta subs
         lda pbank
         sta subs+2
         inc nsubs
         pla
         jmp alerts
cfo      sep #$20               ; one byte into cfout
         sta cfout,y
         rep #$20
         iny
         rts

* A in hex (4 digits) -> C string at X
hex4     sta lt
         ldy #4
:l       lda lt
         and #$F000
         xba
         lsr
         lsr
         lsr
         lsr
         cmp #10
         bcc :d
         adc #6
:d       adc #'0'
         sep #$20
         sta: 0,x
         rep #$20
         inx
         asl lt
         asl lt
         asl lt
         asl lt
         dey
         bne :l
         sep #$20
         stz: 0,x
         rep #$20
         rts
* A (0-99) in decimal -> C string at X
dec2     ldy #0
:t       cmp #10
         bcc :u
         sbc #10
         iny
         bra :t
:u       pha
         tya
         beq :one
         clc
         adc #'0'
         sep #$20
         sta: 0,x
         rep #$20
         inx
:one     pla
         clc
         adc #'0'
         sep #$20
         sta: 0,x
         lda #0
         sta: 1,x
         rep #$20
         rts

* ---- data ----
n_cyl    dw 0
n_tot    dw 0                   ; sectors in the disk
n_part   dw 0                   ; in the partition
n_spf    dw 0
n_bits   dw 0
n_clus   dw 0
n_data   dw 0                   ; data's first sector, from the partition
n_fats   dw 0                   ; sectors of all the FATs
n_two    dw 0                   ; two files
o_r1     dw 0                   ; (these four together: closeall)
o_r2     dw 0
n_r1     dw 0
n_r2     dw 0
n_b1     dw 0
o_b1     dw 0
o_pstart dw 0
o_end    dw 0
o_tot    dw 0
o_spf    dw 0
o_data   dw 0
o_fats   dw 0
o_clus   dw 0
o_used   dw 0
o_need   dw 0                   ; MB in use (the room a copy needs)
n_made   dw 0                   ; we created the new file(s)
o_bits   dw 0
g_spc    dw 0
g_res    dw 0
g_nfat   dw 0
g_rsec   dw 0
g_rootn  dw 0
g_media  dw 0
lt       dw 0
lt2      dw 0
lt3      dw 0
lt4      dw 0
chs_cy   dw 0
chs_h    dw 0
chs_s    dw 0
chs_c    dw 0
cl_c     dw 0
cl_s     dw 0
cl_n     dw 0
cl_max   dw 0
cl_off   dw 0
cl_cnt   dw 0
io_r1    dw 0
io_r2    dw 0
io_b1    dw 0
io_lba   dw 0
io_cnt   dw 0
io_n     dw 0
io_sec   dw 0
io_buf   adrl 0
io_call  dw 0
errno    dw 0
diskln   dw 0
hfato    adrl 0
hfatn    adrl 0
hbuf     adrl 0
pf_prompt dw 0
pf_name  dw 0
nsubs    dw 0
subs     adrl 0,0,0,0,0,0,0,0,0,0
sub0     ds 260
sub1     ds 8
sub2     ds 8
plus     asc ' + '
kwdisk   asc 'DISK ',00
nm_new   dw 9
         asc 'MSDOSVOL3'
nm_big   dw 6
         asc 'BIGVOL'
typelist dfb 1,$6F
sfreply
sfgood   dw 0
         dw 0                   ; file type
         adrl 0                 ; aux type
         dw 0                   ; name: into namebuf
         adrl namebuf
         dw 0                   ; path: pointer to our buffer
         adrl pathbuf           ; (relocated)
namebuf  dw 68
         ds 66
pathbuf  dw 260                 ; buffer size
         dw 0                   ; length (pathbuf+2), the path from +4
         ds 256
path2    dw 0
         ds 260
dsparm   dw 1
dspath   adrl 0
crparm   dw 5
crpath   adrl 0
         dw $C3                 ; access
         dw $6F                 ; type: PC Transporter volume
         adrl 0
         dw 1                   ; standard file
opparm   dw 3
opref    dw 0
oppath   adrl 0
opacc    dw 3
eofparm  dw 3
eofref   dw 0
         dw 0                   ; base: from the start
eofpos   adrl 0
gepparm  dw 2
gepref   dw 0
geppos   adrl 0
mkparm   dw 3
mkref    dw 0
         dw 0
mkpos    adrl 0
rwparm   dw 4
rwref    dw 0
rwbuf    adrl 0
rwlen    adrl 0
         adrl 0
clparm   dw 1
clref    dw 0
cfopen   dw 3
cfref    dw 0
         adrl cfname
         dw 3
cfname   dw 16
         asc '*/GST/GST.CONFIG'
cfname2  dw 19
         asc '*/SYSTEM/GST.CONFIG'
cfread   dw 4
cfrref   dw 0
         adrl cfbuf
         adrl 8192
         adrl 0
cfwrite  dw 4
cfwref   dw 0
         adrl cfout
         adrl 0
         adrl 0
cfmark   dw 3
cfmref   dw 0
         dw 0
         adrl 0
cfeof    dw 3
cfeofref dw 0
         dw 0
         adrl 0
cfclose  dw 1
         dw 0
cflen    dw 0
cf_a     dw 0
cf_b     dw 0
bootimg  hex EB3C90
         asc 'GST 0.1 '
         ds 51                  ; (the BPB: filled in)
         hex FA31C08ED88ED0BC007CFBBE
         dw $7C00+bootmsg-bootimg
         hex AC08C07409B40EBB0700CD10EBF231C0CD16CD19
bootmsg  asc 'This disk has no system: SYS C: from a DOS floppy. Press a key.'
         hex 0D0A00
bootend
         ds 1
cfbuf    ds 8192
cfout    ds 8448
