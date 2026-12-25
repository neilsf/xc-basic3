	
	IF TARGET == c64 || TARGET = c128
IO_KEYW		EQU $DC00 
IO_KEYR		EQU $DC01
IO_DDRA		EQU $DC02
IO_DDRB		EQU $DC03
	ENDIF 

	IF TARGET & vic20
IO_KEYW		EQU $9120 
IO_KEYR		EQU $9121 
	ENDIF
	
	IF TARGET & c264
IO_KEYW		EQU $FD30 
IO_KEYR		EQU $FF08 	
	ENDIF
	
	IF TARGET & pet
IO_KEYW		EQU $E810 
IO_KEYR		EQU $E812
	ENDIF
	
    ; GET
	MAC get ; @push
	kerncall KERNAL_GETIN
	IF !FPUSH
	pha
	ENDIF
	ENDM
     
     ; Input string from keyboard
    MAC input
    import I_IO_INPUT
    jsr IO_INPUT
    import I_STRMOV
    jsr STRMOV
    ENDM
    
    ; Reads a line into the free part of the string stack
    ; (nothing is pushed yet), then prepares pushing it:
    ; Returns the pointer in R0 and the length in A, as STRMOV needs.
    ; Characters over the maximum string length (96) are discarded.
    IFCONST I_IO_INPUT_IMPORTED
IO_INPUT SUBROUTINE
	; R2 = max length = the smaller of 96 and the free space
	ldx SP
	dex
	cpx #96
	bcc .1
	ldx #96
.1
	stx R2
	ldy #0
.loop
	kerncall KERNAL_CHRIN
	cmp #$0d
	beq .done
	cpy R2
	bcs .loop
	iny
	sta.wy STRING_WORKAREA,y
	bne .loop
.done
	lda #<STRING_WORKAREA
	sta R0
	lda #>STRING_WORKAREA
	sta R0 + 1
	tya
	rts
	ENDIF
	
	; DECLARE FUNCTION KEY AS BYTE (scancode AS WORD) SHARED STATIC INLINE
	; HB: Keyboard write mask
	; LB: Keyboard read mask
	MAC F_key_word ; @push @pull
	IF TARGET & pet
    	IF !FPULL
    		pla
      		sta IO_KEYW
    	ELSE
      		sty IO_KEYW
    	ENDIF
	ELSE
		IF TARGET == c64 || TARGET = c128
			ldx #%11111111 
 			stx IO_DDRA             
			ldx #%00000000
			stx IO_DDRB      
		ENDIF
	 	IF !FPULL
	  		pla
	  		sta IO_KEYW
			IF TARGET & c264
				sta IO_KEYR
	    	ENDIF
	  	ELSE
			sty IO_KEYW
			IF TARGET & c264
				sta IO_KEYR
	    	ENDIF
	  	ENDIF
	ENDIF
	IF !FPULL
		pla
	ENDIF
	and IO_KEYR
	bne .f
	ptrue
	bne .q
.f
	pfalse
.q
	ENDM