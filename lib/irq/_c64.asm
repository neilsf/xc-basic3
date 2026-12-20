	IF USEIRQ == 1
IRQVECTOR EQU $0314
VICII_SCREENCTR EQU $D011
VICII_RASTER    EQU $D012
VICII_IRQSTATUS EQU $D019
VICII_IRQCTR    EQU $D01A
CIA1_TBLO       EQU $DC06
CIA1_TBHI       EQU $DC07
CIA1_IRQCTR     EQU $DC0D
CIA1_CRA        EQU $DC0E
CIA1_CRB        EQU $DC0F
	; Flags
	; bit 0 - raster interrupts enabled
	; bit 1 - sprite-bg interrupts enabled
	; bit 2 - sprite-sprte interrupts enabled
	; bit 3 - custom timer interrupts enabled
	; bit 4 - system interrupts enabled
	; (IRQFLAGS, DEFAULT_IRQVEC and the handler addresses
	; are in RAM, see libvars.asm)

IRQ_RASTER EQU 1
IRQ_BACKGROUND EQU 2
IRQ_SPRITE EQU 4
IRQ_TIMER EQU 8
IRQ_SYSTEM EQU 16

	IF TARGET == mega65
irqexit
    pla
    tab
    plz
    ply
    plx
    pla
    rti    
    ELSE
irqexit EQU $EA81
    ENDIF

	MAC irqenable
	sei
	lda #{1}
	ora IRQFLAGS
	sta IRQFLAGS
	IF {1} < IRQ_TIMER ; VIC-II Interrupts
	sta VICII_IRQCTR
	ELSE
      IF {1} == IRQ_TIMER ; Timer Interrupt
	  lda #%10000010
      sta CIA1_IRQCTR 
      lda #1
      sta CIA1_CRB
      ELSE ; System Interrupt              
      lda #%10000001
      sta CIA1_IRQCTR
      lda #1
      sta CIA1_CRA
      ENDIF
	ENDIF
	; ack pending interrupts
	lda CIA1_IRQCTR
	lda #%00000111
	sta VICII_IRQSTATUS
	cli
	ENDM
	
	MAC irqdisable
	sei
	lda #[{1} ^ $FF]
	and IRQFLAGS
	sta IRQFLAGS
	IF {1} < IRQ_TIMER
	sta VICII_IRQCTR
	ELSE
	and #%00011000
	bne .q
      IF {1} == IRQ_TIMER
	  lda #%00000010
      ELSE
      lda #%00000001
      ENDIF
	sta CIA1_IRQCTR
	ENDIF
.q	
	; ack pending interrupts
	lda CIA1_IRQCTR
	lda #%00000111
	sta VICII_IRQSTATUS
	cli	
	ENDM
	
	MAC onirqgosub
	lda #<{2}
	sta {1}_VEC
	lda #>{2}
	sta {1}_VEC + 1
	IF {1} == IRQ_RASTER
	pla ; raster line high byte
	beq .clear
	lda VICII_SCREENCTR
	ora #%10000000
	sta VICII_SCREENCTR
	bne .low
.clear
	lda VICII_SCREENCTR
	and #%01111111
	sta VICII_SCREENCTR
.low	
	pla
	sta VICII_RASTER
	ENDIF
	IF {1} == IRQ_TIMER
    pla
    sta CIA1_TBHI
    pla 
    sta CIA1_TBLO
	ENDIF
    ENDM

IRQSETUP SUBROUTINE
	lda IRQVECTOR
    sta DEFAULT_IRQVEC
    lda IRQVECTOR + 1
    sta DEFAULT_IRQVEC + 1
    sei
	lda #<XCBIRQ
	sta IRQVECTOR
	lda #>XCBIRQ
	sta IRQVECTOR + 1
	cli
	rts
	
IRQRESET SUBROUTINE
	irqdisable IRQ_TIMER
    irqdisable IRQ_RASTER
    irqdisable IRQ_SPRITE
    irqdisable IRQ_BACKGROUND
    sei
	lda DEFAULT_IRQVEC
	sta IRQVECTOR
	lda DEFAULT_IRQVEC + 1
	sta IRQVECTOR + 1
	cli
	rts

XCBIRQ	SUBROUTINE
	cld
	; is it a raster irq?
	lda #IRQ_RASTER
	and IRQFLAGS
	bit VICII_IRQSTATUS
	beq .1
	phsr
	jsr IRQ_RASTER_V
	plsr
	lda VICII_IRQSTATUS ; ACK
	ora #%00000001
	sta VICII_IRQSTATUS
	jmp irqexit
.1
	; is it a sprite-background collision?
	lda #IRQ_BACKGROUND
	and IRQFLAGS
	bit VICII_IRQSTATUS
	beq .2
	phsr
	jsr IRQ_BACKGROUND_V
	plsr
	lda VICII_IRQSTATUS ; ACK
	ora #%00000010
	sta VICII_IRQSTATUS
	jmp irqexit
.2
	; is it a sprite-sprite collision?
	lda #IRQ_SPRITE
	and IRQFLAGS
	bit VICII_IRQSTATUS
	beq .3
	phsr
	jsr IRQ_SPRITE_V
	plsr
	lda VICII_IRQSTATUS ; ACK
	ora #%00000100
	sta VICII_IRQSTATUS
	jmp irqexit
.3	
	; is it a timer interrupt
    lda CIA1_IRQCTR
    and #%00000010
    asl
    asl
    and IRQFLAGS
	beq .4
	phsr
	jsr IRQ_TIMER_V
	plsr
    jmp irqexit
.4
    ; it is a system interrupt
	lda #IRQ_SYSTEM
	bit IRQFLAGS
	beq .q
	jmp (DEFAULT_IRQVEC)
.q
	jmp $EA7E ; TODO: MEGA65 - ack and quit

	; The IRQ handler's address is stored in RAM, and this is
	; the ROM-safe way to call it
IRQ_RASTER_V
	jmp (IRQ_RASTER_VEC)
IRQ_BACKGROUND_V
	jmp (IRQ_BACKGROUND_VEC)
IRQ_SPRITE_V
	jmp (IRQ_SPRITE_VEC)
IRQ_TIMER_V
	jmp (IRQ_TIMER_VEC)
	ENDIF