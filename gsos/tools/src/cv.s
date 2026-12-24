* GS Transporter Tools - the second segment: Exchange > Convert Files... It is
* a program of its own, in another bank: gst.s calls convent (a long call)
* with the user ID in A. Buffers and shared routines are its own copies.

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

convent  ent
         phb
         phk
         plb
         sta userid
         phb
         phb
         pla
         and #$00FF
         sta pbank
         jsr convert
         plb
         rtl

         put common.s
         put convert.s
         put cvtabs.s
         put tables.s
         put styles.s
         put setico.s
cfbuf    ds 8192                ; the file read, a row being made
cfout    ds 8448                ; the file written, a record being read
