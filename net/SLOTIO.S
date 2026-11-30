; SLOTIO - a PC Transporter driver (AEPC.DRIVERS, ProDOS type $6D):
; the I/O registers of one Apple II slot, as PC I/O ports.
;
;   ports 300h-30Fh   the 16 registers $C080+slot*16 .. +$F (read/write)
;   ports 310h-315h   block transfer: PC linear address (lo, mid, hi),
;                     count (lo, hi), register number (0-15)
;   port  316h        write 1: count bytes from the register to PC memory,
;                     write 2: count bytes from PC memory to the register
;
; With it a DOS program drives a card in another slot, such as an
; Uthernet II (W5100, registers +4..+7) or a CoGS (registers +0..+F).
; The slot is the one the Control Panel asks for when the driver is loaded.
;
; The layout follows AE's drivers: vectors, a probe, the Control Panel
; block (copied from AE's PIC driver), then the resident part, which
; AEPC.SYSTEM relocates: header, port table, init, code, data.
; MIT License. (C) 2026 Michele Di Paola and contributors.

	.org $1000
	.word probe, probe_end, probe, probe_end, probe_end, probe_end, probe_end
	.word res, code, end, code, code_end, code_end, code_end

probe:	SEC			; no signature to look for: ask for the slot
	RTS
	.fill 30, 0		; (AE's probe area is $20 bytes long)
probe_end:
	.fill 7, 0
; the Control Panel's page for the driver (AE's format, as in PICLPT1)
cp:	.byte $1b,$00,$04,$00
	.word cp+$12
	.byte $01
	.word cp+$18
	.byte $02
	.word cp+$1d
	.byte $03
	.word cp+$21
	.byte $03,$00
	.byte $27,$03,$00,$01,$01,$01
	.byte $27,$16,$22
	.word name
	.byte $27,$31
	.word name
	.byte $27,$27

; ---- resident ----
res:	.byte $00,$13
name:	.text "Slot I/O: Uthernet II / CoGS bridge V1.0"
	.text "NET"
	.byte 23
	.word $300, rd_reg, wr_reg
	.byte $0f
	.word $301, rd_reg, wr_reg
	.byte $f0
	.word $302, rd_reg, wr_reg
	.byte $0f
	.word $303, rd_reg, wr_reg
	.byte $f0
	.word $304, rd_reg, wr_reg
	.byte $0f
	.word $305, rd_reg, wr_reg
	.byte $f0
	.word $306, rd_reg, wr_reg
	.byte $0f
	.word $307, rd_reg, wr_reg
	.byte $f0
	.word $308, rd_reg, wr_reg
	.byte $0f
	.word $309, rd_reg, wr_reg
	.byte $f0
	.word $30a, rd_reg, wr_reg
	.byte $0f
	.word $30b, rd_reg, wr_reg
	.byte $f0
	.word $30c, rd_reg, wr_reg
	.byte $0f
	.word $30d, rd_reg, wr_reg
	.byte $f0
	.word $30e, rd_reg, wr_reg
	.byte $0f
	.word $30f, rd_reg, wr_reg
	.byte $f0
	.word $310, rd_par, wr_par
	.byte $0f
	.word $311, rd_par, wr_par
	.byte $f0
	.word $312, rd_par, wr_par
	.byte $0f
	.word $313, rd_par, wr_par
	.byte $f0
	.word $314, rd_par, wr_par
	.byte $0f
	.word $315, rd_par, wr_par
	.byte $f0
	.word $316, rd_slot, wr_cmd
	.byte $0f
	.word init, poll, $0000

code:
; init: A = the slot, carry clear. Carry set: the driver is removed.
init:	BCC init1
	RTS
init1:	AND #$07
	STA slot
	ASL A
	ASL A
	ASL A
	ASL A
	ORA #$80
	STA iolo
	CLC
poll:	RTS

; a read of 300h-30Fh: the register, port number low byte in $74
rd_reg:	LDA $74
	AND #$0F
	ORA iolo
	STA rdop+1
rdop:	LDA $C080		; absolute: no dummy read of another register
	RTS

wr_reg:	PHA
	LDA $74
	AND #$0F
	ORA iolo
	STA wrop+1
	PLA
wrop:	STA $C080
	RTS

rd_par:	LDA $74
	AND #$07
	TAX
	LDA par,X
	RTS

wr_par:	PHA
	LDA $74
	AND #$07
	TAX
	PLA
	STA par,X
	RTS

; port 316h read: the slot number (to check the driver is there)
rd_slot: LDA slot
	RTS

; port 316h write: the block transfer, through the card's RAM pointer
wr_cmd:	STA cmd
	LDA $CF00		; keep the pointer: the main loop may be using it
	PHA
	LDA $CF01
	PHA
	LDA $CF02
	PHA
	LDA par
	STA $CF00
	LDA par+1
	STA $CF01
	LDA par+2
	STA $CF02
	LDA par+5
	AND #$0F
	ORA iolo
	STA brd+1
	STA bwr+1
	LDX par+3
	LDY par+4
	LDA cmd
	CMP #$01
	BEQ rloop
	CMP #$02
	BEQ wloop
	JMP done
rloop:	TXA
	BNE r1
	TYA
	BEQ done
	DEY
r1:	DEX
brd:	LDA $C080
	STA $CF03
	JMP rloop
wloop:	TXA
	BNE w1
	TYA
	BEQ done
	DEY
w1:	DEX
	LDA $CF03
bwr:	STA $C080
	JMP wloop
done:	PLA
	STA $CF02
	PLA
	STA $CF01
	PLA
	STA $CF00
	RTS
code_end:

slot:	.byte 0
iolo:	.byte $80
cmd:	.byte 0
par:	.byte 0,0,0,0,0,0,0,0
	.byte "(C) 2026 M. Di Paola, MIT License"
end:
