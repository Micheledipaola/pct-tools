* ---------------- this IIgs: speed and memory (7.7) ----------------
* The CPU's speed is measured, not looked up: a loop of known length is
* counted over 4 frames of the video's vertical blanking ($C019 bit 7
* changes twice a frame, whatever its sense). That covers a stock IIgs,
* a ZipGS, a TransWarp GS and an AppleSqueezer alike, at whatever speed
* they are set to. The memory comes from the Memory Manager.
* What it changes: how often the PC's screen is redrawn (a fast CPU
* draws more often) and the size of EMS AUTO.

         mx %00
hwprobe  php
         sei
         stz hp_n
         lda #8
         sta hp_e
         sep #$20
         mx %10
         ldal $E0C019
         and #$80
         sta hp_last
:w1      ldal $E0C019           ; first an edge
         and #$80
         cmp hp_last
         beq :w1
         sta hp_last
:loop    ldx #100
:d       dex
         bne :d
         rep #$20
         mx %00
         inc hp_n
         beq :ovf
         sep #$20
         mx %10
         ldal $E0C019
         and #$80
         cmp hp_last
         beq :loop
         sta hp_last
         dec hp_e
         bne :loop
         rep #$20
         mx %00
         bra :cnt
:ovf     dec hp_n               ; too fast to count: the most
:cnt     plp
         lda hp_n               ; tenths of a MHz = count * 10 / 126
         cmp #6500              ; (count / 13 above 50 MHz)
         bcc :x10
         ldy #13
         bra :dv
:x10     asl                    ; count * 10
         sta hp_t
         asl
         asl
         clc
         adc hp_t
         clc
         adc #63                ; rounded
         ldy #126
:dv      sty hp_t
         ldx #0
:div     cmp hp_t
         bcc :dd
         sbc hp_t
         inx
         bra :div
:dd      stx hp_mhz
         ldx #6                 ; text redrawn every 6, 3 or 2 ticks,
         ldy #6                 ; graphics every 6, 4 or 3
         lda hp_mhz
         cmp #40
         bcc :t
         ldx #3
         ldy #4
         cmp #100
         bcc :t
         ldx #2
         ldy #3
:t       stx tint_t
         sty tint_g
         pha                    ; memory: total and free, in KB
         pha
         TOOL $1D02             ; TotalMem
         pla
         sta hp_lo
         pla
         sta hp_hi
         jsr kbytes
         sta hp_total
         pha
         pha
         TOOL $1B02             ; FreeMem
         pla
         sta hp_lo
         pla
         sta hp_hi
         jsr kbytes
         sta hp_free
         jsr asqprobe
         jsr hwtext
         ldx #hw_s
         jsr puts
         jsr newline
         lda asq_core
         beq :na
         lda hwx
         clc
         adc #hw_s
         tax
         jsr puts
         jsr newline
:na      rts

