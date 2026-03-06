.include "m328Pdef.inc"

.equ CUR_BUF = 0x06BE
.equ CUR_BUF_END = 0x06CD
.equ RES_BUF = 0x06AF
.equ RES_BUF_END = 0x06BE
.equ PREV_BUF = 0x06A0
.equ PREV_BUF_END = 0x06AF
.equ VRAM = 0x0100
.equ VRAM_END = 0x06A0
.equ VSYNC_LENGTH = 75
.equ HSYNC_LENGTH = 942
.equ LINE_DISPLAY_START = 237
.equ FRAME_LINES = 312
.equ VSYNC_PULSES = 7
.equ FIRST_RENDER_LINE = 54
.equ HRES = 120
.equ VRES = 96

.def BYTE_NUM = r20
.def LINE_NUM = r21
.def CELL_0 = r7
.def CELL_1 = r8
.def CELL_2 = r9
.def CELL_3 = r10
.def CELL_4 = r11
.def CELL_5 = r12
.def CELL_6 = r13
.def CELL_7 = r14
.def ZERO = r2
.def DRAW = r22
.def LINE_CNT_LOW = r24
.def LINE_CNT_HIGH = r25
.def INT_TEMP = r23
.def PRNGSN = r4

.dseg
VRAM_SPACE: .byte 1440
CUR_BUF_SPACE: .byte 15
PREV_BUF_SPACE: .byte 15
RES_BUF_SPACE: .byte 15
STACK_SPACE: .byte 64
LUT_SPACE: .byte 18

; ----------------------------------------------------

.macro nop3
	nop
	nop
	nop
.endmacro

; ----------------------------------------------------

.cseg
.org 0x00
rjmp BOOT
.org 0x1A
rjmp DRAW_LINE
.org 0x34

; ----------------------------------------------------

BOOT:
	; Inicjalizacja IO
	sbi DDRD, DDD7
	sbi DDRB, DDB1
	sbi PORTB, PB0
	sbi PORTD, PD2
	sbi PORTD, PD3
	sbi PORTD, PD4

	; Inicjalizacja rejestrów
	clr ZERO
	clr LINE_CNT_LOW
	clr LINE_CNT_HIGH
	clr DRAW

	; Inicjalizacja timera 1
	ldi r16, (1<<COM1A1)|(1<<COM1A0)|(1<<WGM11)
	sts TCCR1A, r16
	ldi r16, (1<<WGM13)|(1<<WGM12)|(1<<CS10)
	sts TCCR1B, r16
	ldi r16, 0
	sts OCR1AH, r16
	ldi r16, 75
	sts OCR1AL, r16
	ldi r16, 0x03
	sts ICR1H, r16
	ldi r16, 0xFF
	sts ICR1L, r16
	ldi r16, (1<<TOIE1)
	sts TIMSK1, r16

	; Wypełnij pamięć losowš wartociš i wypełnij tablicę podglšdowš
	rcall REGENERATE

	; Włšczenie globalnych przerwań
	sei

	; Let the game begin
	rjmp LOOP_GAME_START

; ----------------------------------------------------

LOOP:
	rcall DELAY
	; sbis PIND, PD2
	sbis PIND, PD3
	rcall REGENERATE
	sbis PIND, PD4
	rjmp LOOP_GAME_START
	rjmp LOOP

; ----------------------------------------------------

LOOP_GAME_START:
	rcall DELAY
	rcall DELAY
	rcall DELAY
	rcall DELAY
	rcall DELAY
LOOP_GAME:
	rcall GAME
	sbis PIND, PD4
	rjmp LOOP
	rjmp LOOP_GAME

; ----------------------------------------------------

