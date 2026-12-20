STRING_WORKAREA EQU STACKFRAME_TOP
	
	INCLUDE "string/_fn.asm"
	
	; Reset stack pointer
	MAC spreset
	lda #$ff
	sta SP
	ENDM
	
	; Push string to stack
	; Allocating as many bytes as necessary
	MAC pstringvar
	lda #<{1}
	sta R0
	lda #>{1}
	sta R0 + 1
	lda {1}	; get string length
	import I_STRMOV
	jsr STRMOV
	ENDM
	
	; Destination pointer = Stack pointer + {offset}
	MAC stackptrtodestptr
	lda RC	   ; Copy pointer
	clc
	adc #{1}   ; Add offset to pointer
	sta R0	   
	lda RC + 1
	adc #0
	sta R0 + 1
	ENDM
	
	; Destination pointer = THIS pointer + {offset}
	MAC thisptrtodestptr
	lda TH	   ; Copy pointer
	clc
	adc #{1}   ; Add offset to pointer
	sta R0	   
	lda TH + 1
	adc #0
	sta R0 + 1
	ENDM
	
	; Push dynamic string variable onto stack
	; Var relative address in {1}
	MAC pdynstringvar
	stackptrtodestptr {1}
	ldy #{1}
	lda (RC),y ; get string length
	import I_STRMOV
	jsr STRMOV
	ENDM
	
	; Pull string off of stack to variable
	; Var address in {1}
	; Max length (excluding length indicator) in {2} - The target var might be narrower
	MAC plstringvar
	lda #<{1}
	sta R0 
	lda #>{1}
	sta R0 + 1
	lda #{2}
	import I_STRREMOV
	jsr STRREMOV
	ENDM
	
	; Pull dynamic string on stack to variable
	; Var relative address in {1}
	; Max length (excluding length indicator) in {2} - The target var might be narrower
	MAC pldynstringvar
	stackptrtodestptr {1}
	lda #{2}
	import I_STRREMOV
	jsr STRREMOV
	ENDM
	
	; Push string of an array onto stack
	; (indexed by a word)
	MAC pstringarray ; @pull
	getaddr {1}
	ldy #0
	lda (R0),y	; get string length
	import I_STRMOV
	jsr STRMOV
	ENDM
	
	; Push string of an array onto stack
	; (indexed by a byte)
	MAC pstringarrayfast ; @pull
	IF !FPULL
	pla
	ENDIF
	tax
	clc
	adc #<{1} ; R0 = {1} + A
	sta R0
	lda #>{1}
	adc #0
	sta R0 + 1
	lda {1},x
	import I_STRMOV
	jsr STRMOV
	ENDM
	
	; Pull string off of stack and store in array
	; (indexed by a word)
	; Max length in {2}
	MAC plstringarray ; @pull
	getaddr {1}
	lda #{2}
	import I_STRREMOV
	jsr STRREMOV
	ENDM
	
	; Pull string off of stack and store in array
	; (indexed by a byte)
	; Max length in {2}
	MAC plstringarrayfast ; @pull
	IF !FPULL
	pla
	ENDIF
	tax
	clc
	adc #<{1} ; R0 = {1} + A
	sta R0
	lda #>{1}
	adc #0
	sta R0 + 1
	lda #{2}
	import I_STRREMOV
	jsr STRREMOV
	ENDM
	
	; Push relative string variable (e.g this.something$)
	MAC prelativestringvar
	thisptrtodestptr {1}
	ldy #{1}
	lda (TH),y ; get string length
	import I_STRMOV
	jsr STRMOV
	ENDM
	
	; Pull byte value and store in relative string variable
	; (e.g this.something$)
	MAC plrelativestringvar
	thisptrtodestptr {1}
	lda #{2}
	import I_STRREMOV
	jsr STRREMOV
	ENDM
	
	; Move string on stack and update stack pointer
	; Length in A
	; String ptr in R0
	IFCONST I_STRMOV_IMPORTED
STRMOV SUBROUTINE
	pha		; save length
	ldx SP	; current stack pointer
	tay
	beq .writelen
.loop
	lda (R0),y
	sta STRING_WORKAREA,x
	dex
	dey
	bne .loop
.writelen
	pla		; restore length	
	sta STRING_WORKAREA,x
	dex
	stx SP	; new stack pointer
	rts
	ENDIF
	
	IFCONST I_STRREMOV_IMPORTED
	; Dest ptr to string in R0
	; Max length in A
STRREMOV SUBROUTINE
	pha
	ldx SP
	inx
	stx R2
	lda STRING_WORKAREA,x
	clc
	adc R2
	sta SP
	pla
	cmp STRING_WORKAREA,x ; length of string on stack
	bcc .skip
	lda STRING_WORKAREA,x
