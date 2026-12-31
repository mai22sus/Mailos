; ============================================================
; MailOS - Interface gráfica
; Fonte grande pixelada (8x12, escala 2x) para texto vertical do Menu Iniciar
; Usada exclusivamente para "MailOS Beta"
; ============================================================

FONTE_V_LARGURA equ 8
FONTE_V_ALTURA  equ 12
FONTE_V_ESCALA  equ 2

; indices: 0=M 1=a 2=i 3=l 4=O 5=S 6=espaco 7=B 8=e 9=t
fonte_vertical_tabela:
    db 0    ; 'M'
    db 1    ; 'a'
    db 2    ; 'i'
    db 3    ; 'l'
    db 4    ; 'O'
    db 5    ; 'S'
    db 6    ; ' '
    db 7    ; 'B'
    db 8    ; 'e'
    db 9    ; 't'
    db 1    ; 'a'
FONTE_VERTICAL_TEXTO_TAM equ 11

fonte_vertical_glyphs:
; M (indice 0)
    db 0x66
    db 0x7E
    db 0x7E
    db 0x7E
    db 0x66
    db 0x66
    db 0x66
    db 0x66
    db 0x66
    db 0x66
    db 0x66
    db 0x00

; a (indice 1)
    db 0x00
    db 0x00
    db 0x3C
    db 0x66
    db 0x06
    db 0x3E
    db 0x66
    db 0x66
    db 0x66
    db 0x3E
    db 0x00
    db 0x00

; i (indice 2)
    db 0x18
    db 0x18
    db 0x00
    db 0x38
    db 0x18
    db 0x18
    db 0x18
    db 0x18
    db 0x18
    db 0x3C
    db 0x00
    db 0x00

; l (indice 3)
    db 0x38
    db 0x18
    db 0x18
    db 0x18
    db 0x18
    db 0x18
    db 0x18
    db 0x18
    db 0x18
    db 0x3C
    db 0x00
    db 0x00

; O (indice 4)
    db 0x3C
    db 0x66
    db 0x66
    db 0x66
    db 0x66
    db 0x66
    db 0x66
    db 0x66
    db 0x66
    db 0x3C
    db 0x00
    db 0x00

; S (indice 5)
    db 0x3C
    db 0x66
    db 0x60
    db 0x60
    db 0x3C
    db 0x06
    db 0x06
    db 0x66
    db 0x3C
    db 0x00
    db 0x00
    db 0x00

; sp (indice 6)
    db 0x00
    db 0x00
    db 0x00
    db 0x00
    db 0x00
    db 0x00
    db 0x00
    db 0x00
    db 0x00
    db 0x00
    db 0x00
    db 0x00

; B (indice 7)
    db 0x7C
    db 0x66
    db 0x66
    db 0x7C
    db 0x66
    db 0x66
    db 0x66
    db 0x66
    db 0x66
    db 0x7C
    db 0x00
    db 0x00

; e (indice 8)
    db 0x00
    db 0x00
    db 0x3C
    db 0x66
    db 0x7E
    db 0x60
    db 0x60
    db 0x66
    db 0x3C
    db 0x00
    db 0x00
    db 0x00

; t (indice 9)
    db 0x18
    db 0x18
    db 0x7E
    db 0x18
    db 0x18
    db 0x18
    db 0x18
    db 0x18
    db 0x1E
    db 0x0C
    db 0x00
    db 0x00


; ------------------------------------------------------------
; fonte_vertical_desenhar_glyph
; Desenha um glifo 8x12 girado 90° anti-horário (leitura de baixo para cima),
; com escala 2x (pixelado grande).
;
; Entrada:
;   ECX = índice do glifo (0..9)
;   EDI = x destino (top-left do bounding box rotacionado)
;   ESI = y destino (top-left do bounding box rotacionado)
;   EBX = cor (0x00RRGGBB)
; Saída:
;   EAX = avanço vertical (altura do caractere rotacionado) em pixels
; ------------------------------------------------------------
fonte_vertical_desenhar_glyph:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11
    push r12
    push r13
    push r14
    push r15

    mov r8d, edi            ; dest_x
    mov r9d, esi            ; dest_y
    mov r10d, ebx           ; cor
    mov r11d, ecx           ; glyph index

    ; ponteiro do glifo
    lea rsi, [rel fonte_vertical_glyphs]
    mov eax, r11d
    mov edx, FONTE_V_ALTURA
    mul edx                 ; eax = index * 12
    add rsi, rax            ; rsi = glyph ptr

    xor r12d, r12d          ; row (r) 0..11
.row:
    cmp r12d, FONTE_V_ALTURA
    jae .fim
    movzx r13d, byte [rsi + r12] ; bits da linha
    xor r14d, r14d          ; col (c) 0..7
