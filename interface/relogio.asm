; ============================================================
; MailOS - Interface gráfica
; Relógio digital da barra de tarefas (RTC CMOS)
; ============================================================

RELOGIO_LARGURA     equ 56
RELOGIO_ALTURA      equ 26
RELOGIO_MARGEM_DIR  equ 4

; Cores do relógio (estilo Win95)
RELOGIO_COR_FUNDO       equ 0x00C0C0C0 ; cinza (mesmo da barra)
RELOGIO_COR_TEXTO       equ 0x00000000 ; preto
RELOGIO_COR_BORDA_ESCURA equ 0x00808080 ; cinza escuro (topo/esquerda - inset)
RELOGIO_COR_BORDA_CLARA  equ 0x00FFFFFF ; branco (baixo/direita - inset)

relogio_ultima_hora:   db 0xFF
relogio_ultimo_minuto: db 0xFF
relogio_texto:         db '00:00', 0

; ------------------------------------------------------------
; relogio_cmos_ler
; Entrada: AL = índice CMOS
; Saída: AL = valor lido
; ------------------------------------------------------------
relogio_cmos_ler:
    push rdx
    mov dx, 0x70
    out dx, al
    mov dx, 0x71
    in al, dx
    pop rdx
    ret

; ------------------------------------------------------------
; relogio_bcd_para_bin
; Entrada: AL = valor BCD
; Saída: AL = valor binário
; ------------------------------------------------------------
relogio_bcd_para_bin:
    push rbx
    push rcx
    mov bl, al
    and bl, 0x0F        ; unidades
    shr al, 4           ; dezenas
    xor ah, ah
    mov cl, 10
    mul cl              ; AX = dezenas * 10
    add al, bl
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; relogio_ler_hora_minuto
; Saída:
;   AH = hora (0-23)
;   AL = minuto (0-59)
; ------------------------------------------------------------
relogio_ler_hora_minuto:
    push rbx
    push rcx
    push rdx
    push r8
    push r9
    push r10

    ; Duas leituras para consistência (sem espera infinita de UIP)
    mov r10d, 0
.ler_novamente:
    mov al, 0x00
    call relogio_cmos_ler
    mov r8b, al                 ; seg1
    mov al, 0x02
    call relogio_cmos_ler
    mov r9b, al                 ; min1
    mov al, 0x04
    call relogio_cmos_ler
    mov dl, al                  ; hora1

    mov al, 0x00
    call relogio_cmos_ler
    cmp al, r8b
    jne .tentar_consistencia
    mov al, 0x02
    call relogio_cmos_ler
    cmp al, r9b
    jne .tentar_consistencia
    mov al, 0x04
    call relogio_cmos_ler
    cmp al, dl
    je .consistente

.tentar_consistencia:
    inc r10d
    cmp r10d, 3
    jb .ler_novamente
    ; fallback: usa última leitura
    mov al, 0x02
    call relogio_cmos_ler
    mov r9b, al
    mov al, 0x04
    call relogio_cmos_ler
    mov dl, al

.consistente:
    mov bl, r9b                 ; minuto
    mov bh, dl                  ; hora

    ; Ler status B
    mov al, 0x0B
    call relogio_cmos_ler
    mov cl, al                  ; status B

    ; Converter minuto
    mov al, bl
    test cl, 0x04               ; bit 2 = binário?
    jnz .min_bin
    call relogio_bcd_para_bin
.min_bin:
    mov bl, al                  ; minuto binário

    ; Converter hora
    mov al, bh
    test cl, 0x02               ; bit 1 = 24h?
    jnz .hora_24
    ; modo 12h: bit 7 = PM
    mov ch, al
    and ch, 0x80                ; PM flag
    and al, 0x7F
    test cl, 0x04
    jnz .hora12_bin
    call relogio_bcd_para_bin
.hora12_bin:
    cmp al, 12
    jne .hora12_nao12
    xor al, al                  ; 12 -> 0
.hora12_nao12:
    cmp ch, 0
    je .hora_pronta
    cmp al, 12
    jae .hora_pronta
    add al, 12                  ; PM
    jmp .hora_pronta

.hora_24:
    test cl, 0x04
    jnz .hora_pronta            ; já binário
    call relogio_bcd_para_bin

.hora_pronta:
    mov bh, al                  ; hora final
    mov ah, bh
    mov al, bl

    pop r10
    pop r9
    pop r8
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; relogio_formatar
; Formata hora/minuto em "HH:MM"
; Entrada:
;   AH = hora
;   AL = minuto
; ------------------------------------------------------------
relogio_formatar:
    push rax
    push rbx
    push rcx

    mov bl, al                  ; minuto
    mov bh, ah                  ; hora

    ; Hora
    movzx ax, bh
    mov cl, 10
    div cl                      ; AL = dezenas, AH = resto
    add al, '0'
    add ah, '0'
    mov [relogio_texto + 0], al
    mov [relogio_texto + 1], ah

    mov byte [relogio_texto + 2], ':'

    ; Minuto
    movzx ax, bl
    mov cl, 10
    div cl
    add al, '0'
    add ah, '0'
    mov [relogio_texto + 3], al
    mov [relogio_texto + 4], ah
    mov byte [relogio_texto + 5], 0

    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; relogio_obter_posicao
