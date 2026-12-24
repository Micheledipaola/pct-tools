* GS Transporter Tools - a GS/OS desktop application for the PC Transporter
* (C) 2026 Michele Di Paola - MIT License
* All the text (menus, alerts, window titles) is in the resource fork,
* built from res/strings_xx.py: a translation needs no change here.

         mx %00

GSOS     MAC
         jsl $E100A8
         dw ]1
         adrl ]2
         <<<
TOOL     MAC
         ldx #]1
         jsl $E10000
         <<<

* menu items (the same numbers as in res/gst.prez)
I_ABOUT  = $0100
I_NEWLN  = $0101
I_NEWDK  = $0102
I_QUIT   = $0103
I_DIAG   = $0104
I_RAM    = $0105
I_SETUP  = $0106
I_ENL    = $0107
I_SHARE  = $0108
I_HDIMG  = $0109
I_CLOSE  = 255
* alerts (rAlertString IDs)
A_ABOUT  = 1
A_NOTYET = 2

start    phk
         plb
         phb                    ; our bank, for long pointers to our data
         phb
         pla
         and #$00FF
         sta pbank
         sta userid             ; GS/OS gives the user ID in A
         TOOL $0201             ; TLStartUp
         pha
         TOOL $0202             ; MMStartUp
         pla
         sta userid
         pha                    ; StartUpTools: the tools in rToolStartup 1,
         pha                    ; the Resource Manager and our resource fork
         lda userid
         pha
         pea 2                  ; ref is a resource ID
         pea 0
         pea 1
         TOOL $1801
         sta err
         pla
         sta ssref
         pla
         sta ssref+2
         bcc :ok
         lda err
         brl fatal
:ok      pha                    ; the menu bar, from rMenuBar 1
         pha
         pea 2
         pea 0
         pea 1
         pea 0
         pea 0
         TOOL $430F             ; NewMenuBar2
         TOOL $120F             ; SetSysBar (the handle is on the stack)
         pea 0
         pea 0
         TOOL $390F             ; SetMenuBar(nil): the system bar
         pea 1
         TOOL $1E05             ; FixAppleMenu: desk accessories
         pha
         TOOL $130F             ; FixMenuBar
         pla
         TOOL $2A0F             ; DrawMenuBar
         TOOL $CA04             ; InitCursor

* ---- the event loop ----
loop     lda quitflag
         beq :go
         brl quit
:go      pha
         pea $FFFF
         lda pbank
         pha
         pea taskrec
         TOOL $1D0E             ; TaskMaster
         pla
         cmp #$0011             ; wInMenuBar
         beq :menu
         cmp #$0019             ; wInSpecial (Edit items, Close)
         beq :menu
         bra loop
:menu    jsr domenu
         pea 0                  ; the menu title back to normal
         lda tdata+2
         pha
         TOOL $2C0F             ; HiliteMenu
         bra loop

domenu   lda tdata              ; the item
         cmp #I_ABOUT
         bne :1
         lda #A_ABOUT
         jmp alert
:1       cmp #I_QUIT
         bne :2
         inc quitflag
         rts
:2       cmp #I_NEWDK
         bne :3
         jmp newdisk
:3       cmp #I_ENL
         bne :4
         jmp enlarge
:4       cmp #I_SETUP
         bne :5
         jmp settings
:5       cmp #I_SHARE
         bne :5b
         jmp sharewin
:5b      cmp #I_HDIMG
         bne :5c
         jmp hdwin
:5c      cmp #I_DIAG
         bne :6
         jmp diag
:6       cmp #I_RAM
         bne :7
         jmp ramtest
:7       cmp #I_NEWLN
         beq :ny
         rts
:ny      lda #A_NOTYET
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

quit     pea 1                  ; ShutDownTools (ref is a handle)
         lda ssref+2
         pha
         lda ssref
         pha
         TOOL $1901
         lda userid
         pha
         TOOL $0302             ; MMShutDown
         TOOL $0301             ; TLShutDown
         GSOS $2029;qparm       ; Quit
fatal    pha                    ; no tools: a system death message,
         pea 0                  ; with the error number
         pea 0
         TOOL $1503             ; SysFailMgr
         brk $00

         put disk.s
         put settings.s
         put diag.s
         put ramtest.s
         put card.s
         put setico.s

* ---- data ----
userid   dw 0
pbank    dw 0
ssref    adrl 0
quitflag dw 0
aid      dw 0
err      dw 0
qparm    dw 0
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