.col:
    cmp r14d, FONTE_V_LARGURA
    jae .next_row

    ; testa bit (bit7 = col0)
    mov eax, 0x80
    mov ecx, r14d
    shr eax, cl
    test r13d, eax
    jz .next_col

    ; Rotação 90° CCW: (c,r) -> (r, (W-1-c))
    ; dest_px = r * escala
    ; dest_py = (W-1-c) * escala
    mov eax, r12d
    shl eax, 1              ; *2 (escala)
    mov r15d, eax           ; dx base
    mov eax, FONTE_V_LARGURA
    sub eax, 1
    sub eax, r14d
    shl eax, 1              ; *2
    mov edx, eax            ; dy base

    ; desenha bloco 2x2
    ; (0,0)
    mov eax, r8d
    add eax, r15d
    mov ebx, r9d
    add ebx, edx
    mov edi, r10d
    call desenho_colocar_pixel
    ; (1,0)
    mov eax, r8d
    add eax, r15d
    add eax, 1
    mov ebx, r9d
    add ebx, edx
    mov edi, r10d
    call desenho_colocar_pixel
    ; (0,1)
    mov eax, r8d
    add eax, r15d
    mov ebx, r9d
    add ebx, edx
    add ebx, 1
    mov edi, r10d
    call desenho_colocar_pixel
    ; (1,1)
    mov eax, r8d
    add eax, r15d
    add eax, 1
    mov ebx, r9d
    add ebx, edx
    add ebx, 1
    mov edi, r10d
    call desenho_colocar_pixel

.next_col:
    inc r14d
    jmp .col
.next_row:
    inc r12d
    jmp .row

.fim:
    mov eax, FONTE_V_LARGURA
    shl eax, 1              ; avanço = largura original * escala = 16px
    pop r15
    pop r14
    pop r13
    pop r12
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; fonte_vertical_desenhar_texto_menu
; Desenha "MailOS Beta" na vertical (baixo->cima) dentro da faixa.
; "MailOS" em cinza-claro, "Beta" em branco.
;
; Entrada:
;   EDI = x da faixa (esquerda)
;   ESI = y topo interno da faixa
;   ECX = altura interna da faixa
;   EDX = largura da faixa
; ------------------------------------------------------------
fonte_vertical_desenhar_texto_menu:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11
    push r12
    push r13
    push r14
    push r15

    mov r8d, edi            ; faixa x
    mov r9d, esi            ; faixa y topo
    mov r10d, ecx           ; faixa altura
    mov r11d, edx           ; faixa largura

    ; Altura total do texto: 11 chars * 16px (W*escala) = 176px
    ; (rotacionado: cada char tem "altura" = FONTE_V_LARGURA*FONTE_V_ESCALA = 16)
    mov eax, FONTE_VERTICAL_TEXTO_TAM
    mov ebx, FONTE_V_LARGURA
    shl ebx, 1              ; * escala 2 = 16
    mul ebx
    mov r12d, eax           ; total altura texto

    ; y inicial (centralizado, texto vai para cima? não: desenhamos do topo para baixo na tela,
    ; mas cada glifo está rotacionado para leitura bottom-to-top)
    ; Para ler de baixo para cima, o primeiro caractere 'M' deve ficar embaixo.
    ; Então desenhamos do fim para o começo? Ou desenhamos na ordem normal mas posicionando
    ; de baixo para cima.
    ; Vamos posicionar 'M' mais embaixo e 'a' final mais em cima.
    mov eax, r10d
    sub eax, r12d
    shr eax, 1
    add eax, r9d            ; y_topo_texto
    mov r13d, eax

    ; x centralizado na faixa (largura do glifo rotacionado = FONTE_V_ALTURA*escala = 24)
    mov eax, FONTE_V_ALTURA
    shl eax, 1              ; 24
    mov ebx, r11d
    sub ebx, eax
    shr ebx, 1
    add ebx, r8d
    mov r14d, ebx           ; x texto

    ; Desenhar caracteres na ordem inversa de posição visual:
    ; índice 0 ('M') deve aparecer mais embaixo.
    ; então posição y do char i = y_topo_texto + ( (N-1-i) * char_h )
    xor r15d, r15d          ; i = 0..10 (índice no texto)
.loop:
    cmp r15d, FONTE_VERTICAL_TEXTO_TAM
    jae .fim

    ; glyph index
    lea rsi, [rel fonte_vertical_tabela]
    movzx ecx, byte [rsi + r15]

    ; y = y_topo_texto + ((N-1-i) * 16)
    mov eax, FONTE_VERTICAL_TEXTO_TAM
    sub eax, 1
    sub eax, r15d
    mov ebx, FONTE_V_LARGURA
    shl ebx, 1              ; 16
    mul ebx
    add eax, r13d
    mov esi, eax            ; y
    mov edi, r14d           ; x

    ; cor: "MailOS" (0-5) cinza claro, espaço (6) cinza, "Beta" (7-10) branco
    cmp r15d, 7
    jb .cor_clara
    mov ebx, 0x00FFFFFF     ; branco (Beta)
    jmp .desenha
.cor_clara:
    mov ebx, 0x00C0C0C0     ; cinza-claro (MailOS / espaço)
.desenha:
    push r15
    push r14
    push r13
    push r12
    push r11
    push r10
    push r9
    push r8
    call fonte_vertical_desenhar_glyph
    pop r8
    pop r9
    pop r10
    pop r11
    pop r12
    pop r13
    pop r14
    pop r15

    inc r15d
    jmp .loop

.fim:
    pop r15
    pop r14
    pop r13
    pop r12
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret
