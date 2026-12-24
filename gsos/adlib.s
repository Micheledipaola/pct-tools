* ---------------- AdLib: a YM3812 (OPL2) on the Ensoniq ----------------
* The PC's ports 388 (register number, status) and 389 (data). Only the
* writes to 389 stop the V30: 388 lives in the dual-ported RAM, where the
* number waits for the data; then the status goes there. So the 41 reads
* programs make to wait between two writes cost nothing.
* The handler only notes the registers (adwr, at interrupt time); the main
* loop does the rest (adsvc).
* The Ensoniq has no FM: each voice is one oscillator that plays one period
* of what the two operators give, worked out here (adgen) for a modulator
* level, in 3 dB steps, and kept in its RAM (up to 238 of them). The
* envelopes run 60 times a second: the carrier's is the oscillator's
* volume, the modulator's picks the wave. With 16 oscillators on, the
* Ensoniq runs at 894886/18 = 49716 Hz, the YM3812's own rate, so a
* frequency is F-number * 2^(block-4) * the wave's multiple.
* Oscillators: 0-8 the channels, 9-10 two more drums, 11 the PC speaker.
* Not done: vibrato and tremolo, the timers' interrupts (the AdLib card
* does not connect them), CSM.
DOCCTL   = $E0C03C
DOCDAT   = $E0C03D
DOCADR   = $E0C03E              ; low, high
NPATCH   = 48

* port 389 written (mx %11): acc_val, the number is in 388
         mx %11
adwr     lda adl_off
         beq :on
         rts
:on      ldal DUALRAM+$388
         tay
         cpy #4
         bne *+5
         jmp :tim
         cpy #$BD
         beq :bd
         cpy #$F6
         bcs :st
         cpy #$B0
         bcc :nk
         cpy #$B9
         bcs :nk
         lda acc_val            ; key on: a new note even if the main loop
         and #$20               ; has not seen the key off
         beq :nk
         and oreg,y
         bne :nk
         lda #1
         sta okey-$B0,y
:nk      lda acc_val
         cmp oreg,y
         beq :st
         sta oreg,y
         tya
         cmp #$20
         bcc :st
         cmp #$A0
         bcc :op
         cmp #$E0
         bcs :op
         and #$0F               ; A0-A8, B0-B8, C0-C8: the channel
         cmp #9
         bcs :st
         asl
         tax
         bra :d
:op      and #$1F
         tax
         lda ooch,x
         bmi :st
         tax
:d       lda #1
         sta odirty,x
         sta oany
:st      lda ostat
         stal DUALRAM+$388
         rts
:bd      lda oreg,y             ; the drums that start now
         eor #$FF
         and acc_val
         and #$1F
         tsb odrum
         lda acc_val
         sta oreg,y
         lda #1
         sta oany
         bra :st
:tim     lda acc_val            ; the timers: a program that looks for the
         bpl :t1                ; card starts one, waits and reads the
         stz ostat              ; status: they are over at once
         bra :st
:t1      lsr
         bcc :t2
         bit #$20               ; (bit 6 before the shift) timer 1 masked
         bne :t2
         lda #$C0
         tsb ostat
:t2      lda acc_val
         and #$22               ; timer 2 on, not masked
         cmp #$02
         bne :st
         lda #$A0
         tsb ostat
         bra :st
         mx %00

* the Ensoniq's register X = A (8 bits); interrupts off for the while
docw     php
         sep #$20
         sei
         pha
:w       ldal DOCCTL
         bmi :w
         ldal $E100CA           ; the volume of the Control Panel
         and #$0F
         stal DOCCTL
         txa
         stal DOCADR
         pla
         stal DOCDAT
         plp
         mx %00
         rts

* take the Ensoniq: 16 oscillators, silent; pages 1 (square), 2 (sine) and
* F0-FF (noise) in its RAM
docinit  lda doc_on
         beq :go
         rts
