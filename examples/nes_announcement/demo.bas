'==========================================================
' XC=BASIC for the NES - announcement demo
'
' - A static title with a sine wave of sprites
' - A split screen: the lower part scrolls sideways, with a big
'   text scroller, while the title stays put (sprite 0 hit)
' - Music on all four voices of the APU
'
' Compile in this directory:
'   xcbasic3 -t nes -c resources/demo.chr demo.bas demo.nes
'==========================================================
OPTION ASCII
INCLUDE "nes.bas"

'==========================================================
' CONSTANTS
'==========================================================

' Sprite 0 covers the 8 lines of the bar across the middle of the screen (lines
' 112-119), so the hit happens at the top of the bar. The sprite appears one line
' below its Y position
CONST SPLIT_Y = 111

CONST SCROLLER_ROW = 22
CONST NUM_LINES = 5

' Sprites
CONST SPR_SOLID = 64
CONST SPR_TWINKLE = 65
CONST FIRST_WAVE_SPRITE = 1
CONST FIRST_STAR_SPRITE = 20
CONST NUM_STARS = 6
CONST WAVE_X = 60
CONST WAVE_Y = 38

' Music
CONST FRAMES_PER_STEP = 7
CONST SONG_LENGTH = 128

' Notes: the index into the table of timer values at the end of the program
CONST A1 = 1
CONST C2 = 4
CONST F2 = 9
CONST G2 = 11
CONST F3 = 21
CONST G3 = 23
CONST A3 = 25
CONST B3 = 27
CONST C4 = 28
CONST D4 = 30
CONST E4 = 32
CONST F4 = 33
CONST G4 = 35
CONST A4 = 37
CONST B4 = 39
CONST C5 = 40
CONST D5 = 42
CONST E5 = 44
CONST F5 = 45
CONST G5 = 47
CONST A5 = 49
CONST B5 = 51

'==========================================================
' VARIABLES
'==========================================================

DIM bx AS WORD FAST             ' Horizontal scroll of the lower part, 0-511
DIM fr AS BYTE FAST             ' Frame counter
DIM i AS BYTE FAST
DIM n AS BYTE FAST

' Wave of sprites
DIM wavetext(20) AS BYTE @wavetextdata    ' Length byte followed by the text
DIM wavelen AS BYTE FAST                ' Number of sprites, without the spaces
DIM wavex(20) AS BYTE
DIM wavephase(20) AS BYTE
DIM sine(64) AS BYTE @sinetable
DIM starx(NUM_STARS) AS BYTE @starxtable
DIM stary(NUM_STARS) AS BYTE @starytable

' Scroller
DIM bigmap(64) AS BYTE @bigmaptable
DIM linetable(NUM_LINES) AS WORD @linetabledata
DIM curline AS BYTE FAST
DIM lineaddr AS WORD FAST
DIM linepos AS BYTE FAST
DIM bigtile AS BYTE FAST
DIM half AS BYTE FAST
DIM target AS BYTE FAST
DIM colbuf(2) AS BYTE

' Music
DIM notes(56) AS WORD @notetable
DIM lead(SONG_LENGTH) AS BYTE @leaddata
DIM chordseq(8) AS BYTE @chordsequence
DIM chordnotes(16) AS BYTE @chordtable
DIM bassroot(8) AS BYTE @bassroots
DIM basspat(16) AS BYTE @basspattern
DIM arppat(8) AS BYTE @arppattern
DIM drumpat(32) AS BYTE @drumpattern
DIM seqpos AS BYTE FAST
DIM ticks AS BYTE FAST
DIM bar AS BYTE FAST
DIM s16 AS BYTE FAST
DIM note AS BYTE FAST

DECLARE SUB splitscroll (xs AS WORD) STATIC
DECLARE SUB initwave () STATIC
DECLARE SUB animatewave () STATIC
DECLARE SUB twinkle () STATIC
DECLARE SUB streamcolumn () STATIC
DECLARE SUB musictick () STATIC
DECLARE SUB playstep () STATIC

'==========================================================
' INITIALIZE
'==========================================================

' The screen is still off, so the PPU can be written freely
CALL LOAD_PALETTE(@palette)
CALL MEMCPYMV(@screendata, $2000, 2048)     ' Both nametables with their attributes
CALL SPRITES_SET_PATTERNTBL(1)           ' Sprite tiles are in the second table