DRAW_LINE:
	cli
	in INT_TEMP, SREG
	push INT_TEMP

	; Zlicz numer linii
	adiw LINE_CNT_LOW, 1

	cpi LINE_CNT_HIGH, 0x01
	brlo COUNT_LINE_SKIP2

	; Włšcz HSync
	cpi LINE_CNT_LOW, LOW(305)
	brne COUNT_LINE_SKIP1
	ldi INT_TEMP, HIGH(942)
	sts OCR1AH, INT_TEMP
	ldi INT_TEMP, LOW(942)
	sts OCR1AL, INT_TEMP
	rjmp COUNT_LINE_SKIP4
	COUNT_LINE_SKIP1:

	; Włšcz VSync
	cpi LINE_CNT_LOW, LOW(312)
	brne COUNT_LINE_SKIP2
	ldi INT_TEMP, 0
	sts OCR1AH, INT_TEMP
	ldi INT_TEMP, LOW(75)
	sts OCR1AL, INT_TEMP
	clr LINE_CNT_LOW
	clr LINE_CNT_HIGH
	clr YL
	ldi YH, 0x01
	rjmp COUNT_LINE_SKIP4
	COUNT_LINE_SKIP2:

	cpi LINE_CNT_HIGH, 0x01
	brge COUNT_LINE_SKIP4

	; Włšcz rysowanie linii
	cpi LINE_CNT_LOW, 54
	brne COUNT_LINE_SKIP3
	ser DRAW
	rjmp COUNT_LINE_SKIP4
	COUNT_LINE_SKIP3:

	; Wyłšcz rysowanie linii
	cpi LINE_CNT_LOW, 246
	brne COUNT_LINE_SKIP4
	clr DRAW
	COUNT_LINE_SKIP4:

	; Pomiń jeżeli nie trzeba rysować
	sbrs DRAW, 0
	rjmp DRAW_LINE_END

	; Synchronizuj rozpoczęcie rysowania linii
	push r17
	lds r17, TCNT1L
	ldi INT_TEMP, 210
	subi INT_TEMP, 10
	sub INT_TEMP, r17
	DRAW_LINE_SYNC_LOOP:
	subi INT_TEMP, 3
	brcc DRAW_LINE_SYNC_LOOP
	subi INT_TEMP, 0-3
	breq DRAW_LINE_SYNC_SKIP1
	dec INT_TEMP
	breq DRAW_LINE_SYNC_SKIP2
	rjmp DRAW_LINE_SYNC_SKIP2
	DRAW_LINE_SYNC_SKIP1:
	nop
	DRAW_LINE_SYNC_SKIP2:

	; Przygotuj rejestry i rozpocznij rysowanie
	push r16
	in r17, PORTD
	ldi r16, 15
	rjmp DRAW_ENTER

	DRAW_LOOP:
	bst INT_TEMP, 0
	bld r17, 7
	out PORTD, r17

	DRAW_ENTER:
	ld INT_TEMP, Y+
	nop
	bst INT_TEMP, 7
	bld r17, 7
	out PORTD, r17
	nop3

	bst INT_TEMP, 6
	bld r17, 7
	out PORTD, r17
	nop3

	bst INT_TEMP, 5
	bld r17, 7
	out PORTD, r17
	nop3

	bst INT_TEMP, 4
	bld r17, 7
	out PORTD, r17
	nop3

	bst INT_TEMP, 3
	bld r17, 7
	out PORTD, r17
	nop3

	bst INT_TEMP, 2
	bld r17, 7
	out PORTD, r17
	nop3

	bst INT_TEMP, 1
	bld r17, 7
	out PORTD, r17

	dec r16
	brne DRAW_LOOP

	nop
	bst INT_TEMP, 0
	bld r17, 7
	out PORTD, r17

	andi r17, 0x7F
	nop3
	nop
	nop
	out PORTD, r17

	pop r16
	pop r17

	sbrs LINE_CNT_LOW, 0
	sbiw YL, 15

	DRAW_LINE_END:
	pop INT_TEMP
	out SREG, INT_TEMP
	reti

; ----------------------------------------------------

DELAY:
	ldi r18, 0x0F
	DELAY3:
	ldi r17, 0xFF
	DELAY2:
	ldi r16, 0xFF
	DELAY1:
	dec r16
	nop
	brne DELAY1
	dec r17
	brne DELAY2
	dec r18
	brne DELAY3
	ret

; ----------------------------------------------------

REGENERATE:
	clr YL
	ldi YH, 0x01
	FILL_LOOP:
	rcall PRNG
	st Y+, r16
	cpi YL, LOW(VRAM_END)
	brlo FILL_LOOP
	cpi YH, HIGH(VRAM_END)
	brlo FILL_LOOP
	ldi XH, 0x01
	ldi XL, 0x00
	ret

; ----------------------------------------------------

