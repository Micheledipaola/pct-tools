* ---------------- floppy drives A: and B: (NEC 765, ports 3F2-3F7) ----------------
* The PC's floppy drives are image files on any GS/OS volume (FLOPPYA and
* FLOPPYB in PCT.CONFIG, or the settings panel, which can change them while
* the PC runs, like swapping disks). The size gives the format: 160K, 180K,
* 320K, 360K, 720K, 1.2M or 1.44M, sectors in order (cylinder, head, sector).
* The 765 is emulated: commands come through 3F5, results go back the same
* way, data moves with DMA channel 2 and the end of a command raises IRQ 6.
* Seek, recalibrate, sense and read ID are answered in the port trap; read,
* write and format need GS/OS, so the main loop does them.
* The BIOS learns that there are two drives from the 8255 switches (port
* 062): $D low, $6 high, as AEPC gives them.

         mx %11
fdcwr    lda acc_port
         cmp #$F2
         beq :dor
         cmp #$F5
         beq :data
         rts                    ; 3F7 (data rate): nothing to do
:dor     lda fd_dor             ; reset released (bit 2 from 0 to 1):
         and #$04               ; the controller starts again and asks for
         bne :d1                ; a sense interrupt per drive
         lda acc_val
         and #$04
         beq :d1
         stz fd_phase
         lda #4
         sta fd_rst
         lda acc_val
         sta fd_dor
         jmp fdirq
:d1      lda acc_val
         sta fd_dor
         rts
:data    lda fd_phase
         beq :first
         cmp #1
         bne :r                 ; busy or giving results: ignored
         ldx fd_n
         lda acc_val
         sta fd_cmd,x
         inx
         stx fd_n
         cpx fd_need
         bcc :r
         jmp fdexec
:first   lda acc_val
         sta fd_cmd
         and #$1F
         tax
         lda fdlen,x
         sta fd_need
         lda #1
         sta fd_n
         sta fd_phase
         cmp fd_need
         bcc :r
         jmp fdexec
:r       rts

fdcrd    lda acc_port
         cmp #$F4
         beq :msr
         cmp #$F5
         beq :data
         cmp #$F2
         beq :dor
         lda #$00               ; 3F7: no disk change line
         rts
:dor     lda fd_dor
         rts
:msr     ldx fd_phase
         lda fdmsr,x
         rts
:data    lda fd_phase
         cmp #3
         bne :z
         ldx fd_ri
         lda fd_res,x
         inx
         stx fd_ri
         cpx fd_rn
         bcc :r
         stz fd_phase
:r       rts
:z       lda #0
         rts
fdmsr    dfb $80,$90,$10,$D0    ; ready / taking a command / busy / results

* a whole command is in fd_cmd
fdexec
         lda fd_cmd+1           ; drive and head
         and #$03
         sta fd_drv
         lda fd_cmd+1
         lsr
         lsr
         and #$01
         sta fd_hd
         lda fd_cmd
         and #$1F
         cmp #$08               ; any other command: the reset's statuses
         beq :n8                ; are not asked for any more (the XT BIOS
         stz fd_rst             ; reads one sense interrupt after a reset)
:n8      cmp #$03
         beq :spec
         cmp #$04
         beq :sdrv
         cmp #$07
         beq :recal
         cmp #$08
         bne *+5
         jmp :sint
         cmp #$0F
         beq :seek
         cmp #$0A
         bne *+5
         jmp :rid
         cmp #$02
         beq :main
         cmp #$05
         beq :main
         cmp #$06
         beq :main
         cmp #$09
         beq :main
         cmp #$0C
         beq :main
         cmp #$0D
         beq :main
         lda #$80               ; invalid: ST0 = $80
         sta fd_res
         lda #1
         jmp fdres
:main    lda #2                 ; read, write, format: the main loop
         sta fd_phase
         rts
:spec    stz fd_phase
         rts