SPRITE 0 SHAPE SPR_SOLID AT 232, SPLIT_Y
SPRITE 0 UNDER BACKGROUND                ' Invisible: it is hidden by the bar
' The reset code leaves the flip and priority bits of all sprites set
CALL initwave()
FOR i = 0 TO NUM_STARS - 1
  SPRITE FIRST_STAR_SPRITE + i SHAPE SPR_TWINKLE AT starx(i), stary(i)
  SPRITE FIRST_STAR_SPRITE + i COLOR 2 XYFLIP 0, 0 ON BACKGROUND
NEXT i

curline = 0
lineaddr = linetable(0)
linepos = 1

SOUND CLEAR
VOICE 1 ON
VOICE 2 ON
VOICE 3 ON
VOICE 4 ON
ticks = 1

CALL SPRITES_ENABLE(1)
CALL BG_ENABLE(1)
' Show the left-most 8 pixels as well, the library leaves them hidden
ASM
  lda PPUMASK_SHADOW
  ora #%00000110
  sta PPUMASK_SHADOW
  sta PPUMASK
END ASM
CALL VBLANK_NMI_ENABLE(1)

'==========================================================
' MAIN LOOP
'==========================================================

DO
  CALL WAIT_FRAME()

  ' The upper part of the screen is static. Wait for sprite 0 and switch to the
  ' scroll position of the lower part
  CALL splitscroll(bx)

  ' The rest of the frame is ours
  fr = fr + 1
  bx = (bx + 2) AND 511
  IF (bx AND 7) = 0 THEN CALL streamcolumn()
  CALL animatewave()
  CALL twinkle()
  CALL musictick()
LOOP

'==========================================================
' ROUTINES
'==========================================================

' Waits until the PPU has drawn sprite 0 and then changes the scroll position
' of the rest of the frame. Writing the scroll registers in the middle of the
' frame has to follow the sequence below, because it also sets the line where
' the PPU continues. The line is in the bar, which is as tall as the part
' where the switch can happen, so a few cycles of jitter go unnoticed
SUB splitscroll (xs AS WORD) STATIC
  ASM
    lda FC
    sta R0
    ; The flag is still set from the last frame: wait until it is cleared
.waitclear
    bit PPUSTATUS
    bvc .waithit
    lda FC
    cmp R0
    beq .waitclear
    jmp .done           ; A new frame has started: give up
.waithit
    bit PPUSTATUS
    bvs .hit
    lda FC
    cmp R0
    beq .waithit
    jmp .done
.hit
    lda {xs} + 1        ; Bit 8 of the position selects the nametable
    and #1
    asl
    asl
    sta PPUADDR
    lda #113            ; SPLIT_Y + 2: the line the PPU draws next
    sta PPUSCROLL
    lda {xs}
    sta PPUSCROLL
    lsr
    lsr
    lsr
    ora #$C0            ; Low 3 bits of the row (113 / 8 = 14) shifted by 5
    sta PPUADDR
.done
  END ASM
END SUB

' Puts the text of the wave on sprites, one for every letter but not for the
' spaces, because an empty sprite still counts to the limit of 8 on a line
SUB initwave () STATIC
  wavelen = 0
  FOR i = 1 TO wavetext(0)
    IF wavetext(i) <> 32 THEN
      wavex(wavelen) = WAVE_X + (i - 1) * 8
      wavephase(wavelen) = (i - 1) * 4
      SPRITE FIRST_WAVE_SPRITE + wavelen SHAPE wavetext(i) - 32 AT wavex(wavelen), WAVE_Y XYFLIP 0, 0 ON BACKGROUND
      wavelen = wavelen + 1
    END IF
  NEXT i
END SUB

SUB animatewave () STATIC
  FOR i = 0 TO wavelen - 1
    SPRITE FIRST_WAVE_SPRITE + i AT wavex(i), WAVE_Y + sine((fr + wavephase(i)) AND 63)
  NEXT i
  IF (fr AND 3) = 0 THEN
    FOR i = 0 TO wavelen - 1
      SPRITE FIRST_WAVE_SPRITE + i COLOR (i + SHR(fr, 2)) AND 3
    NEXT i
  END IF
END SUB

' One star changes its shape on every 4th frame
SUB twinkle () STATIC
  IF (fr AND 3) = 0 THEN
    i = SHR(fr, 2) AND 7
    IF i < NUM_STARS THEN
      n = (SHR(fr, 5) + i) AND 3
      IF n = 3 THEN n = 1
      SPRITE FIRST_STAR_SPRITE + i SHAPE SPR_TWINKLE + n
    END IF
  END IF
