	IF TARGET & pet
		IF TARGET == pet2001 ; ROM 1
STATUS		EQU $020C
FNAME_PTR   EQU $F9
FNAME_LEN   EQU $EE
DEVICE_NO   EQU $F1
SECONDARY_D EQU $F0
MEM_ADDR    EQU $F7
END_ADDR	EQU $E5
LOADVERIF   EQU $020B
SEND_FNAME  EQU $F462
SEND_TALK   EQU $F0B6
SEND_CMD    EQU $F12C
READBYTE    EQU $F187
UNTALK      EQU $EF18
STOPKEY     EQU $F339
		ELSE ; ROM 2 & ROM 4
STATUS 		EQU $96
FNAME_PTR   EQU $DA
FNAME_LEN   EQU $D1
DEVICE_NO   EQU $D4
SECONDARY_D EQU $D3
MEM_ADDR    EQU $FB
END_ADDR	EQU $C9
LOADVERIF   EQU $9D
		IF (TARGET & $FFF0) == pet3 ; ROM 2
SEND_FNAME  EQU $F466
SEND_TALK   EQU $F0B6
SEND_CMD    EQU $F128
READBYTE    EQU $F18C
READ_DATA   EQU $F355
		ELSE ; ROM 4
SEND_FNAME  EQU $F4A5
SEND_TALK   EQU $F0D2
SEND_CMD    EQU $F143
READBYTE    EQU $F1C0
READ_DATA   EQU $F38F
		ENDIF
		ENDIF
	ELSE
STATUS 		EQU $90 ; KERNAL I/O STATUS
	ENDIF

	; Calls SETNAM with string on stack
	; {1} = 0 name is empty
	; {1} = 1 name is not empty
	MAC setnam
		IF {1} == 1
			ldx SP
			inx
			lda STRING_WORKAREA,x
			inx
			ldy #>STRING_WORKAREA
		ELSE
			lda #$00 ; no filename
			tax
			tay
		ENDIF
		IF TARGET & pet
			sta FNAME_LEN
			stx FNAME_PTR
			sty FNAME_PTR + 1
		ELSE
			kerncall KERNAL_SETNAM
		ENDIF
		IF {1} == 1
			import I_STRSCRATCH
			jsr STRSCRATCH
		ENDIF
	ENDM
	
	MAC setlfs
		IF TARGET & pet
			pla
			ora #$60
			sta SECONDARY_D
			pla
			sta DEVICE_NO
			pla ; Logical number discarded
		ELSE
			pla
			tay
			pla
			tax
			pla
			kerncall KERNAL_SETLFS
		ENDIF
	ENDM
	
	MAC open
	import I_RUNTIME_ERROR
	kerncall KERNAL_OPEN
	bcc .ok
	jmp RUNTIME_ERROR
.ok
	ENDM

	MAC close ; @pull
	IF !FPULL
	pla
	ENDIF
	kerncall KERNAL_CLOSE
	ENDM
	
	; GET#
	; logical file# on stack
	; returns char on stack
	MAC get_hash ; @pull
	IF !FPULL
	pla
	ENDIF
	tax
	kerncall KERNAL_CHKIN
	kerncall KERNAL_CHRIN
	pha
	kerncall KERNAL_CLRCHN
	ENDM
	
	MAC F_st ; @push
	jsr KERNAL_READST
	IF !FPUSH
	pha
	ENDIF
	ENDM
	
	; INPUT#
	; Output on string stack
	MAC input_hash
	import I_STRREAD
	jsr I_STRREAD
	ENDM
	
	; Set file as default input
	; Call before input#, read# commands
	MAC chkin
	ldx {1}
	kerncall KERNAL_CHKIN
	ENDM
	
	; Set file as default output
	; Call before print#, write# commands
	MAC chkout
	ldx {1}
	kerncall KERNAL_CHKOUT
	ENDM
	
	; Restore default input/output to keyboard/screen.
	; Call after input# and print# commands
	MAC clrchn
	kerncall KERNAL_CLRCHN
	ENDM
	
	; WRITE# (numeric or udt)
	; value on stack (pushed first)
	; logical file# in R9
	; byte length in {1}
	MAC write
	ldx #{1}
	import I_BINWRITE
	jsr I_BINWRITE
	ENDM
	
	; Writes arbitrary number of bytes to file
	; logical file # in R9
	; number of bytes in X
	; data on stack
	IFCONST I_BINWRITE_IMPORTED