.skip
	; Modify string length
	ldy #0
	sta (R0),y
	tay
	beq .end
	; X = X + A
	stx R2
	clc
	adc R2
	tax
.loop
	lda STRING_WORKAREA,x
	sta (R0),y
	dex
	dey
	bne .loop
.end
	rts
	ENDIF
	
	IFCONST I_STRREMOV_SC_IMPORTED
	; Dest ptr to string in R0
	; Max length in A
	; Same as above but converts PETSCII to screencode
	; and does not copy length indicator
	; Leaves string length in R3
STRREMOV_SC SUBROUTINE
	ldx SP
	inx
	cmp STRING_WORKAREA,x ; length of string on stack
	bcc .skip
	lda STRING_WORKAREA,x
	sta R3
.skip
	tay
	; X = X + A
	stx R2
	clc
	adc R2
	tax
	stx SP ; Move pointer to end of string
	dey
	bmi .end
.loop
	lda STRING_WORKAREA,x
	import I_PET2SC
	jsr PET2SC
	sta (R0),y
	dex
	dey
	bpl .loop
.end
	rts
	ENDIF
	
	IFCONST I_PET2SC_IMPORTED
	; PETSCII to screencode conversion
	; By Mace
PET2SC	SUBROUTINE
	cmp #$20
	bcc .ddRev
	cmp #$60
	bcc .dd1
	cmp #$80
	bcc .dd2
	cmp #$a0
	bcc .dd3
	cmp #$c0
	bcc .dd4
	cmp #$ff
	bcc .ddRev
	lda #$7e
	bne .ddEnd
.dd2:
	and #$5f
	bne .ddEnd
.dd3:
	ora #$40
	bne .ddEnd
.dd4:	
	eor #$c0
	bne .ddEnd
.dd1:
	and #$3f
	bpl .ddEnd
.ddRev:
	eor #$80
.ddEnd:
	rts
	ENDIF
  
	
	; Discard top string from stack
	MAC discardstring
	import I_STRSCRATCH
	jsr STRSCRATCH
	ENDM

	IFCONST I_STRSCRATCH_IMPORTED
	; Remove top string from stack without copying
STRSCRATCH SUBROUTINE
	ldx SP
	inx
	stx R0
	lda STRING_WORKAREA,x
	clc
	adc R0
	sta SP
	rts
	ENDIF
		
	; Concatenate top two strings on stack
	MAC addstring
	import I_STR_CONCAT
	jsr STR_CONCAT
	ENDM
	
	IFCONST I_STR_CONCAT_IMPORTED
	; The strings are on the string stack, string 2 on top:
	;
	;   [len2][chars2][len1][chars1]
	;
	; The result must look like this, in the very same place:
	;
	;   [len1+len2][chars1][chars2]
	;
	; That is swapping the [chars2] and [len1][chars1] blocks,
	; which is done in place by reversing the whole thing,
	; then reversing the two blocks separately.
	; Then the length byte is overwritten and SP is adjusted.
STR_CONCAT	SUBROUTINE
.LO EQU R2	; Index of the first byte of the region
.N1 EQU R3	; Length of string 1
.N2 EQU R4	; Length of string 2
	ldx SP
	inx			; X = index of length of string 2
	lda STRING_WORKAREA,x
	sta .N2
	txa
	sec
	adc .N2		; A = index of length of string 1
	tay
	lda STRING_WORKAREA,y
	sta .N1
	inx
	stx .LO
	tya
	clc
	adc .N1
	tay			; Y = index of the last byte of the region
	; Reverse the whole region
	jsr STR_REVERSE
	; Reverse the first N1 + 1 bytes, which is [chars1][len1] reversed now
	lda .LO
	clc
	adc .N1
	tay
	ldx .LO
	jsr STR_REVERSE
	; Reverse [chars2]. Nothing to do if it is shorter than 2 characters,
	; and X = LO + N1 + 1 would overflow if N2 = 0 and the region
	; ends at the very bottom of the stack.
	lda .N2
	cmp #2
	bcc .done
	lda .LO
	clc
	adc .N1
	tax			; X = LO + N1
	adc .N2
	tay			; Y = LO + N1 + N2, the last byte of the region
	inx			; X = LO + N1 + 1
	jsr STR_REVERSE
.done
	; Write total length and adjust pointer
	ldx .LO
	lda .N1
	clc
	adc .N2
	sta STRING_WORKAREA,x
	dex
	stx SP
	rts
	
	; Reverses STRING_WORKAREA from index X to index Y (inclusive)
STR_REVERSE SUBROUTINE
.loop
	sty R0
	cpx R0
	bcs .q
	lda STRING_WORKAREA,x
	sta R1
	lda STRING_WORKAREA,y
	sta STRING_WORKAREA,x
	lda R1
	sta STRING_WORKAREA,y
	inx
	dey
	bne .loop
.q
	rts
	ENDIF