END SUB

' Queues the next column of the scroller. A letter is two tiles wide, and the
' tiles of a letter are stored column by column
SUB streamcolumn () STATIC
  IF half = 0 THEN
    IF linepos > PEEK(lineaddr) THEN
      curline = curline + 1
      IF curline = NUM_LINES THEN curline = 0
      lineaddr = linetable(curline)
      linepos = 1
    END IF
    bigtile = 64 + bigmap(PEEK(lineaddr + linepos) - 32) * 4
    colbuf(0) = bigtile
    colbuf(1) = bigtile + 1
    half = 1
  ELSE
    colbuf(0) = bigtile + 2
    colbuf(1) = bigtile + 3
    half = 0
    linepos = linepos + 1
  END IF
  ' The column that will appear at the right edge of the screen next. The two
  ' nametables are 64 columns together
  target = (CBYTE(SHR(bx, 3)) + 32) AND 63
  CALL DRAW_COL(SHR(target, 5), target AND 31, SCROLLER_ROW, @colbuf, 2)
END SUB

'==========================================================
' MUSIC
'==========================================================

' Called on every frame, plays a new step on every 7th
SUB musictick () STATIC
  ticks = ticks - 1
  IF ticks = 0 THEN
    ticks = FRAMES_PER_STEP
    CALL playstep()
    seqpos = seqpos + 1
    IF seqpos = SONG_LENGTH THEN seqpos = 0
  END IF
END SUB

' The song is 8 bars of 16 steps. Voice 1 plays the melody, voice 2 arpeggios
' on the chords, voice 3 (triangle) the bass line and voice 4 (noise) drums
SUB playstep () STATIC
  bar = SHR(seqpos, 4)
  s16 = seqpos AND 15

  note = lead(seqpos)
  IF note > 0 THEN
    VOICE 1 PULSE 2 DURATION 1 ENVELOPE 3 TONE notes(note)
  END IF

  IF (s16 AND 1) = 1 THEN
    note = chordnotes(chordseq(bar) * 4 + arppat(SHR(s16, 1)))
    VOICE 2 PULSE 1 DURATION 1 ENVELOPE 1 TONE notes(note)
  END IF

  ' The triangle sounds an octave lower than a pulse with the same timer value
  IF basspat(s16) > 0 THEN
    note = bassroot(bar) + (basspat(s16) - 1) * 12 + 12
    VOICE 3 ENVELOPE 36 DURATION 1 TONE notes(note)
  END IF

  ' The last bar has a drum fill
  IF bar = 7 THEN note = 16 ELSE note = 0
  SELECT CASE drumpat(note + s16)
    CASE 1
      VOICE 4 DURATION 1 ENVELOPE 2 TONE 13
    CASE 2
      VOICE 4 DURATION 1 ENVELOPE 3 TONE 8
    CASE 3
      VOICE 4 DURATION 1 ENVELOPE 0 TONE $82
  END SELECT
END SUB

'==========================================================
' DATA
'==========================================================

palette:
' Background: sky and small text, XC=BASIC, NES, scroller
DATA AS BYTE $0F, $01, $21, $30,  $0F, $01, $2C, $30
DATA AS BYTE $0F, $06, $27, $38,  $0F, $03, $24, $35
' Sprites: the wave letters change between these, the stars use the third
DATA AS BYTE $0F, $00, $17, $38,  $0F, $00, $1A, $3A
DATA AS BYTE $0F, $00, $1C, $3C,  $0F, $00, $15, $35

wavetextdata:
DATA AS STRING * 20 "NOW AVAILABLE FOR"

starxtable:
DATA AS BYTE 24, 216, 40, 200, 232, 16
starytable:
DATA AS BYTE 28, 36, 70, 84, 100, 92

' The tile of the scroller font for the ASCII characters 32-95
bigmaptable:
DATA AS BYTE 0, 27, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 31, 30, 28, 0
DATA AS BYTE 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 29, 0, 0
DATA AS BYTE 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15
DATA AS BYTE 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 0, 0, 0, 0, 0

sinetable:
DATA AS BYTE 7, 8, 8, 9, 10, 10, 11, 11, 12, 12, 13, 13, 13, 14, 14, 14
DATA AS BYTE 14, 14, 14, 14, 13, 13, 13, 12, 12, 11, 11, 10, 10, 9, 8, 8
DATA AS BYTE 7, 6, 6, 5, 4, 4, 3, 3, 2, 2, 1, 1, 1, 0, 0, 0
DATA AS BYTE 0, 0, 0, 0, 1, 1, 1, 2, 2, 3, 3, 4, 4, 5, 6, 6