I_BINWRITE SUBROUTINE
	; save return address
	pla
	sta RA
	pla
	sta RB
.loop
	pla
	kerncall KERNAL_CHROUT
	dex
	bne .loop
	; restore return address
	lda RB
	pha
	lda RA
	pha
	rts
	ENDIF
	
	; READ# (numeric or udt)
	; target address pushed on stack
	; byte length in {1}
	MAC read
	pla 
	tax
	pla
	ldy #{1}
	import I_BINREAD
	jsr I_BINREAD
	ENDM
	
	; Restores arbitrary number of bytes from file
	; Destination ptr in A/X
	; Number of bytes in Y
	IFCONST I_BINREAD_IMPORTED
I_BINREAD SUBROUTINE
	sta R0
	stx R0 + 1
.loop
	dey
	bmi .q
	kerncall KERNAL_CHRIN
	sta (R0),y
	jmp .loop
.q
	rts
	ENDIF
	
	; Output single character to opened file
	; {1} - char
	MAC chrout
	lda #{1}
	kerncall KERNAL_CHROUT
	ENDM
	
	; PRINT# (string)
	; string on string stack
	MAC print_hash
	import I_STRWRITE
	jsr I_STRWRITE
	ENDM
	
	; Load routine
	; load 1: load at address stored in file
	; load 0: load at a specified address 
	MAC load
		IF USEIRQ == 1
			jsr IRQRESET
		ENDIF
		IF TARGET & pet
			IF {1} == 0
				pla
				sta MEM_ADDR + 1
				pla
				sta MEM_ADDR
			ENDIF
			lda #$00
			sta LOADVERIF
			sta STATUS
			lda #$60 ; the PET ROM always loads with secondary address 0 (|$60)
			sta SECONDARY_D
			jsr SEND_FNAME
			jsr SEND_TALK
			lda SECONDARY_D
			jsr SEND_CMD
			jsr READBYTE
			IF {1} == 1
				sta MEM_ADDR ; load address from file header (low byte)
			ENDIF
			lda STATUS
			lsr
			lsr
			bcc .cont
			kerncall KERNAL_CLALL
			lda #ERR_FILE_NOT_FOUND
			import I_RUNTIME_ERROR
			jmp RUNTIME_ERROR
.cont
			jsr READBYTE
			IF {1} == 1
				sta MEM_ADDR + 1
			ENDIF
			IF TARGET == pet2001
				import I_PET1_READDATA
				jsr PET1_READDATA
			ELSE
				jsr READ_DATA
			ENDIF
		ELSE
			IF {1} == 0
				pla
				tay
				pla
				tax
			ENDIF
			lda #$00
			kerncall KERNAL_LOAD
			bcc .q
			import I_RUNTIME_ERROR
			jmp RUNTIME_ERROR
		ENDIF
.q:
		IF USEIRQ == 1
			jsr IRQSETUP
		ENDIF
	ENDM
	
	; Save routine
	MAC save
		IF USEIRQ == 1
			jsr IRQRESET
		ENDIF
		IF TARGET & pet
			pla
			sta MEM_ADDR + 1
			pla
			sta MEM_ADDR
			pla
			sta END_ADDR + 1
			pla
			sta END_ADDR
			lda #$00
			sta STATUS
		ELSE
			pla
			sta R0 + 1
			pla
			sta R0
			pla
			tay
			pla
			tax
			lda #R0	
		ENDIF
		IF TARGET & pet
			jsr KERNAL_SAVE
			lda STATUS
			and #$83 ; time-out (bits 0,1), device not present (bit 7)
			beq .q
			lda #ERR_DEVICE_NOT_PRESENT
			import I_RUNTIME_ERROR
			jmp RUNTIME_ERROR
		ELSE
			kerncall KERNAL_SAVE
			bcc .q
			import I_RUNTIME_ERROR
			jmp RUNTIME_ERROR
		ENDIF
