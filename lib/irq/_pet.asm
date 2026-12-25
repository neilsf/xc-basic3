	IF USEIRQ == 1
    
	IF TARGET == pet2001
IRQVECTOR EQU $0219
IRQSYSADR EQU $E685
IRQQUIT   EQU $E67E
    ENDIF
    IF TARGET > pet3 && TARGET < pet4
IRQVECTOR EQU $0090
IRQSYSADR EQU $E62E
IRQQUIT   EQU $E6E4
    ENDIF
	IF TARGET > pet4
IRQVECTOR EQU $0090
IRQSYSADR EQU $E455
IRQQUIT   EQU $E600
    ENDIF
    
VIA_TIMERBLO EQU $E848
VIA_TIMERBHI EQU $E849
VIA_IRQFL EQU $E84D
VIA_IRQEN EQU $E84E
	; Flags
	; bit 0 - custom timer interrupts enabled
	; bit 1 - system interrupts enabled
IRQ_TIMER EQU 1
IRQ_SYSTEM EQU 2
    ; (The timeout value, IRQ_TIMER_LATCH, and the handler's address
    ; are in RAM, see libvars.asm)

	MAC irqenable
    sei
    IF {1} == IRQ_TIMER
    lda #%10100000
    sta VIA_IRQEN
    lda IRQ_TIMER_LATCH
    sta VIA_TIMERBLO
    lda IRQ_TIMER_LATCH + 1
    sta VIA_TIMERBHI
    ENDIF
    IF {1} == IRQ_SYSTEM
    lda #%11000000
    sta VIA_IRQEN
    ENDIF
	cli
    ENDM
	
	MAC irqdisable
	sei
    IF {1} == IRQ_TIMER
    lda #%00100000
    ENDIF
    IF {1} == IRQ_SYSTEM
    lda #%01000000
    ENDIF
    sta VIA_IRQEN
	cli
    ENDM
	
	MAC onirqgosub
	lda #<{2}
	sta IRQ_TIMER_VEC
	lda #>{2}
	sta IRQ_TIMER_VEC + 1
    IF {1} == IRQ_TIMER
    pla
    sta IRQ_TIMER_LATCH + 1
    pla 
    sta IRQ_TIMER_LATCH
	ENDIF
	ENDM
	
IRQSETUP SUBROUTINE
	sei
	lda #<XCBIRQ
	sta IRQVECTOR
	lda #>XCBIRQ
	sta IRQVECTOR + 1
	cli
	rts
	
IRQRESET SUBROUTINE
	sei
	lda #<$E455
	sta IRQVECTOR
	lda #>$E455
	sta IRQVECTOR + 1
	lda #%00100000
    sta VIA_IRQEN
    lda #%11000000
    sta VIA_IRQEN
    cli
	rts
	
XCBIRQ	SUBROUTINE
	cld
    lda VIA_IRQFL
    and #%00100000
    beq .sysirq
	phsr
	jsr IRQ_TIMER_V
	plsr
    lda VIA_TIMERBLO
    lda IRQ_TIMER_LATCH
    sta VIA_TIMERBLO
    lda IRQ_TIMER_LATCH + 1
    sta VIA_TIMERBHI
    jmp IRQQUIT
.sysirq	
    jmp IRQSYSADR

	; The IRQ handler's address is stored in RAM, and this is
	; the ROM-safe way to call it
IRQ_TIMER_V
	jmp (IRQ_TIMER_VEC)
	
    ENDIF