; Saída:
;   EAX = x do relógio
;   EBX = y do relógio
; ------------------------------------------------------------
relogio_obter_posicao:
    ; x = largura - margem - largura_relogio
    mov eax, [fb_info + 12]
    sub eax, RELOGIO_MARGEM_DIR
    sub eax, RELOGIO_LARGURA

    ; y = altura_tela - altura_barra + ((altura_barra - altura_relogio)/2)
    mov ebx, [fb_info + 16]
    sub ebx, BARRA_TAREFAS_ALTURA
    mov ecx, BARRA_TAREFAS_ALTURA
    sub ecx, RELOGIO_ALTURA
    shr ecx, 1
    add ebx, ecx
    ret

; ------------------------------------------------------------
; relogio_desenhar_painel
; Desenha o retângulo inset (rebaixado) do relógio
; Entrada:
;   EDI = x
;   ESI = y
; ------------------------------------------------------------
relogio_desenhar_painel:
    push rax
    push rbx
    push rcx
    push rdx
    push rdi
    push rsi
    push r8
    push r9
    push r10
    push r11

    mov r8d, edi                 ; x
    mov r9d, esi                 ; y

    xor r11d, r11d               ; dy
.linha:
    cmp r11d, RELOGIO_ALTURA
    jae .fim
    xor r10d, r10d               ; dx
.col:
    cmp r10d, RELOGIO_LARGURA
    jae .prox_linha

    ; cor padrão = fundo
    mov edi, RELOGIO_COR_FUNDO

    ; borda superior escura
    cmp r11d, 0
    jne .nao_topo
    mov edi, RELOGIO_COR_BORDA_ESCURA
    jmp .desenha
.nao_topo:
    ; borda inferior clara
    cmp r11d, RELOGIO_ALTURA - 1
    jne .nao_base
    mov edi, RELOGIO_COR_BORDA_CLARA
    jmp .desenha
.nao_base:
    ; borda esquerda escura
    cmp r10d, 0
    jne .nao_esq
    mov edi, RELOGIO_COR_BORDA_ESCURA
    jmp .desenha
.nao_esq:
    ; borda direita clara
    cmp r10d, RELOGIO_LARGURA - 1
    jne .desenha
    mov edi, RELOGIO_COR_BORDA_CLARA

.desenha:
    mov eax, r8d
    add eax, r10d
    mov ebx, r9d
    add ebx, r11d
    call desenho_colocar_pixel

    inc r10d
    jmp .col

.prox_linha:
    inc r11d
    jmp .linha

.fim:
    pop r11
    pop r10
    pop r9
    pop r8
    pop rsi
    pop rdi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; relogio_desenhar
; Desenha o painel e a hora atual (HH:MM) centralizada.
; ------------------------------------------------------------
relogio_desenhar:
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

    cmp byte [fb_info + 27], 0
    je .fim

    call relogio_obter_posicao
    mov r8d, eax                 ; x painel
    mov r9d, ebx                 ; y painel

    ; Desenhar painel
    mov edi, r8d
    mov esi, r9d
    call relogio_desenhar_painel

    ; Centralização fixa para "HH:MM" (largura aproximada 32px)
    mov r11d, r8d
    add r11d, 12                 ; x texto
    mov eax, RELOGIO_ALTURA
    sub eax, FONTE_ALTURA
    shr eax, 1
    add eax, r9d
    mov r10d, eax                ; y texto

    ; Desenhar "HH:MM" caractere por caractere (sem texto_desenhar_string)
    mov al, [relogio_texto + 0]
    mov edi, r11d
    mov esi, r10d
    mov ebx, RELOGIO_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_char
    add r11d, eax

    mov al, [relogio_texto + 1]
    mov edi, r11d
    mov esi, r10d
    mov ebx, RELOGIO_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_char
    add r11d, eax

    mov al, [relogio_texto + 2]
    mov edi, r11d
    mov esi, r10d
    mov ebx, RELOGIO_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_char
    add r11d, eax

    mov al, [relogio_texto + 3]
    mov edi, r11d
    mov esi, r10d
    mov ebx, RELOGIO_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_char
    add r11d, eax

    mov al, [relogio_texto + 4]
    mov edi, r11d
    mov esi, r10d
    mov ebx, RELOGIO_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_char

.fim:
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

; ------------------------------------------------------------
; relogio_atualizar
; Lê RTC e redesenha somente se minuto/hora mudou.
; Evita trilhas/corrupção: oculta cursor, redesenha área, restaura cursor.
; ------------------------------------------------------------
relogio_atualizar:
    push rax
    push rbx
    push rcx

    call relogio_ler_hora_minuto  ; AH=hora, AL=minuto
    mov bh, ah
    mov bl, al

    cmp bh, [relogio_ultima_hora]
    jne .mudou
    cmp bl, [relogio_ultimo_minuto]
    jne .mudou
    jmp .fim

.mudou:
    mov [relogio_ultima_hora], bh
    mov [relogio_ultimo_minuto], bl

    ; Formatar texto
    mov ah, bh
    mov al, bl
    call relogio_formatar

    ; Redesenhar sem corromper cursor
    call cursor_ocultar
    call relogio_desenhar
    ; Reexibir cursor na posição atual do mouse
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao

.fim:
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; relogio_inicializar
; Inicializa estado do relógio (desenho ocorre no loop principal).
; ------------------------------------------------------------
relogio_inicializar:
    mov byte [relogio_ultima_hora], 0xFF
    mov byte [relogio_ultimo_minuto], 0xFF
    mov byte [relogio_texto + 0], '0'
    mov byte [relogio_texto + 1], '0'
    mov byte [relogio_texto + 2], ':'
    mov byte [relogio_texto + 3], '0'
    mov byte [relogio_texto + 4], '0'
    mov byte [relogio_texto + 5], 0
    ret
