	MAC memset ; @pull
    IF !FPULL
      pla
      and #%00001111
      sta M65_SET_DST + 2
      pla
      sta M65_SET_DST + 1
      pla
      sta M65_SET_DST
    ELSE
      sta M65_SET_DST
      sty M65_SET_DST + 1
      txa
      and #%00001111
      sta M65_SET_DST + 2
    ENDIF
    pla
    sta M65_SET_COUNT + 1
    pla
    sta M65_SET_COUNT
    pla
    sta M65_SET_VALUE
    ; The DMA job list is in RAM, since the program may run from ROM
    import I_M65_DMA_SET
    jsr M65_DMA_SET
	ENDM

	MAC memcpy ; @pull
    ; Source address
    IF !FPULL
      pla
      and #%00001111
      sta M65_CPY_SRC + 2
      pla
      sta M65_CPY_SRC + 1
      pla
      sta M65_CPY_SRC
    ELSE
      sta M65_CPY_SRC
      sty M65_CPY_SRC + 1
      txa
      and #%00001111
      sta M65_CPY_SRC + 2
    ENDIF
    ; Dest address
    pla
    and #%00001111
    sta M65_CPY_DST + 2
    pla
    sta M65_CPY_DST + 1
    pla
    sta M65_CPY_DST
    ; Length
    pla
    sta M65_CPY_COUNT + 1
    pla
    sta M65_CPY_COUNT
    ; The DMA job list is in RAM, since the program may run from ROM
    import I_M65_DMA_CPY
    jsr M65_DMA_CPY
	ENDM
    
    MAC memshift ; @pull
    ; Source address
    IF !FPULL
      pla
      and #%00001111
      sta M65_SHF_SRC + 2
      pla
      sta M65_SHF_SRC + 1
      pla
      sta M65_SHF_SRC
    ELSE
      sta M65_SHF_SRC
      sty M65_SHF_SRC + 1
      txa
      and #%00001111
      sta M65_SHF_SRC + 2
    ENDIF
    ; Dest address
    pla
    and #%00001111
    sta M65_SHF_DST + 2
    pla
    sta M65_SHF_DST + 1
    pla
    sta M65_SHF_DST
    ; Length
    pla
    sta M65_SHF_COUNT + 1
    sta R1
    pla
    sta M65_SHF_COUNT
    sta R0
    dec R0
    bpl .1
    dec R1
.1
    ; Add length - 1 to source
    lda R0
    clc
    adc M65_SHF_SRC
    sta M65_SHF_SRC
    lda R1
    adc M65_SHF_SRC + 1
    sta M65_SHF_SRC + 1
    ; Add length - 1 to dst
    lda R0
    clc
    adc M65_SHF_DST
    sta M65_SHF_DST
    lda R1
    adc M65_SHF_DST + 1
    sta M65_SHF_DST + 1
    ; The DMA job list is in RAM, since the program may run from ROM
    import I_M65_DMA_SHF
    jsr M65_DMA_SHF
	ENDM
	
	MAC poke ; @pull
	; The program may run from ROM, so the operand of the STA
	; can't be patched. Write through a ZP pointer instead.
	IF !FPULL
	pla
	sta R0 + 1
	pla
	sta R0
	ELSE
	sta R0
	sty R0 + 1
	ENDIF
	ldy #0
	pla
	sta (R0),y
	ENDM
    
	; usage: poke {const address}
	MAC poke_constaddr ; @pull
	IF !FPULL
	pla
	ENDIF
	sta {1}
	ENDM
    
	; POKE (long address) - 45XX CPU only
	MAC pokel ; @pull
    IF !FPULL
	pla
	sta R6
	pla
	sta R5
	pla
	sta R4
	ELSE
	sta R4
	sty R5
	stx R6
	ENDIF
    lda #0
    sta R7
    ldz_imm #0
    pla
    sta_indz R4 
    ENDM
	
	; POKE (const long address) - 45XX CPU only
	MAC pokel_constaddr ; @pull
    ldx #<{1}
	stx R4
	ldx #>{1}
	stx R5
	ldx #[{1} >> 16]
    stx R6
	ldx #0
    stx R7
    ldz_imm #0
    IF !FPULL
    pla
    ENDIF
    sta_indz R4
    ENDM
    
    ; DOKE (long address) - 45XX CPU only
	MAC dokel ; @pull
    IF !FPULL
	pla
	sta R6
	pla
	sta R5
	pla
	sta R4
	ELSE
	sta R4
	sty R5
	stx R6
	ENDIF
    lda #0
    sta R7
    ldz_imm #1
    pla
    sta_indz R4
    dez
    pla
    sta_indz R4
	ENDM
    
	; DOKE (const long address) - 45XX CPU only
	MAC dokel_constaddr ; @pull
    ldx #<{1}
	stx R4
	ldx #>{1}
	stx R5
	ldx #[{1} >> 16]
    stx R6
	ldx #0
    stx R7
    IF !FPULL
      ldz_imm #1
      pla
      sta_indz R4
      dez
      pla
      sta_indz R4
    ELSE
      ldz_imm #0
      sta_indz R4
      tya
      inz
      sta_indz R4
    ENDIF
    ENDM

	MAC doke ; @pull
	IF !FPULL
	pla
	sta R1
	pla
	sta R0
	ELSE
	sta R0
	sty R1
	ENDIF
	ldy #$01
	pla
	sta (R0),y
	dey
	pla
	sta (R0),y
	ENDM
	
	; usage: doke {const address}
	MAC doke_constaddr ; @pull
	IF !FPULL
	pla
	sta {1} + 1
	pla
	sta {1}
	ELSE
	sta {1}
	sty {1} + 1
	ENDIF
	ENDM