:sdrv    jsr fdst0              ; ST3: drive, head, ready, track 0, 2 sides
         ora #$28
         sta fd_res
         ldx fd_drv
         lda fd_cyl,x
         bne :s3
         lda fd_res
         ora #$10
         sta fd_res
:s3      lda fd_ro,x
         beq :s4
         lda fd_res
         ora #$40
         sta fd_res
:s4      lda #1
         jmp fdres
:recal   ldx fd_drv
         stz fd_cyl,x
         bra :sk
:seek    ldx fd_drv
         lda fd_cmd+2
         sta fd_cyl,x
:sk      jsr fdst0              ; seek end
         ora #$20
         sta fd_st0
         lda #1
         sta fd_ipend
         stz fd_phase
         jmp fdirq
:sint    lda fd_ipend           ; a seek's end first
         bne :si2
         lda fd_rst             ; after a reset: one per drive
         beq :si2
         dec fd_rst
         lda #3
         sec
         sbc fd_rst
         ora #$C0
         sta fd_res
         and #$03
         tax
         lda fd_cyl,x
         sta fd_res+1
         lda #2
         jmp fdres
:si2     lda fd_ipend
         beq :si3
         stz fd_ipend
         lda fd_st0
         sta fd_res
         and #$03
         tax
         lda fd_cyl,x
         sta fd_res+1
         lda #2
         jmp fdres
:si3     lda #$80
         sta fd_res
         lda #1
         jmp fdres
:rid     ldx fd_drv             ; read ID: the head's first sector
         lda fd_on,x
         beq :rnr
         jsr fdst0
         sta fd_res
         stz fd_res+1
         stz fd_res+2
         ldx fd_drv
         lda fd_cyl,x
         sta fd_res+3
         lda fd_hd
         sta fd_res+4
         lda #1
         sta fd_res+5
         lda #2
         sta fd_res+6
         bra :r7
:rnr     jsr fdst0              ; no disk: not ready, no address mark
         ora #$48
         sta fd_res
         lda #$01
         sta fd_res+1
         stz fd_res+2
         stz fd_res+3
         stz fd_res+4
         stz fd_res+5
         stz fd_res+6
:r7      lda #7
         jsr fdres
         jmp fdirq

* ST0's drive and head bits
fdst0    lda fd_hd
         asl
         asl
         ora fd_drv
         rts

* A results ready in fd_res
fdres    sta fd_rn
         stz fd_ri
         lda #3
         sta fd_phase
         rts

* IRQ 6, when the PC lets the controller interrupt (DOR bit 3)
fdirq    lda fd_dor
         and #$08
         beq :r
         lda pic_irr
         ora #$40
         sta pic_irr
:r       rts

* the 8255 switches (port 062): Shift by port 061 bit 3
         mx %11
sw62     lda spk_last
         and #$08
         bne :hi
         lda #$0D               ; floppy drives, no 8087, all memory
         bra :t
:hi      lda #$06               ; CGA 80 columns, two floppy drives
:t       sta fd_tmp
         ldal CTLSET            ; timer 2 output (bit 5), from the card
         and #$20
         ora fd_tmp
         rts
         mx %00

fdlen    dfb 1,1,9,3,2,9,9,2,1,9,2,1,9,6,1,3
         dfb 1,9,1,1,1,1,1,1,1,9,1,1,1,9,1,1

* ---- the main loop: read, write, format on the image file ----
fdcsvc   lda fd_phase
         and #$00FF
         cmp #2
         beq :go
         rts
:go
         lda fd_drv
         and #$00FF
         tax
         sta fd_x
         lda fd_on,x
         and #$00FF
         bne :disk
         lda #$48               ; no disk: not ready
         jmp fdfail
:disk    lda fd_cmd
         and #$001F
         cmp #$0D
         bne :rw
         jmp fdfmt
