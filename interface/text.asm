; ============================================================
; MailOS - Interface gráfica
; Renderização de texto (fonte padrão MS Sans Serif 8x16)
; ============================================================
;
; API principal:
;   texto_desenhar_char    - desenha 1 caractere
;   texto_desenhar_string  - desenha string (ponteiro + tamanho)
;   texto_desenhar_stringz - desenha string terminada em 0
;   texto_medir_largura    - calcula largura em pixels
;
; Convenções:
;   - Cor em 0x00RRGGBB
;   - Fundo transparente quando ECX = 0xFFFFFFFF
;   - Fonte padrão: fonte_bitmap / fonte_larguras (font.asm)
;

TEXTO_FUNDO_TRANSPARENTE equ 0xFFFFFFFF

; ------------------------------------------------------------
; texto_medir_largura
; Entrada:
;   RSI = ponteiro para string
;   RDX = tamanho (bytes)
; Saída:
;   EAX = largura total em pixels
; ------------------------------------------------------------
texto_medir_largura:
    push rbx
    push rcx
    push rdx
    push rsi
    push r8

    xor eax, eax                ; largura total
    xor ecx, ecx                ; indice

.loop:
    cmp rcx, rdx
    jae .fim
    movzx ebx, byte [rsi + rcx]
    cmp bl, FONTE_ASCII_INICIO
    jb .fallback
    cmp bl, FONTE_ASCII_FIM
    ja .fallback
    sub bl, FONTE_ASCII_INICIO
    movzx ebx, bl
    lea r8, [fonte_larguras]
    movzx ebx, byte [r8 + rbx]
    add eax, ebx
    jmp .proximo
.fallback:
    add eax, 6
.proximo:
    inc rcx
    jmp .loop

.fim:
    pop r8
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; texto_desenhar_char
; Entrada:
;   AL  = caractere ASCII
;   EDI = x
;   ESI = y
;   EBX = cor do texto (0x00RRGGBB)
;   ECX = cor de fundo (0xFFFFFFFF = transparente)
; Saída:
;   EAX = avanço (largura) do caractere
; ------------------------------------------------------------
texto_desenhar_char:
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

    mov r8d, edi            ; x base
    mov r9d, esi            ; y base
    mov r10d, ebx           ; fg
    mov r11d, ecx           ; bg
    movzx ecx, al           ; char

    cmp ecx, FONTE_ASCII_INICIO
    jb .fallback
    cmp ecx, FONTE_ASCII_FIM
    ja .fallback
    sub ecx, FONTE_ASCII_INICIO
    jmp .ok
.fallback:
    mov ecx, ('?' - FONTE_ASCII_INICIO)
.ok:
    mov r13d, ecx           ; glyph index

    lea rsi, [rel fonte_larguras]
    movzx eax, byte [rsi + rcx]
    mov r12d, eax           ; advance

    lea rsi, [rel fonte_bitmap]
    mov eax, r13d
    shl eax, 4
    add rsi, rax            ; rsi = glyph ptr

    xor ebx, ebx            ; row
.row:
    cmp ebx, FONTE_ALTURA
    jae .fim
    movzx edx, byte [rsi + rbx] ; row bits
    xor ecx, ecx            ; col
.col:
    cmp ecx, FONTE_LARGURA
    jae .next_row

    mov eax, 0x80
    push rcx
    shr eax, cl
    pop rcx
    test edx, eax
    jz .bg

    ; pixel foreground
    push rbx
    push rcx
    push rdx
    mov eax, r8d
    add eax, ecx            ; x
    mov edi, r9d
    add edi, ebx            ; y
    mov ebx, edi            ; y
    mov edi, r10d           ; fg
    call desenho_colocar_pixel
    pop rdx
    pop rcx
    pop rbx
    jmp .next_col

.bg:
    cmp r11d, TEXTO_FUNDO_TRANSPARENTE
    je .next_col
    push rbx
    push rcx
    push rdx
    mov eax, r8d
    add eax, ecx
    mov edi, r9d
    add edi, ebx
    mov ebx, edi
    mov edi, r11d           ; bg
    call desenho_colocar_pixel
    pop rdx
    pop rcx
    pop rbx

.next_col:
    inc ecx
    jmp .col
.next_row:
    inc ebx
    jmp .row

.fim:
    mov eax, r12d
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
; texto_desenhar_string
; Entrada:
;   RSI = ponteiro para string
;   RDX = tamanho (bytes)
;   EDI = x
;   ESI = y
;   EBX = cor do texto (0x00RRGGBB)
;   ECX = cor de fundo (0xFFFFFFFF = transparente)
; Saída:
;   EAX = largura total desenhada
; ------------------------------------------------------------
texto_desenhar_string:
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

    mov r8, rsi             ; ptr
    mov r9, rdx             ; len
    mov r10d, edi           ; x
    mov r11d, esi           ; y
    mov r12d, ebx           ; fg
    mov r13d, ecx           ; bg
    xor r14d, r14d          ; i
    xor r15d, r15d          ; total

.loop:
    cmp r14, r9
    jae .fim
    mov al, [r8 + r14]
    mov edi, r10d
    mov esi, r11d
    mov ebx, r12d
    mov ecx, r13d
    push r8
    push r9
    push r10
    push r11
    push r14
    push r15
    call texto_desenhar_char
    mov ecx, eax            ; advance
    pop r15
    pop r14
    pop r11
    pop r10
    pop r9
    pop r8
    add r10d, ecx
    add r15d, ecx
    inc r14
    jmp .loop

.fim:
    mov eax, r15d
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
; texto_desenhar_stringz
; Entrada:
;   RSI = ponteiro para string terminada em 0
;   EDI = x
;   ESI = y
;   EBX = cor do texto
;   ECX = cor de fundo (0xFFFFFFFF = transparente)
; Saída:
;   EAX = largura total desenhada
; ------------------------------------------------------------
texto_desenhar_stringz:
    push rdx
    push rsi
    xor rdx, rdx
.conta:
    cmp byte [rsi + rdx], 0
    je .ok
    inc rdx
    jmp .conta
.ok:
    call texto_desenhar_string
    pop rsi
    pop rdx
    ret