.q
		IF USEIRQ == 1
			jsr IRQSETUP
		ENDIF
	ENDM
	
	IFCONST I_PET1_READDATA_IMPORTED
PET1_READDATA SUBROUTINE
.loop
	jsr STOPKEY
	ldx STATUS
	bne .done
	jsr READBYTE
	ldy #$00
	sta (MEM_ADDR),y
	inc MEM_ADDR
	bne .loop
	inc MEM_ADDR + 1
	jmp .loop
.done
	jmp UNTALK
	ENDIF

	; Read string from file
	; logical file no in A
	IFCONST I_STRREAD_IMPORTED
I_STRREAD SUBROUTINE
	; R1 = max length = the smaller of 95 and the free space
	; on the string stack, where the line is read before pushing it
	ldx SP
	dex
	cpx #95
	bcc .max
	ldx #95
.max
	stx R1
	ldx #0
	stx R0 ; Quote off
.loop
	kerncall KERNAL_CHRIN
	pha
	kerncall KERNAL_READST
	beq .ok
	pla
	jmp .over
.ok
	pla
	; Is it <EOL> ?
	cmp #$0d
	beq .over
	; Is it '"' ?
	cmp #$22
	bne .1
	lda R0
	eor #$ff
	sta R0
	jmp .loop
.1
	; Is it ',' and quote off ?
	cmp #$2c
	bne .2
	ldy R0
	beq .over
.2
	sta [STRING_WORKAREA + 1],x
	inx
	cpx R1
	bcc .loop
.over	
	lda #<STRING_WORKAREA
	sta R0
	lda #>STRING_WORKAREA
	sta R0 + 1
	txa
	import I_STRMOV
	jsr STRMOV
	rts
	ENDIF
	
	; Write string to file
	; Logical file no in X
	; String on string stack
	IFCONST I_STRWRITE_IMPORTED
I_STRWRITE SUBROUTINE
	ldx SP
	inx
	lda STRING_WORKAREA,x
	sta R2
	inx
	stx R0
	lda #>STRING_WORKAREA
	sta R0 + 1
	ldy #0
.loop
	lda (R0),y
	kerncall KERNAL_CHROUT
	iny
	cpy R2
	bne .loop
.q
	kerncall KERNAL_CHROUT
	rts
	ENDIF
	
	; Read disk status
	; Partly taken from
	; https://codebase64.org/doku.php?id=base:reading_the_error_channel_of_a_disk_drive
	IFCONST I_IO_READST_IMPORTED
IO_READST SUBROUTINE
	lda #0      ; no filename
	tax
	tay
	sta R0		; will hold status code
	kerncall KERNAL_SETNAM
	lda #15      ; file number 15
    ldx $BA      ; last used device number
   	bne .skip
    ldx #8       ; default to device 8
.skip
	ldy #15      ; secondary address 15 (error channel)
    kerncall KERNAL_SETLFS
    kerncall KERNAL_OPEN
    bcs .error
    ldx #15      ; filenumber 15
    kerncall KERNAL_CHKIN
	kerncall KERNAL_CHRIN ; first decimal byte in A
	sec
	sbc #$30
	asl         ; multiply by 10
    sta R0
	asl
	asl
	clc
	adc R0
	sta R0
	kerncall KERNAL_CHRIN ; second decimal byte in A
	sec
	sbc #$30
	clc
	adc R0
	sta R0
	lda #15      ; filenumber 15
	kerncall KERNAL_CLOSE ; call CLOSE
    kerncall KERNAL_CLRCHN
    lda R0
    rts
.error
	import I_RUNTIME_ERROR
	jmp RUNTIME_ERROR
	ENDIF