:rw      lda fd_cmd+2           ; C, H, R in range?
         and #$00FF
         sta fd_c
         lda fd_cmd+3
         and #$00FF
         sta fd_h
         lda fd_cmd+4
         and #$00FF
         sta fd_r
         ldx fd_x
         jsr fdgeo
         lda fd_c
         cmp fg_cyls
         bcc *+5
         jmp :nf
         lda fd_h
         cmp fg_heads
         bcc *+5
         jmp :nf
         lda fd_r
         bne *+5
         jmp :nf
         cmp fg_spt
         beq :inr
         bcc *+5
         jmp :nf
:inr     lda fg_spt             ; up to the end of the image's track. Not
         sec                    ; to the command's EOT: after a change to a
         sbc fd_r               ; bigger disk DOS still says 9 sectors, and
         inc                    ; the rest would be lost with no error; the
         sta fd_cnt             ; DMA count ends the transfer
:mt      lda fd_cmd             ; and on head 1 with MT
         and #$0080
         beq :dma
         lda fd_h
         bne :dma
         lda fg_heads
         cmp #2
         bcc :dma
         lda fd_cnt
         clc
         adc fg_spt
         sta fd_cnt
:dma     lda dmacnt+4           ; no more than the DMA count allows
         inc
         xba
         lsr
         and #$007F
         bne :dm1
         lda #1
:dm1     cmp fd_cnt
         bcs :lba
         sta fd_cnt
:lba     jsr fdlba
         lda fd_cmd
         and #$001F
         cmp #$05
         beq :wr
         cmp #$09
         beq :wr
         jsr fdmark             ; read
         bcc *+5
         jmp :ioe
         GSOS $2012;fdrwp
         bcc *+5
         jmp :ioe
         lda dmamode+2          ; DMA mode verify (bits 2-3 = 0): the
         and #$000C             ; sectors are checked, nothing is written
         beq :done              ; to memory (FORMAT verifies each track)
         jsr fdaddr
         jsr cardput
         bra :done
:wr      ldx fd_x
         lda fd_ro,x
         and #$00FF
         beq :wok
         lda #$40               ; write protected
         sta fd_r0
         lda #$02
         jmp fdfail2
:wok
         jsr fdaddr
         jsr cardget
         jsr fdmark
         bcs :ioe
         GSOS $2013;fdrwp
         bcs :ioe
         jsr dskwrote
:done    jsr fdnext
         jmp fdok
:nf      lda #$40               ; no such sector: abnormal, no data
         sta fd_r0
         lda #$04
         jmp fdfail2
:ioe     lda #$40
         sta fd_r0
         lda #$20               ; data error
         jmp fdfail2

* LBA of C/H/R -> fd_lba; bytes = fd_cnt * 512 -> hdrwlen
fdlba    lda fd_c
         ldx fg_heads
         cpx #2
         bcc :h1
         asl
:h1      clc
         adc fd_h
         sta fd_tmp16
         lda #0                 ; * sectors per track
         ldx fg_spt
:m       clc
         adc fd_tmp16
         dex
         bne :m
         clc
         adc fd_r
         dec
         sta fd_lba
         lda fd_cnt
         xba
         asl
         sta hdrwlen
         stz hdrwlen+2
         rts

* the file's mark at fd_lba * 512, the length in the request
fdmark   ldx fd_x
         lda fd_ref,x
         and #$00FF
         sta fdm_ref
         sta fdrw_ref
         lda fd_lba
         xba
         asl
         and #$FE00
         sta fdm_pos
         lda fd_lba
         asl
         xba
         and #$00FF
         sta fdm_pos+2
         lda 4
         sta fdrw_buf
         lda 6
         sta fdrw_buf+2
         lda hdrwlen
         sta fdrw_len
         stz fdrw_len+2
         GSOS $2016;fdmp        ; SetMarkGS
         rts

* the DMA address of channel 2 -> hdaddr (for cardput/cardget)
fdaddr   lda dmaaddr+4
         sta hdaddr
         lda dmapage+2
         and #$00FF
         sta hdaddr+2
         rts

* the position after the last sector: R + count, over EOT to sector 1
fdnext   lda fd_r
         clc
         adc fd_cnt
         sta fd_r
