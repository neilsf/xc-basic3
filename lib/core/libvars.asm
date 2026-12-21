; ----------------------------------------------------------------
; XC=BASIC library variables, part 2: allocation
;
; Included at the end of the variable segment by the compiler,
; so everything here is allocated in RAM, never in the (possibly
; read-only) code. Initialized by LIBVARS_INIT, see libvars_init.asm.
; ----------------------------------------------------------------

	; Defines a 2-byte vector that is used with an indirect JMP.
	; Makes sure it doesn't straddle a page boundary because the
	; NMOS 6502 would fetch the high byte from the wrong address.
	MAC lvvec
	IF [* & $FF] == $FF
	DS.B 1
	ENDIF
{1}	DS.B 2
	ENDM

	IF LV_ERR
	; Return value of the ERR() function
ERRNO		DS.B 1
	; Error redirection vector
	; If HB = 0 errors won't be redirected
	lvvec ERR_VECTOR
	ENDIF

	IF LV_RND
MATH_RND_EXP	DS.B 1
MATH_RND	DS.B 3
	ENDIF

	IF LV_FMOD
FMOD_TMP	DS.B 4
	ENDIF

	IF LV_SID
	; Voice waveform and control shadow registers,
	; followed by the filter shadow registers
VOICE1WF	DS.B 1
VOICE2WF	DS.B 1
VOICE3WF	DS.B 1
VOICE4WF	DS.B 1
VOICE5WF	DS.B 1
VOICE6WF	DS.B 1
VOICE7WF	DS.B 1
VOICE8WF	DS.B 1
VOICE9WF	DS.B 1
VOICE10WF	DS.B 1
VOICE11WF	DS.B 1
VOICE12WF	DS.B 1
FILTRRSHAD1	DS.B 1
FMVOLSHAD1	DS.B 1
FILTRRSHAD2	DS.B 1
FMVOLSHAD2	DS.B 1
FILTRRSHAD3	DS.B 1
FMVOLSHAD3	DS.B 1
FILTRRSHAD4	DS.B 1
FMVOLSHAD4	DS.B 1
	ENDIF

	IF LV_TED
	; Voice 2 wave setting
V2WAVE		DS.B 1
	ENDIF

	IF LV_SPR
spritehit	DS.B 1
sprbghit	DS.B 1
	; Sprite collision refresh flag: 0 = Must reread collision 
sprcollr	DS.B 1
	ENDIF

	IF LV_IRQ_CIA
	; Flags
	; bit 0 - raster interrupts enabled
	; bit 1 - sprite-bg interrupts enabled
	; bit 2 - sprite-sprte interrupts enabled
	; bit 3 - custom timer interrupts enabled
	; bit 4 - system interrupts enabled
IRQFLAGS	DS.B 1
	; The system IRQ vector is backed up here
	lvvec DEFAULT_IRQVEC
	; Addresses of the IRQ handlers
	lvvec IRQ_RASTER_VEC
	lvvec IRQ_BACKGROUND_VEC
	lvvec IRQ_SPRITE_VEC
	lvvec IRQ_TIMER_VEC
	ENDIF

	IF LV_IRQ_VIA
IRQ_TIMER_LATCH	DS.B 2
	lvvec IRQ_TIMER_VEC
	ENDIF

	IF LV_IRQ_TED
IRQ_TIMER_LATCH	DS.B 2
	lvvec IRQ_RASTER_VEC
	lvvec IRQ_TIMER_VEC
	ENDIF

	IF LV_IRQ_X16
	; Flags
	; bit 0 - system interrupts enabled
	; bit 1 - raster interrupts enabled
	; bit 2 - sprite interrupts enabled
	; bit 3 - custom timer interrupts enabled
IRQFLAGS	DS.B 1
IRQ_TIMER_LATCH	DS.B 2
	; The system IRQ vector is backed up here
	lvvec irq_default_handler
	; Addresses of the IRQ handlers
	lvvec IRQ_VBLANK_VEC
	lvvec IRQ_RASTER_VEC
	lvvec IRQ_SPRITE_VEC
	lvvec IRQ_TIMER_VEC
	ENDIF

	; MEGA65 DMA job lists. See also libvars_init.asm
	IF LV_DMA_SET
M65_DMA_SET	DS.B 5	; STA $D707, options, command
M65_SET_COUNT	DS.B 2
M65_SET_VALUE	DS.B 2
		DS.B 1	; source bank
M65_SET_DST	DS.B 3	; address and bank
		DS.B 3	; cmd hi, modulo
M65_DMA_SET_END	DS.B 1	; RTS
	ENDIF
	IF LV_DMA_CPY
M65_DMA_CPY	DS.B 6	; STA $D707, options, command
M65_CPY_COUNT	DS.B 2
M65_CPY_SRC	DS.B 3	; address and bank
M65_CPY_DST	DS.B 3	; address and bank
		DS.B 3	; cmd hi, modulo
M65_DMA_CPY_END	DS.B 1	; RTS
	ENDIF
	IF LV_DMA_SHF
M65_DMA_SHF	DS.B 6	; STA $D707, options, command
M65_SHF_COUNT	DS.B 2
M65_SHF_SRC	DS.B 3	; address and bank
M65_SHF_DST	DS.B 3	; address and bank
		DS.B 3	; cmd hi, modulo
M65_DMA_SHF_END	DS.B 1	; RTS
	ENDIF
