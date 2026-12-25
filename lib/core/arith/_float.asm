	
	
	; Add top 2 floats on stack
	MAC addfloat ; @push
	plfloattofac
	plfloattoarg
	import I_FPLIB
	jsr FADDT
	pfac
	ENDM
	
	; Subtract top 2 floats on stack
	MAC subfloat ; @push
	plfloattofac
	plfloattoarg
	import I_FPLIB
	jsr FSUBT
	pfac
	ENDM
	
	; Multiply top 2 floats on stack
	MAC mulfloat ; @push
	plfloattofac
	plfloattoarg
	import I_FPLIB
	jsr FMULTT
	pfac
	ENDM
	
	; Divide top 2 floats on stack
	MAC divfloat ; @push
	plfloattofac
	plfloattoarg
	import I_FPLIB
	jsr FDIVT
	pfac
	ENDM
	
	; Modulo of top 2 floats on stack
	MAC modfloat ; @push
	plfloattofac
	plfloattoarg
	import I_FMOD
	jsr I_FMOD
	pfac
	ENDM
	
	; Negate float on stack
	MAC negfloat
	tsx
	lda stack + 2,x
	eor #%10000000
	sta stack + 2,x
	ENDM
	
	; Discard top float on stack
	; Warning: check all references if you change
	; the exact byte length (6) of this macro
	MAC discardfloat
	tsx
	inx
	inx
	inx
	inx
	txs
	ENDM
	
	IFCONST I_FMOD_IMPORTED
I_FMOD SUBROUTINE
.tmp EQU FMOD_TMP ; Defined in libvars.asm, since it must be in RAM
	ldx #<.tmp
	ldy #>.tmp
	import I_FPLIB
	jsr STORE_FAC_AT_YX_ROUNDED
	jsr FDIVT
	jsr COPY_FAC_TO_ARG_ROUNDED
	import I_INT
	jsr INT
	jsr FSUBT
	lda #<.tmp
	ldy #>.tmp
	jmp FMULT
	ENDIF