:l       lda fd_r
         dec
         cmp fg_spt
         bcc :r
         lda fd_r
         sec
         sbc fg_spt
         sta fd_r
         lda fd_h
         eor #1
         sta fd_h
         bne :l
         inc fd_c
         bra :l
:r       rts

* the result phase: ST0..ST2, C, H, R, N; then IRQ 6
fdok     stz fd_r0
         lda #0
fdfail2  sta fd_r1
         bra fdend
fdfail   sta fd_r0
         stz fd_r1
fdend    php
         sei
         sep #$30
         jsr fdst0
         ora fd_r0
         sta fd_res
         lda fd_r1
         sta fd_res+1
         stz fd_res+2
         lda fd_c
         sta fd_res+3
         lda fd_h
         sta fd_res+4
         lda fd_r
         sta fd_res+5
         lda #2
         sta fd_res+6
         lda #7
         jsr fdres
         jsr fdirq
         rep #$30
         plp
         rts

* FORMAT: the IDs (4 bytes a sector) from PC memory, each sector filled
fdfmt    lda fd_cmd+3           ; sectors on this track
         and #$00FF
         sta fd_cnt
         bne *+5
         jmp :bad
         ldx fd_x
         lda fd_ro,x
         and #$00FF
         beq :ok
         lda #$40
         sta fd_r0
         lda #$02
         jmp fdfail2
:ok      ldx fd_x
         jsr fdgeo
         lda fd_cnt             ; the IDs -> [4]
         asl
         asl
         sta hdrwlen
         stz hdrwlen+2
         jsr fdaddr
         jsr cardget
         ldy #0                 ; IDs to $0100..: the buffer from 0 is the
         ldx #0                 ; filler sector
:mv      lda [4],y
         sta fd_ids,x
         iny
         iny
         inx
         inx
         cpx #256
         bcs :mvd
         cpy hdrwlen
         bcc :mv
:mvd     ldy #0                 ; a sector of filler
         lda fd_cmd+5
         and #$00FF
         sta fd_tmp16
         xba
         ora fd_tmp16
:f       sta [4],y
         iny
         iny
         cpy #512
         bcc :f
         stz fd_k
:sec     lda fd_k               ; each ID: C H R N
         asl
         asl
         tax
         lda fd_ids,x
         and #$00FF
         sta fd_c
         lda fd_ids+1,x
         and #$00FF
         sta fd_h
         lda fd_ids+2,x
         and #$00FF
         sta fd_r
         lda fd_c
         cmp fg_cyls
         bcs :bad
         lda fd_h
         cmp fg_heads
         bcs :bad
         lda fd_r
         beq :bad
         dec
         cmp fg_spt
         bcs :bad
         lda #1
         sta fd_cnt1
         lda fd_cnt
         pha
         lda fd_cnt1
         sta fd_cnt
         jsr fdlba
         pla
         sta fd_cnt
         jsr fdmark
         bcs :ioe
         GSOS $2013;fdrwp
         bcs :ioe
         jsr dskwrote
         inc fd_k
         lda fd_k
         cmp fd_cnt
         bcc :sec
         jmp fdok
:bad     lda #$40
         sta fd_r0
         lda #$04
         jmp fdfail2
:ioe     lda #$40
         sta fd_r0
         lda #$20
         jmp fdfail2

* geometry of drive X -> fg_cyls, fg_heads, fg_spt
fdgeo    txa
         asl
         asl
         asl
         tax
         lda fd_geo,x
         sta fg_cyls
         lda fd_geo+2,x
         sta fg_heads
         lda fd_geo+4,x
         sta fg_spt
         rts

* ---- images: open drive X (0 A:, 1 B:) from its path ----
fdopen   stx fd_x
         jsr fdclose
         lda fd_x               ; the drive's path -> fdo_str
         beq :a
         ldx #0
:cb      lda fdpb,x
         sta fdo_str,x
         inx
         inx
         cpx #102
         bcc :cb
         bra :c
