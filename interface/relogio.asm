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

; Tooltip de data (hover no relógio)
relogio_tooltip_visivel: db 0
relogio_tooltip_hover:   db 0
relogio_tooltip_contador: dd 0
RELOGIO_TOOLTIP_DELAY    equ 60
relogio_tooltip_x: dd 0
relogio_tooltip_y: dd 0
relogio_tooltip_w: dd 0
relogio_tooltip_h: dd 0

relogio_data_dia:    db 0
relogio_data_mes:    db 0
relogio_data_ano:    dw 0
relogio_data_texto:  times 40 db 0

relogio_nome_domingo:    db 'Domingo', 0
relogio_nome_segunda:    db 'Segunda-feira', 0
relogio_nome_terca:      db 'Terca-feira', 0
relogio_nome_quarta:     db 'Quarta-feira', 0
relogio_nome_quinta:     db 'Quinta-feira', 0
relogio_nome_sexta:      db 'Sexta-feira', 0
relogio_nome_sabado:     db 'Sabado', 0

relogio_nome_janeiro:    db 'janeiro', 0
relogio_nome_fevereiro:  db 'fevereiro', 0
relogio_nome_marco:      db 'marco', 0
relogio_nome_abril:      db 'abril', 0
relogio_nome_maio:       db 'maio', 0
relogio_nome_junho:      db 'junho', 0
relogio_nome_julho:      db 'julho', 0
relogio_nome_agosto:     db 'agosto', 0
relogio_nome_setembro:   db 'setembro', 0
relogio_nome_outubro:    db 'outubro', 0
relogio_nome_novembro:   db 'novembro', 0
relogio_nome_dezembro:   db 'dezembro', 0

relogio_tabela_meses:
    dq relogio_nome_janeiro
    dq relogio_nome_fevereiro
    dq relogio_nome_marco
    dq relogio_nome_abril
    dq relogio_nome_maio
    dq relogio_nome_junho
    dq relogio_nome_julho
    dq relogio_nome_agosto
    dq relogio_nome_setembro
    dq relogio_nome_outubro
    dq relogio_nome_novembro
    dq relogio_nome_dezembro

relogio_tabela_dias:
    dq relogio_nome_domingo
    dq relogio_nome_segunda
    dq relogio_nome_terca
    dq relogio_nome_quarta
    dq relogio_nome_quinta
    dq relogio_nome_sexta
    dq relogio_nome_sabado

relogio_tabela_sakamoto: db 0,3,2,5,0,3,5,1,4,6,2,4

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
; relogio_ler_data
; Saída:
;   AL = dia (1-31)
;   AH = mês (1-12)
;   BX = ano (ex: 2027)
; ------------------------------------------------------------
relogio_ler_data:
    push rcx
    push rdx
    push r8
    push r9
    push r10

    ; Ler status B
    mov al, 0x0B
    call relogio_cmos_ler
    mov r8b, al          ; status B

    ; Dia
    mov al, 0x07
    call relogio_cmos_ler
    mov r9b, al
    ; Mês
    mov al, 0x08
    call relogio_cmos_ler
    mov r10b, al
    ; Ano (00-99)
    mov al, 0x09
    call relogio_cmos_ler
    mov dl, al
    ; Século
    mov al, 0x32
    call relogio_cmos_ler
    mov dh, al

    ; Converter dia
    mov al, r9b
    test r8b, 0x04
    jnz .dia_bin
    call relogio_bcd_para_bin
.dia_bin:
    mov r9b, al

    ; Converter mês
    mov al, r10b
    test r8b, 0x04
    jnz .mes_bin
    call relogio_bcd_para_bin
.mes_bin:
    mov r10b, al

    ; Converter ano
    mov al, dl
    test r8b, 0x04
    jnz .ano_bin
    call relogio_bcd_para_bin
.ano_bin:
    movzx ecx, al        ; ano 0-99

    ; Converter século
    mov al, dh
    cmp al, 0
    je .sem_seculo
    test r8b, 0x04
    jnz .sec_bin
    call relogio_bcd_para_bin
.sec_bin:
    movzx eax, al
    imul eax, 100
    add eax, ecx
    mov ecx, eax
    jmp .ano_ok

.sem_seculo:
    add ecx, 2000

.ano_ok:
    movzx eax, r10b
    mov ah, al           ; mes
    mov al, r9b          ; dia
    mov bx, cx           ; ano

    pop r10
    pop r9
    pop r8
    pop rdx
    pop rcx
    ret

