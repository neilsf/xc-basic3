; ----------------------------------------------------------------
; XC=BASIC library variables, part 1: initialization
;
; The compiled program may run from ROM (e.g. from a cartridge),
; so the library must not contain variables, or any other data it
; writes to, inline in the code. All such variables are allocated in
; the variable segment instead (see libvars.asm), and are initialized
; by LIBVARS_INIT when the program starts.
;
; This file is included at the very end of the library, therefore all
; the imports are known here. It decides which variables are needed.
; libvars.asm uses the LV_* flags set here.
; ----------------------------------------------------------------

LV_ERR	SET 0
	IFCONST I_RUNTIME_ERROR_IMPORTED
LV_ERR	SET 1
	ENDIF

LV_RND	SET 0
	IFCONST I_RANDOMIZE_IMPORTED
LV_RND	SET 1
	ENDIF
	IFCONST I_RND_IMPORTED
LV_RND	SET 1
	ENDIF
	IFCONST I_RNDL_IMPORTED
LV_RND	SET 1
	ENDIF

LV_FMOD	SET 0
	IFCONST I_FMOD_IMPORTED
LV_FMOD	SET 1
	ENDIF

; SID sound shadow registers
LV_SID	SET 0
	IF USESFX
	  IF TARGET == c64 || TARGET == c128 || TARGET == mega65
LV_SID	SET 1
	  ENDIF
	ENDIF

; TED sound shadow register
LV_TED	SET 0
	IF USESFX
	  IF TARGET & c264
LV_TED	SET 1
	  ENDIF
	ENDIF

; VIC-II sprite collision flags
LV_SPR	SET 0
	IF USESPR
	  IF TARGET == c64 || TARGET == c128 || TARGET == mega65
LV_SPR	SET 1
	  ENDIF
	ENDIF

; IRQ variables, by target family
LV_IRQ_CIA	SET 0	; C64, C128, MEGA65
LV_IRQ_VIA	SET 0	; VIC-20, PET
LV_IRQ_TED	SET 0	; C16, Plus/4
LV_IRQ_X16	SET 0	; Commander X16
	IF USEIRQ == 1
	  IF TARGET == c64 || TARGET == c128 || TARGET == mega65
LV_IRQ_CIA	SET 1
	  ENDIF
	  IF TARGET & vic20 || TARGET & pet
LV_IRQ_VIA	SET 1
	  ENDIF
	  IF TARGET & c264
LV_IRQ_TED	SET 1
	  ENDIF
	  IF TARGET == x16
LV_IRQ_X16	SET 1
	  ENDIF
	ENDIF

; MEGA65 DMA job lists
LV_DMA_SET	SET 0
LV_DMA_CPY	SET 0
LV_DMA_SHF	SET 0
	IF TARGET == mega65
	  IFCONST I_M65_DMA_SET_IMPORTED
LV_DMA_SET	SET 1
	  ENDIF
	  IFCONST I_M65_DMA_CPY_IMPORTED
LV_DMA_CPY	SET 1
	  ENDIF
	  IFCONST I_M65_DMA_SHF_IMPORTED
LV_DMA_SHF	SET 1
	  ENDIF
	ENDIF

LIBVARS_INIT SUBROUTINE
	IF LV_ERR
	; No error so far, no custom error handler
	lda #0
	sta ERRNO
	sta ERR_VECTOR
	sta ERR_VECTOR + 1
	ENDIF
	IF LV_RND
	; The PRNG seed must not be zero
	lda #$80
	sta MATH_RND_EXP
	lda #$A5
	sta MATH_RND
	lda #$3C
	sta MATH_RND + 1
	lda #$5A
	sta MATH_RND + 2
	ENDIF
	IF LV_SID
	lda #0
	ldx #[FMVOLSHAD4 - VOICE1WF]
.sid
	sta VOICE1WF,x
	dex
	bpl .sid
	ENDIF
	IF LV_TED
	lda #WAVEPULSE
	sta V2WAVE
	ENDIF
	IF LV_SPR
	lda #0
	sta spritehit
	sta sprbghit
	sta sprcollr
	ENDIF
	IF LV_IRQ_CIA
	; Only system interrupts enabled
	lda #IRQ_SYSTEM
	sta IRQFLAGS
	ENDIF
	IF LV_IRQ_X16
	; Only VBLANK interrupts enabled
	lda #IRQ_VBLANK
	sta IRQFLAGS
	ENDIF
	IF LV_IRQ_VIA || LV_IRQ_TED || LV_IRQ_X16
	lda #0
	sta IRQ_TIMER_LATCH
	sta IRQ_TIMER_LATCH + 1
	ENDIF
	IF LV_DMA_SET
	ldx #[M65_DMA_SET_END - M65_DMA_SET]
.dmaset
	lda .tplset,x
	sta M65_DMA_SET,x
	dex
	bpl .dmaset
	ENDIF
	IF LV_DMA_CPY
	ldx #[M65_DMA_CPY_END - M65_DMA_CPY]
.dmacpy
	lda .tplcpy,x
	sta M65_DMA_CPY,x
	dex
	bpl .dmacpy
	ENDIF
	IF LV_DMA_SHF
	ldx #[M65_DMA_SHF_END - M65_DMA_SHF]
.dmashf
	lda .tplshf,x
	sta M65_DMA_SHF,x
	dex
	bpl .dmashf
	ENDIF
	rts

	; Templates of MEGA65 DMA jobs. They are copied to RAM
	; because the DMA list follows the STA $D707 instruction inline.
	IF LV_DMA_SET
	; sta $D707, options, fill, count, value, src bank, dst + bank,
	; cmd hi, modulo, rts
.tplset	HEX 8D 07 D7 00 03 00 00 00 00 00 00 00 00 00 00 00 60
	ENDIF
	IF LV_DMA_CPY
	; sta $D707, F018B, options, copy, count, src + bank, dst + bank,
	; cmd hi, modulo, rts
.tplcpy	HEX 8D 07 D7 0B 00 00 00 00 00 00 00 00 00 00 00 00 00 60
	ENDIF
	IF LV_DMA_SHF
	; Same as copy but downwards
.tplshf	HEX 8D 07 D7 0B 00 30 00 00 00 00 00 00 00 00 00 00 00 60
	ENDIF
