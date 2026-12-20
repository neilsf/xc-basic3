SUB VBLANK_NMI_ENABLE(is_enabled AS BYTE) SHARED STATIC
	ASM
		lda PPUCTRL_SHADOW
		and #%01111111
		sta PPUCTRL_SHADOW
		lda {is_enabled}
		and #%00000001
		REPEAT 7
			asl
		REPEND
		ora PPUCTRL_SHADOW
		sta PPUCTRL_SHADOW
		sta PPUCTRL
	END ASM
END SUB

SUB SPRITES_ENABLE(is_enabled AS BYTE) SHARED STATIC
	ASM
		lda PPUMASK_SHADOW
		and #%11101111
		sta PPUMASK_SHADOW
		lda {is_enabled}
		and #%00000001
		REPEAT 4
		asl
		REPEND
		ora PPUMASK_SHADOW
		sta PPUMASK_SHADOW
		sta PPUMASK
	END ASM
END SUB

SUB SPRITES_SET_PATTERNTBL(tbl_no AS BYTE) SHARED STATIC
	ASM
		lda PPUCTRL_SHADOW
		and #%11110111
		sta PPUCTRL_SHADOW
		lda {tbl_no}
		and #%00000001
		REPEAT 3
			asl
		REPEND
		ora PPUCTRL_SHADOW
		sta PPUCTRL_SHADOW
		sta PPUCTRL
	END ASM
END SUB

SUB SPRITES_SET_DBLHEIGHT(is_enabled AS BYTE) SHARED STATIC
	ASM
		lda PPUCTRL_SHADOW
		and #%11011111
		sta PPUCTRL_SHADOW
		lda {is_enabled}
		and #%00000001
		REPEAT 5
			asl
		REPEND
		ora PPUCTRL_SHADOW
		sta PPUCTRL_SHADOW
		sta PPUCTRL
	END ASM
END SUB

SUB BG_ENABLE(is_enabled AS BYTE) SHARED STATIC
	ASM
		lda PPUMASK_SHADOW
		and #%11110111
		sta PPUMASK_SHADOW
		lda {is_enabled}
		and #%00000001
		REPEAT 3
		asl
		REPEND
		ora PPUMASK_SHADOW
		sta PPUMASK_SHADOW
		sta PPUMASK
	END ASM
END SUB

SUB BG_SET_PATTERNTBL(tbl_no AS BYTE) SHARED STATIC
	ASM
		lda PPUCTRL_SHADOW
		and #%11101111
		sta PPUCTRL_SHADOW
		lda {tbl_no}
		and #%00000001
		REPEAT 4
			asl
		REPEND
		ora PPUCTRL_SHADOW
		sta PPUCTRL_SHADOW
		sta PPUCTRL
	END ASM
END SUB

SUB COLOR_FILTER(r AS BYTE, g AS BYTE, b AS BYTE) SHARED STATIC
	ASM
		lda PPUMASK_SHADOW
		and #%00011111
		sta PPUMASK_SHADOW
		lda {r}
		and #%00000001
		REPEAT 5
		asl
		REPEND
		ora PPUMASK_SHADOW
		sta PPUMASK_SHADOW
		lda {g}
		and #%00000001
		REPEAT 6
		asl
		REPEND
		ora PPUMASK_SHADOW
		sta PPUMASK_SHADOW
		lda {b}
		and #%00000001
		REPEAT 7
		asl
		REPEND
		ora PPUMASK_SHADOW
		sta PPUMASK_SHADOW
		sta PPUMASK
	END ASM
END SUB

SUB GREYSCALE_ENABLE(is_enabled AS BYTE) SHARED STATIC
	ASM
		; Greyscale is bit 0 of PPUMASK
		lda PPUMASK_SHADOW
		and #%11111110
		sta PPUMASK_SHADOW
		lda {is_enabled}
		and #%00000001
		ora PPUMASK_SHADOW
		sta PPUMASK_SHADOW
		sta PPUMASK
	END ASM
END SUB

SUB WAIT_FRAME() SHARED STATIC
	ASM
		lda FC
.1
		cmp FC
		beq .1
    END ASM
END SUB

SUB LOAD_PALETTE(addr AS WORD) SHARED STATIC
	ASM
		lda {addr}
		sta R0
		lda {addr} + 1
		sta R0 + 1
		
		; Set address increment to 1
		lda PPUCTRL_SHADOW
		and #%11111011
		sta PPUCTRL_SHADOW
		sta PPUCTRL
		
		lda PPUSTATUS
		lda #$3F
		sta PPUADDR
		lda #$00
		sta PPUADDR
		ldy #$00
