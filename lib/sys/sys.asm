	; XC=BASIC system functions
	IF TARGET == c64 || TARGET & vic20 || TARGET == mega65
SAREG EQU $030C
SXREG EQU $030D 
SYREG EQU $030E 
SPREG EQU $030F
	ENDIF
	IF TARGET & c264
SAREG EQU $07F2
SXREG EQU $07F3
SYREG EQU $07F4
SPREG EQU $07F5
	ENDIF
	
	IF TARGET == c128
MMU EQU $FF00
INIT_STATUS EQU $0A04
	ENDIF
	
	IF TARGET == c64 || TARGET & vic20 || TARGET == c128 || TARGET == mega65
JIFFY EQU $A0
	ENDIF
	IF TARGET & c264
JIFFY EQU $A3
	ENDIF
	IF TARGET >= pet && TARGET < mega65
JIFFY EQU $8D
	ENDIF

KERNAL_RDTIM EQU $FFDE

	; Initial code that runs when the program is started
	MAC xbegin
	
	; The NES program starts at the reset vector, which is the first thing
	; in the program. Nothing may be placed before it.
	IF TARGET == nes
NES_RESET	SUBROUTINE
	sei
	cld

	ldx #$40
	stx $4017    ; disable APU frame IRQ
	ldx #$FF
	txs          ; Set up stack
	inx          ; now X = 0
	stx PPUCTRL  ; disable NMI
	stx PPUMASK  ; disable rendering
	stx $4010    ; disable DMC IRQs

.vblankwait1:       ; First wait for vblank to make sure PPU is ready
	bit $2002
	bpl .vblankwait1

	; The contents of the RAM are undefined at power-on. Clear it, so that
	; all variables and shadow registers start from zero, and move all
	; sprites off-screen ($FE) in the OAM buffer in page 2.
	txa          ; A = 0
.clear
	sta $00,x
	sta $0100,x
	sta $0300,x
	sta $0400,x
	sta $0500,x
	sta $0600,x
	sta $0700,x
	lda #$FE
	sta $0200,x
	lda #0
	inx
	bne .clear

.vblankwait2:      ; Second wait for vblank, PPU is ready after this
	bit $2002
	bpl .vblankwait2

	lda #DRAW_BUFFER
	sta NEXTBUFADDR

	spreset
	framereset
	jsr LIBVARS_INIT
	ENDIF
	
	IF TARGET != nes
		; Initialize library variables. The program may run from ROM,
		; so these can't be preinitialized inline in the code.
		jsr LIBVARS_INIT
		spreset
		framereset
	ENDIF
	
	IF TARGET == c64
		; Bank out BASIC ROM
		lda $01
		and #%11111110
		sta $01
	ENDIF
    IF TARGET == mega65
        IF USESPR
          jsr sprinit_m65
        ENDIF
    ENDIF
	IF TARGET == c128
		; Set up MMU
		lda #%001110
		sta MMU
		; Disable irq based screen editor
		lda #$ff
		sta $D8
		; Disable BASIC IRQ
		lda INIT_STATUS
		and #%11111110
		sta INIT_STATUS
	ENDIF
  
	IF TARGET == x16
	; Bank KERNAL in
	lda #$00
	sta $01
	ENDIF
	
    IF USEIRQ == 1
		jsr IRQSETUP
	ENDIF

	; Init FP workspace
	ldx #[TEMP3 - CHARAC + 1]
	lda #0
.1
	sta CHARAC,x
	dex
	bne .1

	ENDM
	
	; Final code that runs when the program is terminated
	MAC xend
	IF USEIRQ == 1
	jsr IRQRESET
	ENDIF
	IF TARGET == x16
	; Bank BASIC in
	lda #$04
	sta $01
	ENDIF
	IF TARGET == c64
        ; Bank in BASIC ROM
        lda $01
        ora #%00000001         
        sta $01
	ENDIF
	IF TARGET == c128
	; Reset MMU
	lda #%0
	sta MMU
    ; Enable irq based screen editor
	lda #$00
	sta $D8
     ; Enable BASIC IRQ
    lda INIT_STATUS
    ora #1
    sta INIT_STATUS
	ENDIF
	; Do BASIC start
	IF TARGET & vic20
	jmp ($C002)
	ENDIF
	IF TARGET & c264
	jmp $8003
	ENDIF
	IF TARGET == c64
	jmp ($A002)
	ENDIF
	IF TARGET == c128
	jmp ($0A00)
    ENDIF
	IF TARGET & pet && TARGET < pet4
	jmp $C389
	ENDIF
	IF TARGET & pet && TARGET >= pet4
	jmp $B3FF
	ENDIF

	IF TARGET == x16
	clc ; Warm start
	jmp $FF47
	ENDIF

    IF TARGET == mega65
    rts
    ENDIF

	; There is nothing to return to on the NES, so the program just halts
	; (the NMI handler keeps running)
	IF TARGET == nes
.halt
	jmp .halt
	ENDIF

	ENDM
	
	; DECLARE FUNCTION TI AS LONG () SHARED STATIC INLINE
	MAC F_ti ; @push
	IF (TARGET & pet) == 0	; Use KERNAL RDTIM if not PET
		jsr KERNAL_RDTIM
		IF !FPUSH
			pha
			txa
			pha
			tya
			pha
		ELSE
			sty R0
      stx R1
			ldx R0
      ldy R1
		ENDIF
	ELSE					; Read Jiffy on PET
		IF !USEIRQ
			sei
		ENDIF
		lda JIFFY + 2
		IF !FPUSH
			pha
			lda JIFFY + 1
			pha
			lda JIFFY
			pha
		ELSE
			ldy JIFFY + 1
			ldx JIFFY
		ENDIF
		IF !USEIRQ
			cli
    	ENDIF
	ENDIF
	ENDM
	
	; SYS Command
	; Use SYS 1 for fast call, SYS 0 for regular call
	MAC sys ; @pull
	; The program may run from ROM, so the operand of the JSR
	; can't be patched. Call through a ZP pointer instead.
	IF !FPULL
	pla
	sta R0 + 1
	pla
	sta R0
	ELSE
	sta R0
	sty R0 + 1
	ENDIF
	jmp .go
.jsr
	jmp (R0)
.go
	IF {1} == 0
	lda SPREG
	pha
	lda SAREG
	ldx SXREG
	ldy SYREG
	plp
	ENDIF
	jsr .jsr
	IF {1} == 0
	php
	sta SAREG
	stx SXREG
	sty SYREG
	pla
	sta SPREG
	ENDIF
	ENDM
	
	; SYS Command with constant address
	; Use SYS <addr>, 1 for fast call, SYS <addr>, 0 for regular call
	MAC sys_constaddr
	IF {2} == 0
	lda SPREG
	pha
	lda SAREG
	ldx SXREG
	ldy SYREG
	plp
	ENDIF
.jsr	
	jsr {1}
	IF {2} == 0
	php
	sta SAREG
	stx SXREG
	sty SYREG
	pla
	sta SPREG
	ENDIF
	ENDM
	
	MAC wait ; @pull
.MASK EQU R2
.TRIG EQU R3
	; The program may run from ROM, so the operand of the LDA
	; can't be patched. Read through a ZP pointer instead.
	IF !FPULL
	pla
	sta R0 + 1
	pla
	sta R0
	ELSE
	sta R0
	sty R0 + 1
	ENDIF
	pla
	sta .MASK
	pla
	sta .TRIG
	ldy #0
.loop
	lda (R0),y
	eor .TRIG
	and .MASK
	beq .loop
	ENDM
