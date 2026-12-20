; ------------------------------------------
; XC=BASIC
; Pseudo-registers
;
; ZP locations reserved
; ------------------------------------------
	IF TARGET == x16
R0 EQU $22
	ELSE
	  IF TARGET == nes
R0 EQU $00
	  ELSE
R0 EQU $02
	  ENDIF
	ENDIF

; Arithmetic registers
R1	EQU R0 + 1
R2	EQU R0 + 2
R3	EQU R0 + 3
R4	EQU R0 + 4
R5	EQU R0 + 5
R6	EQU R0 + 6
R7	EQU R0 + 7
R8	EQU R0 + 8
R9	EQU R0 + 9
RA	EQU R0 + 10
RB	EQU R0 + 11
; Pointer to current string in work area
SP	EQU R0 + 12
; Pointer to current stack frame
RC  EQU R0 + 13
RD  EQU R0 + 14
; Tmp Pointer to next stack frame
RE	EQU R0 + 15
RF	EQU R0 + 16
; Pointer to "this"
TH  EQU R0 + 17
; Current sprite number
SN  EQU R0 + 18
; ------- The next available ZP address -----
EOZ SET R0 + 19

  IF TARGET == nes
; Frame counter
FC EQU R0 + 19
; PPU Shadow registers
PPUCTRL_SHADOW EQU R0 + 20
PPUMASK_SHADOW EQU R0 + 21
XSCROLL        EQU R0 + 22
YSCROLL        EQU R0 + 23
SCROLL9BITS    EQU R0 + 24
NEXTBUFADDR    EQU R0 + 25
    
; ------- The next available ZP address -----
EOZ SET R0 + 26

; Draw buffer (4x6 bytes)
; <0=empty, 1=row, 255=col>,
; <VRAM addr H-L>
; <RAM addr L-H>
; <cntBytes>
DRAW_BUFFER   EQU $E8

    IF USESFX
; APU shadow registers (13 bytes), right below the draw buffer.
; They are kept away from the beginning of the zeropage so that the size of the
; floating point workspace and the start of the area for FAST variables
; don't depend on whether sound is used.
APU_SHADOW_BASE EQU DRAW_BUFFER - 13
APU_PULSE1_ENVLP_SHADOW EQU APU_SHADOW_BASE
APU_PULSE1_SWEEP_SHADOW EQU APU_SHADOW_BASE + 1
APU_PULSE1_LENCT_SHADOW EQU APU_SHADOW_BASE + 2
V1ENVLP_SHADOW          EQU APU_PULSE1_ENVLP_SHADOW
V1FREQHI_SHADOW         EQU APU_PULSE1_LENCT_SHADOW

APU_PULSE2_ENVLP_SHADOW EQU APU_SHADOW_BASE + 3
APU_PULSE2_SWEEP_SHADOW EQU APU_SHADOW_BASE + 4
APU_PULSE2_LENCT_SHADOW EQU APU_SHADOW_BASE + 5
V2ENVLP_SHADOW          EQU APU_PULSE2_ENVLP_SHADOW
V2FREQHI_SHADOW         EQU APU_PULSE2_LENCT_SHADOW

APU_TRIANG_LINCT_SHADOW EQU APU_SHADOW_BASE + 6
APU_TRIANG_TIMER_SHADOW EQU APU_SHADOW_BASE + 7
APU_TRIANG_LENCT_SHADOW EQU APU_SHADOW_BASE + 8
V3ENVLP_SHADOW          EQU APU_TRIANG_LINCT_SHADOW
V3FREQHI_SHADOW         EQU APU_TRIANG_LENCT_SHADOW

APU_NOISE_ENVEL_SHADOW  EQU APU_SHADOW_BASE + 9
APU_NOISE_MODE_SHADOW   EQU APU_SHADOW_BASE + 10
APU_NOISE_LENCT_SHADOW  EQU APU_SHADOW_BASE + 11
V4ENVLP_SHADOW          EQU APU_NOISE_ENVEL_SHADOW
V4FREQHI_SHADOW         EQU APU_NOISE_LENCT_SHADOW

APU_MASTER_CTRL_SHADOW  EQU APU_SHADOW_BASE + 12
    ENDIF
  ENDIF

	; Push pseudo-registers onto stack
	MAC phsr
	IF !FASTIRQ
	ldx #SP
.l
	lda $00,x
	pha
	dex
	cpx #[R0 - 1]
	bne .l
	ENDIF
	ENDM
	
	; Pull pseudo-registers off of stack
	MAC plsr
	IF !FASTIRQ
	ldx #R0
.l
	pla
	sta $00,x
	inx
	cpx #[SP + 1]
	bne .l
	ENDIF
	ENDM