.1
		lda (R0),y
		sta PPUDATA
		iny
		cpy #$20            
		bne .1
	END ASM
END SUB

SUB MEMCPYMV (srcAddr AS WORD FAST, targetAddr AS WORD, cntBytes AS WORD) SHARED STATIC
	ASM
		lda PPUCTRL_SHADOW
		and #%11111011
		sta PPUCTRL_SHADOW
		sta PPUCTRL
		
		lda PPUSTATUS
		lda {targetAddr} + 1
		sta PPUADDR
		lda {targetAddr}
		sta PPUADDR
		
		; Copy the low byte of the count, then whole pages
		ldy #0
		ldx {cntBytes}
		beq .pages
.loop1
		lda ({srcAddr}),y
		sta PPUDATA
		iny
		dex
		bne .loop1
		
		; Y = number of bytes copied. Advance the source pointer
		tya
		clc
		adc {srcAddr}
		sta {srcAddr}
		bcc .pages
		inc {srcAddr} + 1
		
.pages
		ldx {cntBytes} + 1
		beq .q
.loop2o
		ldy #0
.loop2i
		lda ({srcAddr}),y
		sta PPUDATA
		iny
		bne .loop2i
		inc {srcAddr} + 1
		dex
		bne .loop2o
.q	
	END ASM
END SUB

SUB VMEMSET (vAddr AS WORD, cntBytes AS WORD, value AS BYTE) SHARED STATIC
	ASM
		lda PPUCTRL_SHADOW
		and #%11111011
		sta PPUCTRL_SHADOW
		sta PPUCTRL
	    
	    lda PPUSTATUS
		lda {vaddr} + 1
		sta PPUADDR
		lda {vaddr}
		sta PPUADDR
		lda {value}
		
		ldx {cntbytes}
		ldy {cntbytes} + 1
		; Write the low byte of the count, then whole pages
		cpx #0
		beq .pages
.loop1
		sta PPUDATA
		dex
		bne .loop1
.pages
		cpy #0
		beq .q
.loop2o
		ldx #0 ; 256 bytes
.loop2i
		sta PPUDATA
		dex
		bne .loop2i
		dey
		bne .loop2o
.q
	END ASM
END SUB

SUB DRAW_ROW (nametblNo AS BYTE, x AS BYTE, y AS BYTE, srcAddr AS WORD, cntBytes AS BYTE) SHARED STATIC
	ASM
		ldx NEXTBUFADDR
		beq .q
		; The type byte makes the entry valid for the NMI handler, so it is
		; written last. Otherwise an NMI in the middle of this routine would draw
		; an incomplete entry.
		stx R4
		lda {nametblNo}
		sta R3
		ldy {x}
		lda {y}
		sta R0
		import I_CALC_NAMETBLADDR
		jsr CALC_NAMETBLADDR
		inx
		lda R0 + 1
		sta $00,x
		inx
		lda R0
		sta $00,x
		inx
		lda {srcAddr}
		sta $00,x
		inx
		lda {srcAddr} + 1
		sta $00,x
		inx
		lda {cntBytes}
		sta $00,x
		inx
		stx NEXTBUFADDR
		ldx R4
		lda #1
		sta $00,x
.q		
	END ASM
END SUB

SUB DRAW_COL (nametblNo AS BYTE, x AS BYTE, y AS BYTE, srcAddr AS WORD, cntBytes AS BYTE) SHARED STATIC
	ASM
		ldx NEXTBUFADDR
		beq .q
		; The type byte makes the entry valid for the NMI handler, so it is
		; written last. Otherwise an NMI in the middle of this routine would draw
		; an incomplete entry.
		stx R4
		lda {nametblNo}
		sta R3
		ldy {x}
		lda {y}
		sta R0
		import I_CALC_NAMETBLADDR
		jsr CALC_NAMETBLADDR
		inx
		lda R0 + 1
		sta $00,x
		inx
		lda R0
		sta $00,x
		inx
		lda {srcAddr}
		sta $00,x
		inx
		lda {srcAddr} + 1
		sta $00,x
		inx
		lda {cntBytes}
		sta $00,x
		inx
		stx NEXTBUFADDR
		ldx R4
		lda #$FF
		sta $00,x
.q		
	END ASM
END SUB