:a       ldx #0
:ca      lda fdpa,x
         sta fdo_str,x
         inx
         inx
         cpx #102
         bcc :ca
:c       lda fdo_str            ; empty path: no disk
         bne :try
         rts
:try     lda #3                 ; read and write, else read only
         sta fdo_acc
         GSOS $2010;fdop
         bcc :rw
         lda #1
         sta fdo_acc
         GSOS $2010;fdop
         bcs :r
         ldx fd_x
         sep #$20
         lda #1
         sta fd_ro,x
         rep #$20
         bra :o
:rw      ldx fd_x
         sep #$20
         stz fd_ro,x
         rep #$20
:o       lda fdo_ref
         sta fde_ref
         GSOS $2019;fdep        ; GetEOFGS: the size gives the format
         ldx #0
:g       lda fdsizes,x
         beq :bad
         cmp fde_eof+1          ; size / 256
         beq :hit
         txa
         clc
         adc #8
         tax
         bra :g
:hit     lda fd_x               ; geometry: cylinders, heads, sectors
         asl
         asl
         asl
         tay
         lda fdsizes+2,x
         sta fd_geo,y
         lda fdsizes+4,x
         sta fd_geo+2,y
         lda fdsizes+6,x
         sta fd_geo+4,y
         lda fdsizes,x          ; sectors = (size / 256) / 2
         lsr
         pha
         lda fd_x
         asl
         tay
         pla
         sta fd_secs,y
         ldx fd_x
         sep #$20
         lda fdo_ref
         sta fd_ref,x
         lda #1
         sta fd_on,x
         rep #$20
:r       rts
:bad     lda fdo_ref            ; not a floppy size
         sta fdc_ref
         GSOS $2014;fdcp
         rts

* close drive fd_x
fdclose  ldx fd_x
         lda fd_on,x
         and #$00FF
         beq :r
         lda fd_ref,x
         and #$00FF
         sta fdc_ref
         GSOS $2014;fdcp
         ldx fd_x
         sep #$20
         stz fd_on,x
         rep #$20
:r       rts

fdinit   ldx #0
         jsr fdopen
         ldx #1
         jsr fdopen
         jmp fdtable

* The BIOS's floppy table (F000:FFA7-FFAE, card $0AFFA7): each drive's
* size in sectors, low bytes then high bytes. INT 13h function 08h (see
* biosflop) gives the drive's type from it: 360K, 720K, 1.2M or 1.44M, and
* DOS formats to that. A drive without an image counts as 720K. DOS reads
* it when it starts, so a new format needs a restart of the PC.
fdtable  ldx #0
:l       txa
         asl
         tay
         lda #1440
         pha
         lda fd_on,x
         and #$00FF
         beq :e
         pla
         lda fd_secs,y
         pha
:e       pla
         sep #$20
         sta geoblk+14,x
         xba
         sta geoblk+18,x
         rep #$20
         inx
         cpx #2
         bcc :l
         php
         sei
         jsr claim
         sep #$30
         lda #$A7
         stal PTR0
         lda #$FF
         stal PTR1
         lda #$0A
         stal PTR2
         ldx #0
:w       lda geoblk+14,x
         stal PDATA
         inx
         cpx #8
         bcc :w
         rep #$30
         plp
         rts