' The scroller text, 96 characters per line at most
linetabledata:
DATA AS WORD @line1, @line2, @line3, @line4, @line5
line1:
DATA AS STRING * 96 "XC=BASIC IS NOW AVAILABLE FOR THE NINTENDO ENTERTAINMENT SYSTEM!      "
line2:
DATA AS STRING * 96 "WRITE YOUR OWN NES GAMES IN BASIC, WITH SPRITES, SCROLLING AND SOUND.      "
line3:
DATA AS STRING * 96 "THIS DEMO WAS WRITTEN IN XC=BASIC. IT IS A SPLIT SCREEN WITH A SPRITE WAVE, "
line4:
DATA AS STRING * 96 "A TEXT SCROLLER AND FOUR CHANNEL MUSIC FROM THE APU.      "
line5:
DATA AS STRING * 96 "GET XC=BASIC AT XC-BASIC.NET      "

' Timer values of the pulse voices for the notes A1 to C6 (index 1-55)
notetable:
DATA AS WORD 0, 2033, 1919, 1811, 1709, 1613, 1523, 1437
DATA AS WORD 1356, 1280, 1208, 1140, 1076, 1016, 959, 905
DATA AS WORD 854, 806, 761, 718, 678, 640, 604, 570
DATA AS WORD 538, 507, 479, 452, 427, 403, 380, 359
DATA AS WORD 338, 319, 301, 284, 268, 253, 239, 225
DATA AS WORD 213, 201, 189, 179, 169, 159, 150, 142
DATA AS WORD 134, 126, 119, 112, 106, 100, 94, 89

' Chords: Am, F, C, G (root, third, fifth and octave)
chordtable:
DATA AS BYTE A3, C4, E4, A4
DATA AS BYTE F3, A3, C4, F4
DATA AS BYTE C4, E4, G4, C5
DATA AS BYTE G3, B3, D4, G4

' The chord of each bar: Am F C G F G Am G
chordsequence:
DATA AS BYTE 0, 1, 2, 3, 1, 3, 0, 3

' The root of the bass line in each bar
bassroots:
DATA AS BYTE A1, F2, C2, G2, F2, G2, A1, G2

' 1 = root, 2 = one octave up
basspattern:
DATA AS BYTE 1, 0, 1, 0, 2, 0, 1, 0, 1, 0, 1, 0, 2, 0, 1, 1

' Chord note of the arpeggio on the odd steps
arppattern:
DATA AS BYTE 0, 1, 2, 3, 2, 1, 2, 3

' 1 = kick, 2 = snare, 3 = hi-hat. The second pattern is the fill
drumpattern:
DATA AS BYTE 1, 0, 3, 0, 2, 0, 3, 0, 1, 0, 3, 1, 2, 0, 3, 3
DATA AS BYTE 1, 0, 3, 0, 2, 0, 3, 0, 1, 0, 2, 0, 2, 2, 2, 2

' The melody. One row is one bar, a step is a sixteenth note
leaddata:
DATA AS BYTE A4, 0, C5, 0, E5, 0, A5, 0,  0, 0, G5, 0, E5, 0, C5, 0
DATA AS BYTE A4, 0, C5, 0, F5, 0, A5, 0,  0, 0, G5, 0, F5, 0, C5, 0
DATA AS BYTE G4, 0, C5, 0, E5, 0, G5, 0,  0, 0, E5, 0, C5, 0, G4, 0
DATA AS BYTE B4, 0, D5, 0, G5, 0, B5, 0,  0, 0, A5, 0, G5, 0, D5, 0
DATA AS BYTE A5, 0, 0, 0, F5, 0, 0, 0,    C5, 0, 0, 0, F5, 0, A5, 0
DATA AS BYTE G5, 0, 0, 0, D5, 0, 0, 0,    B4, 0, 0, 0, D5, 0, G5, 0
DATA AS BYTE E5, 0, 0, E5, 0, A5, 0, 0,   G5, 0, E5, 0, C5, 0, E5, 0
DATA AS BYTE D5, 0, 0, D5, 0, G5, 0, 0,   B5, 0, A5, 0, G5, 0, D5, 0

' Both nametables and their attribute tables, 2048 bytes
screendata:
INCBIN "resources/screen.bin"