* AppleSqueezer? (its Programmer's Guide, rev. 1.2, sections 2, 3, 6):
* $E2:000A reads $01 (flash interface idle) and $E2:000C, the core
* version, is neither $00 nor $FF. Cores 1-9: v1, 10-24: GS, 25 and up:
* GS Turbo, whose flags $E2:000E bit 3 says the HDMI screen modes are
* there. 8-bit reads only; nothing else in banks $E2-$E5 is touched.
asqprobe stz asq_core
         stz asq_gfx
         sep #$20
         mx %10
         ldal $E2000A
         cmp #$01
         bne :no
         ldal $E2000C
         beq :no
         cmp #$FF
         beq :no
         sta asq_core
         cmp #25
         bcc :no
         ldal $E2000E
         and #$08
         sta asq_gfx
:no      rep #$20
         mx %00
         rts

* hp_hi:hp_lo bytes -> A = KB (high * 64 + low / 1024)
kbytes   lda hp_hi
         xba
         lsr
         lsr
         and #$FFC0
         sta hp_t
         lda hp_lo
         xba
         lsr
         lsr
         and #$003F
         ora hp_t
         rts

* "This IIgs: CPU about 2.8 MHz, 4096K of RAM (2900K free)" -> hw_s
hwtext   ldx #0
         ldy #0
:a       lda m_hw1,y
         and #$00FF
         beq :b
         jsr hwc
         iny
         bra :a
:b       lda hp_mhz             ; whole MHz . tenths
         ldy #0
:d10     cmp #10
         bcc :dt
         sbc #10
         iny
         bra :d10
:dt      pha
         tya
         jsr hwdec
         lda #'.'
         jsr hwc
         pla
         ora #'0'
         jsr hwc
         ldy #0
:c       lda m_hw2,y
         and #$00FF
         beq :d
         jsr hwc
         iny
         bra :c
:d       lda hp_total
         jsr hwdec
         ldy #0
:e       lda m_hw3,y
         and #$00FF
         beq :f
         jsr hwc
         iny
         bra :e
:f       lda hp_free
         jsr hwdec
         ldy #0
:g       lda m_hw4,y
         and #$00FF
         beq :h
         jsr hwc
         iny
         bra :g
:h       lda #0
         jsr hwc
         stx hwx                ; the AppleSqueezer: a line of its own
         lda asq_core           ; "AppleSqueezer GS Turbo, core 27, HDMI modes."
         beq :z
         ldy #0
:i       lda m_hw5,y
         and #$00FF
         beq :j
         jsr hwc
         iny
         bra :i
:j       ldy #m_hwv1-m_hw6
         lda asq_core
         cmp #10
         bcc :k
         ldy #m_hwgs-m_hw6
         cmp #25
         bcc :k
         ldy #m_hwtu-m_hw6
:k       lda m_hw6,y
         and #$00FF
         beq :l
         jsr hwc
         iny
         bra :k
:l       lda asq_core
         jsr hwdec
         ldy #m_hwnm-m_hw6
         lda asq_gfx
         beq :m
         ldy #m_hwhd-m_hw6
:m       lda m_hw6,y
         and #$00FF
         beq :z
         jsr hwc
         iny
         bra :m
:z       lda #0
         jmp hwc

* one character into hw_s at X
hwc      sep #$20
         mx %10
         sta hw_s,x
         rep #$20
         mx %00
         inx
         rts

* A in decimal into hw_s at X (Y kept)
hwdec    phy
         ldy #0
:d       sta pd_n
         stz pd_q
:div     lda pd_n
         cmp #10
         bcc :dd
         sbc #10
         sta pd_n
         inc pd_q
         bra :div
:dd      pha
         iny
         lda pd_q
         bne :d
:o       pla
         ora #'0'
         jsr hwc
         dey
         bne :o
         ply
         rts

* EMS AUTO -> A (KB, 0 if too little), in 64 KB steps, at most 16 MB:
* with 4 MB free or more all of it but 2 MB (GS/OS keeps those), with
* less half of what is beyond 1 MB. 8 MB IIgs: 5.9 MB; 14 MB
* AppleSqueezer: about 11.5 MB; 4 MB IIgs: about 1.3 MB.
emsauto  lda hp_free
         cmp #4096
         bcc :half
         sec
         sbc #2048
         bra :c
:half    sec
         sbc #1024
         bcc :no
         lsr
:c       and #$FFC0
         cmp #512
         bcc :no
         cmp #16384
         bcc :r
         lda #16384
:r       rts
:no      lda #0
         rts

hp_n     dw 0
hp_e     dw 0
hp_last  dw 0
hp_mhz   dw 28
hp_total dw 0
hp_free  dw 0
hp_t     dw 0
hp_lo    dw 0
hp_hi    dw 0
tint_t   dw 6
tint_g   dw 6
m_hw1    asc 'This IIgs: CPU about ',00
m_hw2    asc ' MHz, ',00
m_hw3    asc 'K of RAM (',00
m_hw4    asc 'K free).',00
m_hw5    asc 'AppleSqueezer',00
m_hw6
m_hwv1   asc ' v1, core ',00
m_hwgs   asc ' GS, core ',00
m_hwtu   asc ' GS Turbo, core ',00
m_hwnm   asc '.',00
m_hwhd   asc ', HDMI screen modes.',00
hwx      dw 0                   ; where the AppleSqueezer line starts
asq_core dw 0                   ; AppleSqueezer core version, 0 none
asq_gfx  dw 0                   ; $08: the GS Turbo's HDMI screen modes
hw_s     ds 112