; ------------------------------------------------------------
; relogio_dia_semana
; Entrada: AL=dia, AH=mes, BX=ano
; Saída: EAX = 0=Sunday..6=Saturday
; ------------------------------------------------------------
relogio_dia_semana:
    push rbx
    push rcx
    push rdx
    push rsi
    push r8
    push r9
    push r10
    push r11

    movzx r8d, al        ; dia
    movzx ecx, ah        ; mes
    mov r9d, ecx
    movzx r10d, bx       ; ano

    cmp r9d, 3
    jae .ano_ok
    dec r10d
.ano_ok:
    lea r11, [rel relogio_tabela_sakamoto]
    mov ecx, r9d
    dec ecx
    movzx eax, byte [r11 + rcx]
    mov r11d, eax        ; t[m-1]

    ; y/4
    mov eax, r10d
    xor edx, edx
    mov ecx, 4
    div ecx
    mov esi, eax

    ; y/100
    mov eax, r10d
    xor edx, edx
    mov ecx, 100
    div ecx
    mov ebx, eax

    ; y/400
    mov eax, r10d
    xor edx, edx
    mov ecx, 400
    div ecx

    add eax, r10d
    add eax, esi
    sub eax, ebx
    add eax, r11d
    add eax, r8d

    xor edx, edx
    mov ecx, 7
    div ecx
    mov eax, edx

    pop r11
    pop r10
    pop r9
    pop r8
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; relogio_formatar_data
; Formata data em "Friday, January 01, 2027"
; Entrada: AL=dia, AH=mes, BX=ano
; ------------------------------------------------------------
relogio_formatar_data:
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

    movzx r8d, al        ; dia
    movzx ecx, ah        ; mes
    mov r9d, ecx
    movzx r10d, bx       ; ano

    ; dia da semana
    mov al, r8b
    movzx ecx, r9b
    mov ah, cl
    mov bx, r10w
    call relogio_dia_semana
    mov r11d, eax        ; 0..6

    lea rdi, [rel relogio_data_texto]
    xor ecx, ecx         ; pos

    ; weekday
    lea rsi, [rel relogio_tabela_dias]
    mov rsi, [rsi + r11*8]
.copia_semana:
    mov al, [rsi]
    cmp al, 0
    je .semana_fim
    mov [rdi + rcx], al
    inc rcx
    inc rsi
    jmp .copia_semana
.semana_fim:
    mov byte [rdi + rcx], ','
    inc rcx
    mov byte [rdi + rcx], ' '
    inc rcx

    ; day 2 digits
    mov eax, r8d
    xor edx, edx
    mov ebx, 10
    div ebx
    add al, '0'
    add dl, '0'
    mov [rdi + rcx], al
    inc rcx
    mov [rdi + rcx], dl
    inc rcx

    ; " de "
    mov byte [rdi + rcx], ' '
    inc rcx
    mov byte [rdi + rcx], 'd'
    inc rcx
    mov byte [rdi + rcx], 'e'
    inc rcx
    mov byte [rdi + rcx], ' '
    inc rcx

    ; month
    lea rsi, [rel relogio_tabela_meses]
    mov eax, r9d
    dec eax
    mov rsi, [rsi + rax*8]
.copia_mes:
    mov al, [rsi]
    cmp al, 0
    je .mes_fim
    mov [rdi + rcx], al
    inc rcx
    inc rsi
    jmp .copia_mes
.mes_fim:
    ; " de "
    mov byte [rdi + rcx], ' '
    inc rcx
    mov byte [rdi + rcx], 'd'
    inc rcx
    mov byte [rdi + rcx], 'e'
    inc rcx
    mov byte [rdi + rcx], ' '
    inc rcx

    ; year 4 digits
    mov eax, r10d
    xor edx, edx
    mov ebx, 1000
    div ebx              ; eax=milhares, edx=resto
    add al, '0'
    mov [rdi + rcx], al
    inc rcx
    mov eax, edx
    xor edx, edx
    mov ebx, 100
    div ebx              ; eax=centenas
    add al, '0'
    mov [rdi + rcx], al
    inc rcx
    mov eax, edx
    xor edx, edx
    mov ebx, 10
    div ebx              ; eax=dezenas, edx=unidades
    add al, '0'
    add dl, '0'
    mov [rdi + rcx], al
    inc rcx
    mov [rdi + rcx], dl
    inc rcx

    mov byte [rdi + rcx], 0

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
    mov byte [relogio_tooltip_visivel], 0
    mov byte [relogio_tooltip_hover], 0
    mov dword [relogio_tooltip_contador], 0
    mov byte [relogio_data_dia], 0
    mov byte [relogio_data_mes], 0
    mov word [relogio_data_ano], 0
    mov byte [relogio_data_texto], 0
    ret