PRNG:
	ldi r16, (1<<ADEN)|(1<<ADSC)
	sts ADCSRA, r16
	PRNG_LOOP:
	lds r16, ADCSRA
	sbrs r16, ADIF
	rjmp PRNG_LOOP
	sts ADCSRA, r16
	lds r16, TCNT1L
	mul r16, PRNGSN
	inc PRNGSN
	eor r0, r1
	lds r16, ADCL
	add r0, r16
	mov r16, r0
	ret

; ----------------------------------------------------

GAME:
	; Wyczyć bufor poprzedniej linii
	clr r16
	ldi XL, LOW(PREV_BUF)
	ldi XH, HIGH(PREV_BUF)
	GAME_LOOP_1:
	st X+, r16
	cpi XL, LOW(PREV_BUF_END)
	brne GAME_LOOP_1

	; Przenie dane z 1 linii do bufora obecnej linii przed zmianš
	clr r16
	ldi XL, LOW(CUR_BUF)
	ldi XH, HIGH(CUR_BUF)
	ldi ZL, 0x00
	ldi ZH, 0x01
	GAME_LOOP_2:
	ld r16, Z+
	st X+, r16
	cpi XL, LOW(CUR_BUF_END)
	brne GAME_LOOP_2

	; Wyczyć bufor wynikowy obecnej linii
	clr r16
	ldi XL, LOW(RES_BUF)
	ldi XH, HIGH(RES_BUF)
	GAME_LOOP_3:
	st X+, r16
	cpi XL, LOW(RES_BUF_END)
	brne GAME_LOOP_3

	; Wyczyć pozostałe rejestry
	clr BYTE_NUM
	clr LINE_NUM

	; Pętla gry (linie)
	GAME_LOOP_LINE:
	; Pętla gry (bajty)
	GAME_LOOP_BYTE:

	; Inicjalizuj bufory sumy (umieszczajšc w nich obecny stan komórki)
	rcall SET_POINTER
	ld r16, X
	bst r16, 7
	bld CELL_7, 4
	bst r16, 6
	bld CELL_6, 4
	bst r16, 5
	bld CELL_5, 4
	bst r16, 4
	bld CELL_4, 4
	bst r16, 3
	bld CELL_3, 4
	bst r16, 2
	bld CELL_2, 4
	bst r16, 1
	bld CELL_1, 4
	bst r16, 0
	bld CELL_0, 4

	; Jeżeli to nie jest pierwszy bajt zlicz dane z lewej strony
	cpi BYTE_NUM, 0
	breq GAME_COUNT_SKIP_0
	; Zlicz dane z lewej strony
	rcall SET_POINTER
	sbiw XL, 1
	ld r16, X
	adiw XL, 1
	sbrc r16, 0
	inc CELL_7
	; Jeżeli to nie jest pierwsza linia to zlicz dane z góry z lewej
	cpi LINE_NUM, 0
	breq GAME_COUNT_SKIP_0_0
	ldi ZL, LOW(PREV_BUF)
	ldi ZH, HIGH(PREV_BUF)
	add ZL, BYTE_NUM
	ld r16, -Z
	sbrc r16, 0
	inc CELL_7
	GAME_COUNT_SKIP_0_0:
	; Jeżeli to nie jest ostatnia linia to zlicz dane z dołu z lewej
	cpi LINE_NUM, 95
	breq GAME_COUNT_SKIP_0_1
	adiw XL, 14
	ld r16, X
	sbiw XL, 14
	sbrc r16, 0
	inc CELL_7
	GAME_COUNT_SKIP_0_1:
	GAME_COUNT_SKIP_0:

	; Jeżeli to nie jest pierwszy bajt zlicz dane z prawej strony
	cpi BYTE_NUM, 14
	breq GAME_COUNT_SKIP_1
	; Zlicz dane z prawej strony
	rcall SET_POINTER
	adiw XL, 1
	ld r16, X
	sbiw XL, 1
	sbrc r16, 7
	inc CELL_0
	; Jeżeli to nie jest pierwsza linia to zlicz dane z góry z prawej
	cpi LINE_NUM, 0
	breq GAME_COUNT_SKIP_1_0
	ldi ZL, LOW(PREV_BUF)
	ldi ZH, HIGH(PREV_BUF)
	add ZL, BYTE_NUM
	inc ZL
	ld r16, Z
	sbrc r16, 7
	inc CELL_0
	GAME_COUNT_SKIP_1_0:
	; Jeżeli to nie jest ostatnia linia to zlicz dane z dołu z prawej
	cpi LINE_NUM, 95
	breq GAME_COUNT_SKIP_1_1
	adiw XL, 16
	ld r16, X
	sbiw XL, 16
	sbrc r16, 7
	inc CELL_0
	GAME_COUNT_SKIP_1_1:
	GAME_COUNT_SKIP_1:

	; Zlicz dane z lewej i prawej dla wewnętrznych komórek
	ld r16, X
	; 7
	sbrc r16, 6
	inc CELL_7
	; 6
	sbrc r16, 7
	inc CELL_6
	sbrc r16, 5
	inc CELL_6
	; 5
	sbrc r16, 6
	inc CELL_5
	sbrc r16, 4
	inc CELL_5
	; 4
	sbrc r16, 5
	inc CELL_4
	sbrc r16, 3
	inc CELL_4
	; 3
	sbrc r16, 4
	inc CELL_3
	sbrc r16, 2
	inc CELL_3
	; 2
	sbrc r16, 3
	inc CELL_2
	sbrc r16, 1
	inc CELL_2
	; 1
	sbrc r16, 2
	inc CELL_1
	sbrc r16, 0
	inc CELL_1
	; 0
	sbrc r16, 1
	inc CELL_0

	; Jeżeli to nie jest pierwsza linia zlicz dane z góry
	cpi LINE_NUM, 0
	breq GAME_COUNT_SKIP_2
	ldi ZL, LOW(PREV_BUF)
	ldi ZH, HIGH(PREV_BUF)
	add ZL, BYTE_NUM
	ld r16, Z
	sbrc r16, 7
	inc CELL_7
	sbrc r16, 6
	inc CELL_6
	sbrc r16, 5
	inc CELL_5
	sbrc r16, 4
	inc CELL_4
	sbrc r16, 3
	inc CELL_3
	sbrc r16, 2
	inc CELL_2
	sbrc r16, 1
	inc CELL_1
	sbrc r16, 0
	inc CELL_0
	; Zlicz dane z lewej i prawej z góry dla wewnętrznych komórek
	sbrc r16, 6
	inc CELL_7
	sbrc r16, 7
	inc CELL_6
	sbrc r16, 6
	inc CELL_5
	sbrc r16, 5
	inc CELL_4
	sbrc r16, 4
	inc CELL_3
	sbrc r16, 3
	inc CELL_2
	sbrc r16, 2
	inc CELL_1
	sbrc r16, 5
	inc CELL_6
	sbrc r16, 4
	inc CELL_5
	sbrc r16, 3
	inc CELL_4
	sbrc r16, 2
	inc CELL_3
	sbrc r16, 1
	inc CELL_2
	sbrc r16, 0
	inc CELL_1
	sbrc r16, 1
	inc CELL_0
	GAME_COUNT_SKIP_2:

	; Jeżeli to nie jest ostatnia linia zlicz dane z dołu
	cpi LINE_NUM, 95
	breq GAME_COUNT_SKIP_3
	adiw XL, 15
	ld r16, X
	sbrc r16, 7
	inc CELL_7
	sbrc r16, 6
	inc CELL_6
	sbrc r16, 5
	inc CELL_5
	sbrc r16, 4
	inc CELL_4
	sbrc r16, 3
	inc CELL_3
	sbrc r16, 2
	inc CELL_2
	sbrc r16, 1
	inc CELL_1
	sbrc r16, 0
	inc CELL_0
	; Zlicz dane z lewej i prawej z dołu dla wewnętrznych komórek
	sbrc r16, 6
	inc CELL_7
	sbrc r16, 7
	inc CELL_6
	sbrc r16, 6
	inc CELL_5
	sbrc r16, 5
	inc CELL_4
	sbrc r16, 4
	inc CELL_3
	sbrc r16, 3
	inc CELL_2
	sbrc r16, 2
	inc CELL_1
	sbrc r16, 5
	inc CELL_6
	sbrc r16, 4
	inc CELL_5
	sbrc r16, 3
	inc CELL_4
	sbrc r16, 2
	inc CELL_3
	sbrc r16, 1
	inc CELL_2
	sbrc r16, 0
	inc CELL_1
	sbrc r16, 1
	inc CELL_0
	GAME_COUNT_SKIP_3:

	; Zamień wyniki w skali stan(0-1)*suma(0-7) na wynikowy stan komórki(0-1) i zapisz go w buforze wynikowym
	mov r16, CELL_7
	rcall CALC_RESULT
	bld r18, 7
	mov r16, CELL_6
	rcall CALC_RESULT
	bld r18, 6
	mov r16, CELL_5
	rcall CALC_RESULT
	bld r18, 5
	mov r16, CELL_4
	rcall CALC_RESULT
	bld r18, 4
	mov r16, CELL_3
	rcall CALC_RESULT
	bld r18, 3
	mov r16, CELL_2
	rcall CALC_RESULT
	bld r18, 2
	mov r16, CELL_1
	rcall CALC_RESULT
	bld r18, 1
	mov r16, CELL_0
	rcall CALC_RESULT
	bld r18, 0
	ldi ZL, LOW(RES_BUF)
	ldi ZH, HIGH(RES_BUF)
	add ZL, BYTE_NUM
	st Z, r18

	; Zaktualizuj rejestry
	inc BYTE_NUM
	clr CELL_0
	clr CELL_1
	clr CELL_2
	clr CELL_3
	clr CELL_4
	clr CELL_5
	clr CELL_6
	clr CELL_7

	; Jeżeli to nie ostatni bajt to powtórz pętlę gry (bajty)
	cpi BYTE_NUM, 15
	breq GAME_LOOP_BYTE_END
	rjmp GAME_LOOP_BYTE
	GAME_LOOP_BYTE_END:

	; Przenie dane z bufora obecnej linii przed zmianš do bufora poprzedniej linii
	ldi XL, LOW(PREV_BUF)
	ldi XH, HIGH(PREV_BUF)
	ldi ZL, LOW(CUR_BUF)
	ldi ZH, HIGH(CUR_BUF)
	GAME_LOOP_4:
	ld r16, Z+
	st X+, r16
	cpi XL, LOW(PREV_BUF_END)
	brne GAME_LOOP_4

	; Przenie dane z bufora wynikowego obecnej linii do linii w pamięci i wzyczyć licznik bajtów
	clr BYTE_NUM
	rcall SET_POINTER
	ldi ZL, LOW(RES_BUF)
	ldi ZH, HIGH(RES_BUF)
	GAME_LOOP_5:
	ld r16, Z+
	st X+, r16
	cpi ZL, LOW(RES_BUF_END)
	brne GAME_LOOP_5

	; Przenie dane z obecnej (tej po przejciu) linii do bufora obecnej linii przed zmianš i zwiększ wartoć licznika linii
	inc LINE_NUM
	rcall SET_POINTER
	ldi ZL, LOW(CUR_BUF)
	ldi ZH, HIGH(CUR_BUF)
	GAME_LOOP_6:
	ld r16, X+
	st Z+, r16
	cpi ZL, LOW(CUR_BUF_END)
	brne GAME_LOOP_6

	; Wyczyć bufor wynikowy obecnej linii
	clr r16
	ldi XL, LOW(RES_BUF)
	ldi XH, HIGH(RES_BUF)
	GAME_LOOP_7:
	st X+, r16
	cpi XL, LOW(RES_BUF_END)
	brne GAME_LOOP_7

	; Jeżeli to nie ostatnia linia to powtórz pętlę gry (linie)
	cpi LINE_NUM, 96
	breq GAME_LOOP_LINE_END
	rjmp GAME_LOOP_LINE
	GAME_LOOP_LINE_END:

	IDORATION_END:
	ret

SET_POINTER:
	ldi XH, 0x01
	ldi XL, 0x00
	add XL, BYTE_NUM
	ldi r16, 15
	mul LINE_NUM, r16
	add XL, r0
	adc XH, r1
	ret

CALC_RESULT:
	clr r17
	cpi r16, 0x03
	brne CALC_RESULT_SKIP_0
	ser r17
	CALC_RESULT_SKIP_0:
	cpi r16, 0x12
	brne CALC_RESULT_SKIP_1
	ser r17
	CALC_RESULT_SKIP_1:
	cpi r16, 0x13
	brne CALC_RESULT_SKIP_2
	ser r17
	CALC_RESULT_SKIP_2:
	bst r17, 0
	ret

; ----------------------------------------------------