* biosflop: AEPCBIOS's answer to INT 13h function 08h (drive parameters) for
* the floppies knows 360K and 720K only: a 1.44M image comes out as a 720K
* drive with 18 sectors, a 1.2M one with a wrong geometry. Before AEPCBIOS
* goes to the card, the routine at F000:EEA6 is replaced in memory by fl08,
* which gives types 4 (1.44M), 2 (1.2M), 3 (720K) or 1 (360K) by the sectors
* in the table above. The file is not changed; another version of it (told by
* a sum of the routine's words) is left as it is. [4] = the BIOS, biosln.
FL08     = $115A                ; bytes from there to the end of the BIOS
FL08SUM  = $A1C9
biosflop lda biosln
         sec
         sbc #FL08
         bcc :r
         tay
         sta fd_tmp16
         ldx #32
         stz fd_lba
:s       lda [4],y
         clc
         adc fd_lba
         sta fd_lba
         iny
         iny
         dex
         bne :s
         cmp #FL08SUM
         bne :r
         ldy fd_tmp16
         sep #$20
:c       lda fl08,x
         sta [4],y
         iny
         inx
         cpx #fl08e-fl08
         bcc :c
         rep #$20
:r       rts
*                                 V30 code, at F000:EEA6; AL = drive, BX = 0
fl08     hex 88C3               ; mov bl,al
         hex 2E8A67AB           ; mov ah,[cs:bx-55h]   sectors, high
         hex 2E8A47A7           ; mov al,[cs:bx-59h]   and low (FFAB, FFA7)
         hex B304B9124F         ; mov bl,4 / mov cx,4F12h  80 tracks of 18
         hex 3D400B7316         ; cmp ax,2880 / jae +
         hex B302B10F           ; mov bl,2 / mov cl,15
         hex 3D6009730D         ; cmp ax,2400 / jae +
         hex B303B109           ; mov bl,3 / mov cl,9
         hex 3DA0057304         ; cmp ax,1440 / jae +
         hex B301B527           ; mov bl,1 / mov ch,39     40 tracks of 9
         hex B601               ; + mov dh,1               2 heads
         hex 0E07BFC7EF         ; push cs / pop es / mov di,EFC7h
         hex E942FD             ; jmp EC1Ch                AE's way out
fl08e

* size / 256, cylinders, heads, sectors per track
fdsizes  dw 640,40,1,8          ; 160K
         dw 720,40,1,9          ; 180K
         dw 1280,40,2,8         ; 320K
         dw 1440,40,2,9         ; 360K
         dw 2880,80,2,9         ; 720K
         dw 4800,80,2,15        ; 1.2M
         dw 5760,80,2,18        ; 1.44M
         dw 0

* ---- data ----
fd_dor   dw 0
fd_phase dw 0                   ; 0 ready, 1 command, 2 busy, 3 results
fd_n     dw 0
fd_need  dw 0
fd_rst   dw 0
fd_ipend dw 0
fd_st0   dw 0
fd_ri    dw 0
fd_rn    dw 0
fd_drv   dw 0
fd_hd    dw 0
fd_tmp   dw 0
fd_cmd   ds 10
fd_res   ds 8
fd_cyl   ds 4
fd_on    ds 4                   ; an image in the drive
fd_ro    ds 4                   ; read only
fd_ref   ds 4
fd_geo   ds 16
fd_secs  ds 8                   ; per drive: sectors on the image                  ; per drive: cylinders, heads, sectors
fd_x     dw 0
fd_c     dw 0
fd_h     dw 0
fd_r     dw 0
fd_cnt   dw 0
fd_cnt1  dw 0
fd_lba   dw 0
fd_k     dw 0
fd_r0    dw 0
fd_r1    dw 0
fd_tmp16 dw 0
fg_cyls  dw 0
fg_heads dw 0
fg_spt   dw 0
fd_ids   ds 256
fdpa     dw 0                   ; FLOPPYA / FLOPPYB: GS/OS strings
         ds 100
fdpb     dw 0
         ds 100
fdo_str  dw 0
         ds 100
fdop     dw 3                   ; OpenGS
fdo_ref  dw 0
         adrl fdo_str
fdo_acc  dw 3
fdep     dw 2                   ; GetEOFGS
fde_ref  dw 0
fde_eof  adrl 0
fdcp     dw 1                   ; CloseGS
fdc_ref  dw 0
fdmp     dw 3                   ; SetMarkGS
fdm_ref  dw 0
         dw 0
fdm_pos  adrl 0
fdrwp    dw 4                   ; ReadGS / WriteGS
fdrw_ref dw 0
fdrw_buf adrl 0
fdrw_len adrl 0
         adrl 0