; ------------------------------------------------------------
; relogio_mouse_sobre
; Saída: AL=1 se mouse está sobre o relógio
; ------------------------------------------------------------
relogio_mouse_sobre:
    push rbx
    push rcx
    push rdx
    push r8
    push r9

    call relogio_obter_posicao
    mov r8d, eax    ; x
    mov r9d, ebx    ; y

    mov eax, [mouse_x]
    mov ebx, [mouse_y]

    cmp eax, r8d
    jb .nao
    mov ecx, r8d
    add ecx, RELOGIO_LARGURA
    cmp eax, ecx
    jae .nao

    cmp ebx, r9d
    jb .nao
    mov ecx, r9d
    add ecx, RELOGIO_ALTURA
    cmp ebx, ecx
    jae .nao

    mov al, 1
    jmp .fim
.nao:
    xor al, al
.fim:
    pop r9
    pop r8
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; relogio_tooltip_medir_texto
; Saída: EAX = largura em pixels do relogio_data_texto
; ------------------------------------------------------------
relogio_tooltip_medir_texto:
    push rbx
    push rcx
    push rsi
    lea rsi, [rel relogio_data_texto]
    xor ecx, ecx
.loop:
    mov al, [rsi + rcx]
    cmp al, 0
    je .fim
    inc ecx
    jmp .loop
.fim:
    mov eax, ecx
    mov ebx, FONTE_LARGURA
    mul ebx
    pop rsi
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; relogio_tooltip_desenhar
; Desenha tooltip acima do relógio (sem janela).
; ------------------------------------------------------------
relogio_tooltip_desenhar:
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

    call relogio_obter_posicao
    mov r8d, eax     ; clock x
    mov r9d, ebx     ; clock y

    call relogio_tooltip_medir_texto
    mov r10d, eax    ; largura texto
    add r10d, 12     ; padding horizontal total
    mov r11d, FONTE_ALTURA
    add r11d, 8      ; padding vertical total

    ; x centralizado no relógio
    mov eax, r8d
    add eax, RELOGIO_LARGURA / 2
    mov ebx, r10d
    shr ebx, 1
    sub eax, ebx
    mov r12d, eax    ; tooltip x

    ; clamp x
    cmp r12d, 2
    jge .x_ok1
    mov r12d, 2
.x_ok1:
    mov eax, [fb_info + 12]
    sub eax, r10d
    sub eax, 2
    cmp r12d, eax
    jle .x_ok2
    mov r12d, eax
.x_ok2:

    ; y acima do relógio
    mov r13d, r9d
    sub r13d, r11d
    sub r13d, 4
    cmp r13d, 2
    jge .y_ok
    mov r13d, 2
.y_ok:

    ; salvar área da tooltip
    mov [relogio_tooltip_x], r12d
    mov [relogio_tooltip_y], r13d
    mov [relogio_tooltip_w], r10d
    mov [relogio_tooltip_h], r11d

    ; fundo branco
    mov edi, 0x00FFFFFF
    mov eax, r13d
    mov ebx, r11d
    mov ecx, r10d
    mov edx, r12d
    call barra_tarefas_preencher_retangulo

    ; borda cinza escura (1px)
    ; topo
    mov edi, 0x00808080
    mov eax, r13d
    mov ebx, 1
    mov ecx, r10d
    mov edx, r12d
    call barra_tarefas_preencher_retangulo
    ; baixo
    mov edi, 0x00808080
    mov eax, r13d
    add eax, r11d
    dec eax
    mov ebx, 1
    mov ecx, r10d
    mov edx, r12d
    call barra_tarefas_preencher_retangulo
    ; esquerda
    mov edi, 0x00808080
    mov eax, r13d
    mov ebx, r11d
    mov ecx, 1
    mov edx, r12d
    call barra_tarefas_preencher_retangulo
    ; direita
    mov edi, 0x00808080
    mov eax, r13d
    mov ebx, r11d
    mov ecx, 1
    mov edx, r12d
    add edx, r10d
    dec edx
    call barra_tarefas_preencher_retangulo

    ; texto centralizado
    call relogio_tooltip_medir_texto
    mov ebx, r10d
    sub ebx, eax
    shr ebx, 1
    add ebx, r12d            ; x texto
    mov eax, r13d
    add eax, 4               ; y texto
    mov r9d, eax
    mov r8d, ebx

    lea rsi, [rel relogio_data_texto]
    xor ecx, ecx
