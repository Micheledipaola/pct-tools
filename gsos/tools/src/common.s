* GS Transporter Tools - what both segments use: each has its own copy, with
* its own data, as routines and tables are reached with 16-bit addresses.
* Standard File, alerts, the windows' frame and controls, small things.
RP       = $F0                  ; our direct page: a long pointer, a handle
* loadstr: rPString A of the resource fork: RP points to it, its length in A;
* C set, and 0: it is not there
loadstr  sta lt
         pha
         pha
         pea $8006
         pea 0
         lda lt
         pha
         TOOL $0E1E             ; LoadResource
         pla
         sta RP+4
         pla
         sta RP+6
         bcs :no
         ldy #2
         lda [RP+4],y
         sta RP+2
         lda [RP+4]
         sta RP
         lda [RP]
         and #$00FF
         clc
         rts
:no      lda #0
         rts
* getstr: rPString A as a C string at X, Y characters at most; its length in A
getstr   stx gs_to
         sty gs_max
         jsr loadstr
         cmp gs_max
         bcs :n
         sta gs_max
:n       ldx gs_to
         ldy #0
         sep #$20
:l       cpy gs_max
         bcs :z
         iny
         lda [RP],y
         sta: 0,x
         inx
         bra :l
:z       lda #0
         sta: 0,x
         rep #$20
         lda gs_max
         rts

* an alert from rAlertString A; returns the button in A
alert    sta aid
         pha                    ; result
         pea 4                  ; awResource: the ref is a resource ID
         pea 0                  ; no substitution strings
         pea 0
         pea 0                  ; the ID
         lda aid
         pha
         TOOL $590E             ; AlertWindow
         pla
         rts

* putfile with a name to start from that is rPString X
putname  pha
         txa
         ldx #pnbuf+2
         ldy #32
         jsr getstr
         sta pnbuf
         pla
         ldx #pnbuf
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
         pea 170
         TOOL $3C04             ; LineTo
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

upc      cmp #'a'
         bcc :r
         cmp #'z'+1
         bcs :r
         and #$DF
:r       rts
* ---- their data ----
pf_prompt dw 0
pf_name  dw 0
pnbuf    dw 0                   ; putname's: a GS/OS string
         ds 34
nsubs    dw 0
subs     adrl 0,0,0,0,0,0,0,0,0,0
sub0     ds 260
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
dsparm   dw 1
dspath   adrl 0
lt       dw 0
gs_to    dw 0
gs_max   dw 0
swin     adrl 0
stp      dw 0
sid      dw 0
hit      dw 0
tch      dw 0
cnt      dw 0
num      dw 0
sdst     dw 0
aid      dw 0
userid   dw 0
pbank    dw 0
taskrec  dw 0                   ; what
         adrl 0                 ; message
         adrl 0                 ; when
         adrl 0                 ; where
         dw 0                   ; modifiers
tdata    adrl 0                 ; taskData: item, menu
         adrl $001FFFFF         ; taskMask
         adrl 0                 ; lastClickTick
         dw 0                   ; clickCount
         adrl 0                 ; taskData2
         adrl 0                 ; taskData3
         adrl 0                 ; taskData4
         adrl 0                 ; lastClickPt