:go      inc doc_on
         php
         sei
         sep #$20
:w       ldal DOCCTL            ; how many oscillators GS/OS had on
         bmi :w
         and #$0F
         stal DOCCTL
         lda #$E1
         stal DOCADR
         ldal DOCDAT            ; (the first read gives the old value)
         ldal DOCDAT
         sta doc_e1
         plp
         mx %00
         ldx #$A0               ; all stopped
:h       lda #$01
         jsr docw
         inx
         cpx #$C0
         bcc :h
         lda #30
         ldx #$E1
         jsr docw
         lda #$0100
         jsr docram
         ldx #0
         sep #$20
:sq      lda #$C0
         cpx #128
         bcc :s1
         lda #$40
:s1      stal DOCDAT
         inx
         cpx #256
         bcc :sq
         plp                    ; (docram's php)
         mx %00
         lda #$0200
         jsr docram
         ldx #0
         sep #$20
:si      lda ow0,x
         eor #$80
         stal DOCDAT
         inx
         cpx #256
         bcc :si
         plp
         mx %00
         lda #$F000
         jsr docram
         ldx #4096
         ldy #$ACE1
:n1      tya
         lsr
         bcc :n2
         eor #$B400
:n2      tay
         sep #$20
         cmp #0                 ; (a zero would stop the oscillator)
         bne :n3
         inc
:n3      stal DOCDAT
         rep #$20
         dex
         bne :n1
         plp
         mx %00
         ldx #14                ; what the oscillators have: not known
         lda #$FFFF
:o0      sta ovolc,x
         sta opagc,x
         dex
         dex
         bpl :o0
         lda #11
         sta di_n
:o       ldx di_n               ; every oscillator: silent, running
         lda #0
         jsr oscvol
         ldx di_n
         lda #2
         jsr oscpag
         lda di_n
         ora #$C0               ; 256 bytes, resolution 0
         tax
         lda #0
         jsr docw
         lda di_n
         ora #$A0
         tax
         lda di_n               ; free running, left and right in turn
         and #1
         asl
         asl
         asl
         asl
         jsr docw
         dec di_n
         bpl :o
         lda #0                 ; no patch, no wave known
         ldx #NPATCH*16-2
:p       sta pkpage,x
         dex
         dex
         bpl :p
         ldx #NPATCH*2-2
:q       sta pkcm,x
         dex
         dex
         bpl :q
         ldx #510
:u       sta pgown,x
         dex
         dex
         bpl :u
         sta pknext
         lda #3
         sta pgnext
         rts

* the Ensoniq's RAM from address A, counting up. Leaves a php on the stack
* with interrupts off: the caller writes DOCDAT, then plp
docram   sta doc_t
         pla                    ; the return address
         php
         sei
         pha
         sep #$20
:w       ldal DOCCTL
         bmi :w
         ldal $E100CA
         and #$0F
         ora #$60               ; RAM, count
         stal DOCCTL
         rep #$20
         lda doc_t
         stal DOCADR
         rts

* quit: silent, and the oscillators as they were
docexit  lda doc_on
         beq :r
         ldx #$A0
:h       lda #$01
         jsr docw
         inx
         cpx #$AC
         bcc :h
         lda doc_e1
         and #$00FF
         ldx #$E1
         jsr docw
         stz doc_on
:r       rts

* oscillator X (0-11): volume A, written only if it changes
oscvol   sep #$20
         cmp ovolc,x
         beq :r
         sta ovolc,x
         rep #$20
         and #$00FF
         pha
         txa
         ora #$40
         tax
         pla
         jmp docw
:r       rep #$20
         rts

* oscillator X: frequency A
oscfrq   pha
         phx
         and #$00FF
         jsr docw
         pla
         ora #$20
         tax
         pla
         xba
         and #$00FF
         jmp docw

* oscillator X: wave page A
oscpag   sep #$20
         cmp opagc,x
         beq :r
         sta opagc,x
         rep #$20
         and #$00FF
         pha
         txa
         ora #$80
         tax
         pla
         jmp docw
:r       rep #$20
         rts

* ---- main loop ----
adsvc    jsr spktone
         lda oany
         and #$00FF
         beq :tick
         jsr docinit
         sep #$20
         stz oany
         rep #$20
         lda #1
         sta ad_run
         jsr drmode
         ldx #0                 ; channels with news
:c       lda odirty,x
         and #$00FF
         beq :k
         sep #$20
         stz odirty,x
         rep #$20
         stx o_ch
         jsr chset
         ldx o_ch
:k       txa                    ; a key pressed since the last time
         lsr
         tay
         lda okey,y
         and #$00FF
         beq :n
         sep #$20
         lda #0
         sta okey,y
         rep #$20
         lda #1
         sta oph,x              ; modulator and carrier: attack
         sta oph+18,x
         lda #$FF80             ; (the level starts from silence)
         sta oatt,x
         sta oatt+18,x
         stx o_ch
         jsr chatk
         ldx o_ch
:n       inx
         inx
         cpx #18
         bcc :c
         jsr drums
:tick    lda ad_run
         beq :r
         lda tnow
         cmp ad_tick
         beq :r
         sec
         sbc ad_tick
         ldx tnow
         stx ad_tick
         cmp #6                 ; at most 6 steps at once
         bcc :t
         lda #6
:t       pha
         jsr envall
         pla
         dec
         bne :t
         jmp output
:r       rts

* a rate that is over at once does not wait for the next tick
chatk    ldx o_ch
         jsr env1
         lda o_ch
         clc
         adc #18
         tax
         jsr env1
         jmp out1

* channel o_ch: its settings from the registers
chset    lda o_ch
         lsr
         tay                    ; Y = channel
         lda oreg+$A0,y
         and #$00FF
         sta o_fn
         lda oreg+$B0,y
         and #$0003
         xba
         ora o_fn
         sta o_fn               ; F-number
         lda oreg+$B0,y
         lsr
         lsr
         and #$0007
         sta o_bl               ; block
         ldx o_ch
         lda oreg+$B0,y
         and #$0020
         sta ogate,x
         lda o_fn               ; key code: block * 2 + F-number bit 9
         xba
         lsr
         and #$0001
         sta o_t
         lda o_bl
         asl
         ora o_t
         sta o_kc
         lda o_fn               ; key scale level at 6 dB/octave
         lsr
         lsr
         lsr
         lsr
         lsr
         lsr
         and #$000F
         tax
         lda oksl,x
         and #$00FF
         asl
         asl
         sta o_ksl
         lda #8
         sec
         sbc o_bl
         asl
         asl
         asl
         asl
         asl
         eor #$FFFF
         sec
         adc o_ksl
         bpl :k1
         lda #0
:k1      sta o_ksl
         lda opofm,y            ; the modulator's registers
         and #$00FF
         tay
         ldx o_ch
         jsr opset
         lda o_mul
         sta o_mm
         lda o_ws
         sta o_wm
         lda o_ch
         lsr
         tay
         lda opofm,y
         and #$00FF
         clc
         adc #3
         tay
         lda o_ch
         clc
         adc #18
         tax
         jsr opset
* the wave's multiple: the largest common divisor of the two MULTs, up to 8
         ldx #8
:g1      stx o_g
         lda o_mul
:g2      cmp o_g
         bcc :g3
         sbc o_g
         bra :g2
:g3      tay
         bne :g5
         lda o_mm
:g4      cmp o_g
         bcc :g6
         sbc o_g
         bra :g4
:g6      tay
         beq :g7
:g5      dex                    ; (1 always is)
         bra :g1
:g7      ldy #0                 ; both MULTs / the multiple
         lda o_mul
:d1      sec
         sbc o_g
         bcc :d2
         iny
         bra :d1
:d2      sty o_t
         ldy #0
         lda o_mm
:d3      sec
         sbc o_g
         bcc :d4
         iny
         bra :d3
:d4      tya
         xba
         ora o_t
         sta o_cm               ; carrier low, modulator high
         ldx o_g                ; frequency = F-number * multiple ...
         lda oreg+$BD           ; (the tom: the modulator's own)
         and #$0020
         beq :nt
         lda o_ch
         cmp #16
         bne :nt
         ldx o_mm
:nt      lda #0
:m1      clc
         adc o_fn
         dex
         bne :m1
         ldx o_bl               ; ... * 2 ^ (block - 4)
         cpx #4
         bcs :up
:dn      lsr
         inx
         cpx #4
         bcc :dn
         bra :fq
:up      beq :fq
         asl
         bcs :hi
         dex
         cpx #4
         bra :up
:hi      lda #0                 ; (beyond hearing)
:fq      sta o_t
         lda oreg+$BD           ; (channel 7 as drums has its own)
         and #$0020
         beq :fw
         lda o_ch
         cmp #14
         beq :nf
:fw      lda o_ch
         lsr
         tax
         lda o_t
         jsr oscfrq
:nf
* the patch: the MULTs, the waveforms, feedback and connection
         lda o_ch
         lsr
         tay
         lda oreg+$C0,y
         and #$000F
         asl
         asl
         ora o_wm
         asl
         asl
         ora o_ws               ; feedback 5-7, connection 4, waves 2-3, 0-1
         sta o_pw
         ldx #0
:f1      lda pkcm,x
         cmp o_cm
         bne :f2
         lda pkw,x
         cmp o_pw
         beq :fd
:f2      inx
         inx
         cpx #NPATCH*2
         bcc :f1
:fx      ldx pknext             ; a new one, in place of the oldest that
         txa                    ; no channel is using
         inc
         inc
         cmp #NPATCH*2
         bcc :f3
         lda #0
:f3      sta pknext
         ldy #16
:f5      txa
         cmp opk,y
         beq :fx
         dey
         dey
         bpl :f5
         lda o_cm
         sta pkcm,x
         lda o_pw
         sta pkw,x
         phx
         txa
         asl
         asl
         asl
         tax
         ldy #8                 ; none of its waves is there
:f4      stz pkpage,x
         inx
         inx
         dey
         bne :f4
         plx
:fd      txa
         ldx o_ch
         sta opk,x
         lda #$FFFF             ; (look for the wave again)
         sta olev,x
         rts

* operator X (channel * 2, + 18 for the carrier), registers at offset Y
opset    lda oreg+$20,y
         sta o_t
         and #$000F
         phx
         tax
         lda omul,x
         plx
         and #$00FF
         sta o_mul
         lda o_t                ; EGT: hold at the sustain level
         and #$0020
         sta ohold,x
         lda o_kc               ; the rates get the key code, or a quarter
         sta o_ks
         lda o_t
         and #$0010
         bne :ks
         lsr o_ks
         lsr o_ks
:ks      lda oreg+$E0,y
         and #$0003
         sta o_ws
         lda oreg+$40,y
         and #$003F             ; total level: .75 dB steps
         asl
         asl
         sta otl,x
         lda oreg+$40,y         ; key scale level: 0, 3, 1.5, 6 dB/octave
         and #$00C0
         beq :nl
         cmp #$0080
         beq :l1
         bcs :l2
         lda o_ksl              ; $40: 3 dB
         lsr
         bra :la
:l1      lda o_ksl              ; $80: 1.5 dB
         lsr
         lsr
         bra :la
:l2      lda o_ksl              ; $C0: 6 dB
:la      clc
         adc otl,x
         sta otl,x
:nl      lda oreg+$60,y
         sta o_t
         lsr
         lsr
         lsr
         lsr
         and #$000F
         jsr :rate
         phy
         tay
         lda oatk,y
         sta oar,x
         ply
         lda o_t
         and #$000F
         jsr :rate
         phy
         tay
         lda odec,y
         sta odr,x
         ply
         lda oreg+$80,y
         sta o_t
         and #$000F
         jsr :rate
         phy
         tay
         lda odec,y
         sta orr,x
         ply
         lda o_t                ; sustain level: 3 dB steps, 15 = 93 dB
         and #$00F0
         cmp #$00F0
         bne :s
         lda #$01F0
:s       asl                    ; n * 16 units * 128
         asl
         asl
         asl
         asl
         asl
         asl
         sta osl,x
         rts
* rate 0-15 -> offset in the tables: (4 * rate + key scale, up to 63) * 2
:rate    beq :r0
         asl
         asl
         clc
         adc o_ks
         cmp #64
         bcc :r0
         lda #63
:r0      asl
         rts

* one step of every envelope
envall   ldx #34
:l       lda oph,x
         beq :n
         jsr env1
:n       dex
         dex
         bpl :l
         rts

* operator X: oph 0 off, 1 attack, 2 decay, 3 sustain, 4 release;
* oatt: attenuation, 1/128 of .1875 dB
env1     lda oph,x
         beq :r
         cmp #1
         beq :att
         cmp #4
         beq :rel
         jsr gate
         beq :off
         lda oph,x
         cmp #2
         bne :sus
         lda oatt,x
         clc
         adc odr,x
         bcs :sl
         cmp osl,x
         bcs :sl
         sta oatt,x
:r       rts
:sl      lda osl,x
         sta oatt,x
         lda #3
         sta oph,x
         rts
:sus     lda ohold,x            ; no hold: it goes on fading
         bne :r
         bra :rel1
:off     lda #4
         sta oph,x
:rel
:rel1    lda oatt,x
         clc
         adc orr,x
         bcs :end
         cmp #$FF80
         bcs :end
         sta oatt,x
         rts
:end     lda #$FF80
         sta oatt,x
         stz oph,x
         rts
:att     lda oatt,x             ; (a short note still attacks once)
         cmp #$8000
         bcc :a1
         lda #$8000
:a1      sec
         sbc oar,x
         bcs :a2
         lda #0
:a2      sta oatt,x
         bne :ag
         lda #2
         sta oph,x
:ag      jsr gate
         beq :off2
         rts
:off2    lda #4
         sta oph,x
         rts

* is operator X's key down? (Z: no) - the channel's, or its drum's
gate     txa
         cmp #18
         bcc :m
         sbc #18
:m       tay
         lda ogate,y
         bne :r
         cpy #12
         bcc :z
         lda oreg+$BD
         and #$0020
         beq :r
         lda oreg+$BD
         and odbit-12,x
:r       rts
:z       lda #0
         rts

* the drums that started (BD): BD both operators of channel 6, HH the
* modulator of 7, SD its carrier, TT the modulator of 8, CY its carrier
drums    php
         sei
         lda odrum
         stz odrum
         plp
         mx %00
         and #$001F
         sta o_t
         beq :r
         lda oreg+$BD
         and #$0020
         beq :r
         ldx #34
:l       lda odbit-12,x
         and o_t
         beq :n
         lda #1
         sta oph,x
         lda #$FF80
         sta oatt,x
:n       dex
         dex
         cpx #28
         bne :n2
         ldx #16                ; from the carriers 6-8 to the modulators
:n2      cpx #12
         bcs :l
:r       rts

* volumes and waves of all the voices
output   stz o_ch
:l       jsr out1
         lda o_ch
         inc
         inc
         sta o_ch
         cmp #18
         bcc :l
         rts

* the attenuation of operator X in units, total: A
opatt    lda oph,x
         beq :no
         lda oatt,x
         asl                    ; / 128
         xba
         and #$00FF
         bcc :b
         ora #$0100
:b       clc
         adc otl,x
         cmp #511
         bcc :r
:no      lda #511
:r       rts

* A = attenuation (0-511) -> volume
attvol   tay
         lda ovol,y
         and #$00FF
         rts

* channel o_ch
out1     lda o_ch
         cmp #14
         bcc :fm
         lda oreg+$BD           ; 7 and 8 are drums?
         and #$0020
         beq :fm
         jmp outdr
:fm      lda o_ch
         clc
         adc #18
         tax
         jsr opatt              ; the carrier
         sta o_ac
         ldx o_ch
         jsr opatt              ; the modulator
         sta o_am
         ldx o_ch               ; added together (connection 1)?
         lda opk,x
         tay
         lda pkw,y
         and #$0010
         beq :ser
         lda o_am               ; the louder one gives the volume, the
         sec                    ; modulator's level is what it has less
         sbc o_ac
         bcs :a1
         lda o_am
         sta o_ac
         lda #0
:a1      sta o_am
:ser     lda o_ac
         jsr attvol
         sta o_vol
         beq :v                 ; silent: the wave does not matter
         lda o_am
         lsr
         lsr
         lsr
         lsr
         cmp #15
         bcc :l1
         lda #15
:l1      ldx o_ch
         cmp olev,x
         beq :v
         sta olev,x
         sta o_lev
         lda opk,x
         sta o_pk
         asl                    ; its wave, if it is there already
         asl
         asl
         clc
         adc o_lev
         tay
         lda pkpage,y
         and #$00FF
         bne :pg
         jsr adgen
:pg      pha
         lda o_ch
         lsr
         tax
         pla
         jsr oscpag
:v       lda o_ch
         lsr
         tax
         lda o_vol
         jmp oscvol

* channel o_ch (7 or 8) as drums: SD on oscillator 7 and HH on 10 (noise),
* TT on 8 (a sine), CY on 9 (noise)
outdr    lda o_ch
         cmp #14
         bne :c8
         ldx #14+18
         ldy #7
         jsr :v
         ldx #14
         ldy #10
         bra :v
:c8      ldx #16
         ldy #8
         jsr :v
         ldx #16+18
         ldy #9
:v       phy
         jsr opatt
         jsr attvol
         plx
         jmp oscvol

* the drums come on (BD bit 5) or go: oscillators 7, 9 and 10 play noise
drmode   lda oreg+$BD
         and #$0020
         cmp od_on
         bne :go
         rts
:go      sta od_on
         ldy #4
:l       phy
         ldx odosc,y
         lda od_on
         beq :n1
         lda odfrq,y
         jsr oscfrq
         ply
         phy
         ldx odosc,y
         lda #$F0
         jsr oscpag
:n1      ply
         phy
         ldx odosc,y
         lda #0
         jsr oscvol
         ply
         phy
         lda odosc,y
         ora #$C0
         tax
         lda od_on
         beq :sz
         lda #$24               ; 4096 bytes, resolution 4
:sz      jsr docw
         ply
         dey
         dey
         bpl :l
         ldx #8
         lda #2                 ; the tom's sine
         jsr oscpag
         lda #$FFFF
         sta olev+14
         sta olev+16
         lda #$0001             ; channels 7 and 8: again
         sta odirty+14
         sta odirty+16
         rts

* ---- the wave of patch o_pk (offset) at the level o_lev -> A = its page
adgen    ldx o_pk
         lda pkcm,x
         sep #$20
         sta g_cm+1
         xba
         sta g_mm+1
         rep #$20
         lda pkw,x
         sta o_t                ; waveforms, feedback, connection
         and #$0003
         xba
         clc
         adc #ow0
         sta g_cw+1
         sta g_cw2+1
         lda o_t
         lsr
         lsr
         and #$0003
         xba
         clc
         adc #ow0
         sta g_mw+1
         lda o_lev
         asl
         tay
         lda o_t                ; table 1: the modulator's output -> the
         and #$0010             ; carrier's phase, or a smaller output
         sta g_add
         bne :add
         lda ostep,y
         bra :t0
:add     lda oamp,y
:t0      ldx #0
         jsr optab
         lda o_t                ; table 2: feedback 1-7, / 128 ... / 2
         and #$00E0
         beq :f0
         lsr
         lsr
         lsr
         lsr
         lsr
         eor #$FFFF
         clc
         adc #9                 ; 8 - feedback
         pha
         lda o_lev
         asl
         tay
         plx
         lda ostep,y
:fs      lsr
         dex
         bne :fs
:f0      ldx #256
         jsr optab
         sep #$30
         mx %11
         stz g_mp
         stz g_cp
         lda #$80
         sta g_s1
         sta g_s2
         stz g_n
g_loop   lda g_s1               ; feedback: the mean of the last two
         clc
         adc g_s2
         ror
         eor #$80
         tax
         lda g_s1
         sta g_s2
         lda g_tab+256,x
         clc
         adc g_mp
         tax
g_mw     lda ow0,x              ; the modulator (the address is patched)
         tay
         eor #$80
         sta g_s1
         lda g_mp
         clc
g_mm     adc #0
         sta g_mp
         lda g_add
         bne g_sum
         lda g_tab,y
         clc
         adc g_cp
         tax
g_cw     lda ow0,x              ; the carrier
         eor #$80
         bra g_put
g_sum    ldx g_cp
         lda g_tab,y
         eor #$80
         sta g_t
g_cw2    lda ow0,x
         eor #$80
         clc
         adc g_t
         ror
g_put    bne g_nz
         inc                    ; a zero would stop the oscillator
g_nz     ldx g_n
         sta g_buf,x
         lda g_cp
         clc
g_cm     adc #0
         sta g_cp
         inc g_n
         bne g_loop
         rep #$30
         mx %00
* a page of the Ensoniq's RAM: the oldest one that no channel plays
         lda pgnext
:p1      inc
         cmp #$F0
         bcc :p2
         lda #3
:p2      sta pgnext
         ldx #8
:p3      lda opagc,x
         eor pgnext
         and #$00FF
         beq :p4
         dex
         bpl :p3
         bra :p5
:p4      lda pgnext
         bra :p1
:p5      lda pgnext
         asl
         tay
         ldx pgown,y            ; whose was it? (offset + 1)
         beq :p6
         lda pkpage-1,x
         eor pgnext
         and #$00FF
         bne :p6
         sep #$20
         stz pkpage-1,x
         rep #$20
:p6      lda o_pk
         asl
         asl
         asl
         clc
         adc o_lev
         tax
         inc
         sta pgown,y
         sep #$20
         lda pgnext
         sta pkpage,x
         rep #$20
         lda pgnext
         xba
         jsr docram
         sep #$20
         ldx #0
:c       lda g_buf,x
         stal DOCDAT
         inx
         cpx #256
         bcc :c
         plp                    ; (docram's php)
         mx %00
         lda pgnext
         rts

* g_tab + X: 256 signed products with A (8.8), indexed by the signed byte
optab     sta g_step
         txa
         clc
         adc #g_tab
         sta g_p1+1
         sta g_p2+1
         stz g_acc
         ldx #0                 ; 0, 1 ... 128
         ldy #0                 ; 0, 255 ... 128
g_tl     lda g_acc
         xba
         sep #$20
g_p1     sta g_tab,x
         eor #$FF
         inc
g_p2     sta g_tab,y
         rep #$20
         lda g_acc
         clc
         adc g_step
         sta g_acc
         tya
         dec
         and #$00FF
         tay
         inx
         cpx #129
         bcc g_tl
         rts

* ---- the PC speaker as a tone ----
* channel 2 of the PIT (mx %11), X = the port - 40
         mx %11
p2wr     lda acc_val
         cpx #3
         bne :dat
         and #$C0
         cmp #$80
         bne :r
         lda acc_val
         and #$30
         beq :r                 ; (latch)
         sta p2_rw
         stz p2_hi
         rts
:dat     cpx #2
         bne :r
         ldx p2_rw
         cpx #$10
         beq :lo
         cpx #$20
         beq :hi
         ldx p2_hi
         bne :hi
         sta p2_lo
         inc p2_hi
         rts
:lo      sta p2_cnt
         stz p2_cnt+1
         rts
:hi      sta p2_cnt+1
         stz p2_hi
         lda p2_rw
         cmp #$20
         beq :z
         lda p2_lo
         sta p2_cnt
         rts
:z       stz p2_cnt
:r       rts
         mx %00

* main loop: gate and speaker on, it sounds: a square wave of 1193182 / count
* Hz, on oscillator 11 (3145736 / count, about 48 * 65536 / count)
spktone  lda spk_off
         bne :off
         lda spk_last
         and #$0003
         cmp #3
         bne :off
         lda p2_cnt
         cmp #60                ; over 20 kHz: nothing
         bcs :on
:off     lda #0
:on      cmp sp_cnt
         beq :r
         sta sp_cnt
         cmp #0
         bne :go
         lda doc_on
         beq :r
         lda #0
         ldx #11
         jmp oscvol
:go      jsr docinit
         ldx #11
         lda #1
         jsr oscpag
         ldy #16
         stz sp_q
         lda #48
:d       asl
         bcs :s
         cmp sp_cnt
         bcc :n
:s       sbc sp_cnt
         sec
:n       rol sp_q
         dey
         bne :d
         lda sp_q
         ldx #11
         jsr oscfrq
         ldx #11
         lda #90
         jmp oscvol
:r       rts

* the settings open: silence (the notes come back by themselves)
adquiet  lda doc_on
         beq :r
         ldx #11
:l       phx
         lda #0
         jsr oscvol
         plx
         dex
         bpl :l
         stz sp_cnt
:r       rts

opofm    dfb 0,1,2,8,9,10,16,17,18,0
odbit    dw $10,1,4,0,0,0,0,0,0,$10,8,2
odosc    dw 7,9,10
odfrq    dw 260,440,512
adl_off  dw 0                   ; ADLIB OFF
ad_run   dw 0
ad_tick  dw 0
oany     dw 0
ostat    dw 0
odrum    dw 0
od_on    dw 0
okey     ds 10
odirty   ds 20
oreg     ds 256
doc_on   dw 0
doc_e1   dw 0
doc_t    dw 0
di_n     dw 0
o_ch     dw 0
o_fn     dw 0
o_bl     dw 0
o_kc     dw 0
o_ks     dw 0
o_ksl    dw 0
o_mul    dw 0
o_mm     dw 0
o_ws     dw 0
o_wm     dw 0
o_g      dw 0
o_cm     dw 0
o_pw     dw 0
o_t      dw 0
o_ac     dw 0
o_am     dw 0
o_vol    dw 0
o_lev    dw 0
o_pk     dw 0
* the operators: 9 modulators, 9 carriers
oph      ds 36
oatt     ds 36
otl      ds 36
oar      ds 36
odr      ds 36
osl      ds 36
orr      ds 36
ohold    ds 36
* the channels
ogate    ds 18
opk      ds 18
olev     ds 18
ovolc    ds 16
opagc    ds 16
pknext   dw 0
pgnext   dw 0
pkcm     ds NPATCH*2
pkw      ds NPATCH*2
pkpage   ds NPATCH*16
pgown    ds 512
g_step   dw 0
g_acc    dw 0
g_add    dw 0
g_mp     dw 0
g_cp     dw 0
g_s1     dw 0
g_s2     dw 0
g_n      dw 0
g_t      dw 0
g_tab    ds 512
g_buf    ds 256
p2_rw    dw $30
p2_hi    dw 0
p2_lo    dw 0
p2_cnt   dw 0
sp_cnt   dw 0
sp_q     dw 0