.loop_txt:
    mov al, [rsi + rcx]
    cmp al, 0
    je .fim
    push rcx
    push rsi
    mov edi, r8d
    mov esi, r9d
    mov ebx, 0x00000000
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_char
    add r8d, eax
    pop rsi
    pop rcx
    inc ecx
    jmp .loop_txt

.fim:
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

; ------------------------------------------------------------
; relogio_tooltip_esconder
; Esconde tooltip e restaura área (sem deixar rastro)
; ------------------------------------------------------------
relogio_tooltip_esconder:
    push rax
    push rbx
    cmp byte [relogio_tooltip_visivel], 0
    je .fim
    mov byte [relogio_tooltip_visivel], 0
    call cursor_ocultar
    call desktop_redesenhar_rapido
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
.fim:
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; relogio_tooltip_redesenhar_se_visivel
; Redesenha tooltip se estiver visível (para compor com redraws do desktop).
; ------------------------------------------------------------
relogio_tooltip_redesenhar_se_visivel:
    push rax
    push rbx
    cmp byte [relogio_tooltip_visivel], 0
    je .fim
    call relogio_mouse_sobre
    cmp al, 1
    jne .fim
    call relogio_tooltip_desenhar
.fim:
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; relogio_tooltip_atualizar
; Mostra/oculta tooltip de data ao passar mouse sobre relógio.
; Chamar no loop principal.
; ------------------------------------------------------------
relogio_tooltip_atualizar:
    push rax
    push rbx
    push rcx
    push rdx

    call relogio_mouse_sobre
    cmp al, 1
    jne .fora

    ; mouse sobre o relógio
    mov byte [relogio_tooltip_hover], 1

    ; ler data e detectar mudança
    call relogio_ler_data          ; AL=dia AH=mes BX=ano
    cmp al, [relogio_data_dia]
    jne .data_mudou
    cmp ah, [relogio_data_mes]
    jne .data_mudou
    cmp bx, [relogio_data_ano]
    jne .data_mudou
    jmp .data_ok
.data_mudou:
    mov [relogio_data_dia], al
    mov [relogio_data_mes], ah
    mov [relogio_data_ano], bx
    call relogio_formatar_data
    cmp byte [relogio_tooltip_visivel], 1
    jne .data_ok
    ; data mudou enquanto tooltip visível: redesenhar
    call cursor_ocultar
    call relogio_tooltip_desenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    jmp .fim
.data_ok:
    cmp byte [relogio_tooltip_visivel], 1
    jne .mostrar_se_pronto
    ; visível e data igual: redesenha apenas se mouse mudou (recupera de sobreposição)
    cmp byte [mouse_alterado], 0
    je .fim
    call cursor_ocultar
    call relogio_tooltip_desenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    jmp .fim

.mostrar_se_pronto:
    ; atraso antes de mostrar
    inc dword [relogio_tooltip_contador]
    cmp dword [relogio_tooltip_contador], RELOGIO_TOOLTIP_DELAY
    jb .fim

    ; mostrar
    mov byte [relogio_tooltip_visivel], 1
    call cursor_ocultar
    call relogio_tooltip_desenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    jmp .fim

.fora:
    mov byte [relogio_tooltip_hover], 0
    mov dword [relogio_tooltip_contador], 0
    cmp byte [relogio_tooltip_visivel], 0
    je .fim
    mov byte [relogio_tooltip_visivel], 0
    call cursor_ocultar
    ; limpar área da tooltip (desktop_redesenhar_rapido não limpa fundo)
    mov edi, COR_FUNDO_INTERFACE
    mov eax, [relogio_tooltip_y]
    mov ebx, [relogio_tooltip_h]
    mov ecx, [relogio_tooltip_w]
    mov edx, [relogio_tooltip_x]
    call barra_tarefas_preencher_retangulo
    call desktop_redesenhar_rapido
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao

.fim:
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret
