; ============================================================
; MailOS - Terminal em janela (GUI)
; Reutiliza terminal/core.asm (mesma lógica/comandos do terminal texto)
; ============================================================

TERMINAL_COLS equ 60
TERMINAL_ROWS equ 16
TERMINAL_MAX_LINHAS equ 200
TERMINAL_CHAR_W equ 8
TERMINAL_CHAR_H equ 16

terminal_janela_idx: dd 0xFFFFFFFF
terminal_janela_ativo: db 0
terminal_cursor_x: db 0
terminal_cursor_y: db 0
terminal_pad0: db 0
terminal_scroll_top: dd 0
terminal_total_linhas: dd 0
terminal_input_len: dd 0
terminal_linha_atual: dd 0

; buffer de texto (linhas fixas)
terminal_buffer: times (TERMINAL_MAX_LINHAS * TERMINAL_COLS) db ' '
terminal_linha_len: times TERMINAL_MAX_LINHAS db 0

; ------------------------------------------------------------
; Backend I/O para o core do terminal (janela GUI)
; ------------------------------------------------------------
terminal_io_escrever_texto:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    mov rsi, rbx
    mov rdx, rcx
.loop:
    cmp rdx, 0
    je .fim
    mov bl, [rsi]
    call terminal_io_escrever_caractere
    inc rsi
    dec rdx
    jmp .loop
.fim:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

terminal_io_escrever_caractere:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9

    mov al, bl
    cmp al, 10
    je .nova_linha
    cmp al, 13
    je .fim
    cmp al, 8
    je .backspace

    ; char normal
    mov r8d, [terminal_linha_atual]
    movzx ecx, byte [terminal_cursor_x]
    cmp ecx, TERMINAL_COLS
    jae .fim
    ; offset = linha_atual * COLS + x
    mov eax, r8d
    mov edx, TERMINAL_COLS
    mul edx
    add eax, ecx
    lea rdi, [rel terminal_buffer]
    mov [rdi + rax], bl
    inc byte [terminal_cursor_x]
    ; atualiza len
    movzx eax, byte [terminal_cursor_x]
    lea rdi, [rel terminal_linha_len]
    cmp al, [rdi + r8]
    jbe .fim
    mov [rdi + r8], al
    jmp .fim

.backspace:
    cmp byte [terminal_cursor_x], 0
    je .fim
    dec byte [terminal_cursor_x]
    mov r8d, [terminal_linha_atual]
    movzx ecx, byte [terminal_cursor_x]
    mov eax, r8d
    mov edx, TERMINAL_COLS
    mul edx
    add eax, ecx
    lea rdi, [rel terminal_buffer]
    mov byte [rdi + rax], ' '
    ; ajustar len se era o último
    lea rdi, [rel terminal_linha_len]
    movzx eax, byte [terminal_cursor_x]
    cmp al, [rdi + r8]
    jae .set_len
    jmp .fim
.set_len:
    mov [rdi + r8], al
    jmp .fim

.nova_linha:
    ; avança linha
    mov eax, [terminal_linha_atual]
    inc eax
    mov [terminal_linha_atual], eax
    mov byte [terminal_cursor_x], 0
    ; total linhas
    mov ecx, [terminal_total_linhas]
    mov edx, eax
    inc edx
    cmp edx, ecx
    jbe .chk_scroll
    mov [terminal_total_linhas], edx
.chk_scroll:
    cmp eax, TERMINAL_MAX_LINHAS - 1
    jb .ajusta_scroll
    ; scroll simples: descarta topo (mover buffer)
    call terminal_scroll_buffer_up
    mov eax, TERMINAL_MAX_LINHAS - 1
    mov [terminal_linha_atual], eax
.ajusta_scroll:
    call terminal_ajustar_scroll

.fim:
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

terminal_scroll_buffer_up:
    push rax
    push rcx
    push rsi
    push rdi
    ; move linhas 1..N-1 para 0..N-2
    lea rdi, [rel terminal_buffer]
    lea rsi, [rel terminal_buffer + TERMINAL_COLS]
    mov ecx, (TERMINAL_MAX_LINHAS - 1) * TERMINAL_COLS
    rep movsb
    ; limpa última linha
    lea rdi, [rel terminal_buffer + (TERMINAL_MAX_LINHAS - 1) * TERMINAL_COLS]
    mov ecx, TERMINAL_COLS
    mov al, ' '
    rep stosb
    ; move lens
    lea rdi, [rel terminal_linha_len]
    lea rsi, [rel terminal_linha_len + 1]
    mov ecx, TERMINAL_MAX_LINHAS - 1
    rep movsb
    lea rdi, [rel terminal_linha_len + TERMINAL_MAX_LINHAS - 1]
    mov byte [rdi], 0
    ; ajusta total
    mov eax, [terminal_total_linhas]
    cmp eax, 0
    je .done
    dec eax
    mov [terminal_total_linhas], eax
.done:
    pop rdi
    pop rsi
    pop rcx
    pop rax
    ret

terminal_ajustar_scroll:
    push rax
    push rbx
    mov eax, [terminal_linha_atual]
    mov ebx, [terminal_scroll_top]
    ; se cursor abaixo da janela
    mov ecx, ebx
    add ecx, TERMINAL_ROWS
    cmp eax, ecx
    jb .check_up
    sub eax, TERMINAL_ROWS
    inc eax
    mov [terminal_scroll_top], eax
    jmp .fim
.check_up:
    cmp eax, ebx
    jae .fim
    mov [terminal_scroll_top], eax
.fim:
    pop rbx
    pop rax
    ret

terminal_io_ler_tecla:
    ; não usado no modo janela (entrada por eventos)
    xor al, al
    ret

terminal_io_executar_interface:
    ; não deve existir no terminal em janela
    ret

terminal_io_executar_instalador:
    ; Na interface gráfica, abrir instalador em janela
    call app_instalador_abrir
    ret

terminal_io_desligar:
    mov rax, SYS_DESLIGAR
    int 0x80
    ret

terminal_io_reiniciar:
    mov rax, SYS_REINICIAR
    int 0x80
    ret

terminal_io_obter_origem_boot:
    mov rax, SYS_OBTER_ORIGEM_BOOT
    int 0x80
    ret


; Incluir core compartilhado (sem comando mailos na janela)
%define TERMINAL_JANELA 1
%include "terminal/core.asm"

; ------------------------------------------------------------
; terminal_janela_abrir_ou_focar
; ------------------------------------------------------------
terminal_janela_abrir_ou_focar:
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

    ; se já existe, restaura (se minimizada) ou traz para frente
    cmp dword [terminal_janela_idx], 0xFFFFFFFF
    je .criar
    mov eax, [terminal_janela_idx]
    call janela_ptr
    cmp dword [rsi + J_OFF_ATIVA], 0
    je .criar
    mov eax, [terminal_janela_idx]
    call janela_ptr
    cmp dword [rsi + J_OFF_MINIMIZADA], 0
    je .term_ja_visivel
    mov eax, [terminal_janela_idx]
    call janela_restaurar
    jmp .term_redesenha_existente
.term_ja_visivel:
    mov eax, [terminal_janela_idx]
    call janela_trazer_para_frente
.term_redesenha_existente:
    call cursor_ocultar
    call desktop_redesenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    jmp .fim

.criar:
    ; inicializar estado do console
    call terminal_janela_reset_estado
    call terminal_inicializar
    call terminal_imprimir_prompt

    ; criar janela
    mov eax, JANELA_TIPO_TERMINAL
    mov ebx, 110
    mov ecx, 70
    mov edx, 520
    mov r8d, 320
    call janela_criar
    cmp eax, 0xFFFFFFFF
    je .fim
    mov [terminal_janela_idx], eax
    mov byte [terminal_janela_ativo], 1

    call cursor_ocultar
    call desktop_redesenhar_rapido
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao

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

terminal_janela_reset_estado:
    push rax
    push rcx
    push rdi
    mov byte [terminal_cursor_x], 0
    mov byte [terminal_cursor_y], 0
    mov dword [terminal_scroll_top], 0
    mov dword [terminal_total_linhas], 1
    mov dword [terminal_input_len], 0
    mov dword [terminal_linha_atual], 0
    mov byte [terminal_janela_ativo], 0
    ; limpa buffer
    lea rdi, [rel terminal_buffer]
    mov rcx, TERMINAL_MAX_LINHAS * TERMINAL_COLS
    mov al, ' '
    rep stosb
    lea rdi, [rel terminal_linha_len]
    mov rcx, TERMINAL_MAX_LINHAS
    xor al, al
    rep stosb
    pop rdi
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; terminal_janela_esta_aberta
; Saída: AL=1 se aberta
; ------------------------------------------------------------
terminal_janela_esta_aberta:
    push rsi
    mov al, 0
    cmp dword [terminal_janela_idx], 0xFFFFFFFF
    je .fim
    mov eax, [terminal_janela_idx]
    call janela_ptr
    cmp dword [rsi + J_OFF_ATIVA], 0
    jne .sim
    mov dword [terminal_janela_idx], 0xFFFFFFFF
    mov byte [terminal_janela_ativo], 0
    xor al, al
    jmp .fim
.sim:
    mov al, 1
.fim:
    pop rsi
    ret

; ------------------------------------------------------------
; terminal_janela_desenhar_conteudo
; Entrada: EAX = idx janela
; ------------------------------------------------------------
terminal_janela_desenhar_conteudo:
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

    mov r12d, eax
    call janela_ptr
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov r11d, [rsi + J_OFF_ALTURA]

    ; area interna preta
    mov edi, 0x00000000
    mov eax, r9d
    add eax, JANELA_TITULO_ALTURA + 4
    mov ebx, r11d
    sub ebx, JANELA_TITULO_ALTURA + 8
    mov ecx, r10d
    sub ecx, 8
    mov edx, r8d
    add edx, 4
    call barra_tarefas_preencher_retangulo

    ; desenhar linhas visíveis
    mov r13d, 0          ; linha visual
.linha:
    cmp r13d, TERMINAL_ROWS
    jae .cursor
    mov eax, [terminal_scroll_top]
    add eax, r13d
    mov r14d, eax        ; índice da linha no buffer
    cmp r14d, TERMINAL_MAX_LINHAS
    jae .next_linha

    ; desenhar chars da linha
    mov r15d, 0          ; coluna
.col:
    cmp r15d, TERMINAL_COLS
    jae .next_linha
    ; char = buffer[r14*COLS + r15]
    mov eax, r14d
    mov edx, TERMINAL_COLS
    mul edx
    add eax, r15d
    lea rsi, [rel terminal_buffer]
    movzx eax, byte [rsi + rax]
    cmp al, ' '
    je .skip_char
    ; desenhar
    push rax
    ; x = janela_x + 8 + col*8
    mov edi, r8d
    add edi, 8
    mov eax, r15d
    shl eax, 3
    add edi, eax
    ; y = janela_y + titulo + 8 + linha*16
    mov eax, r13d
    shl eax, 4
    add eax, r9d
    add eax, JANELA_TITULO_ALTURA + 8
    mov esi, eax
    pop rax
    mov ebx, 0x00C0C0C0  ; cinza claro (texto terminal)
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    push r8
    push r9
    push r10
    push r11
    push r12
    push r13
    push r14
    push r15
    call texto_desenhar_char
    pop r15
    pop r14
    pop r13
    pop r12
    pop r11
    pop r10
    pop r9
    pop r8
.skip_char:
    inc r15d
    jmp .col
.next_linha:
    inc r13d
    jmp .linha

.cursor:
    ; desenhar cursor se visível
    mov eax, [terminal_linha_atual]
    mov ebx, [terminal_scroll_top]
    cmp eax, ebx
    jb .fim
    sub eax, ebx
    cmp eax, TERMINAL_ROWS
    jae .fim
    ; cursor visual em (cursor_x, eax)
    mov r13d, eax
    movzx r14d, byte [terminal_cursor_x]
    cmp r14d, TERMINAL_COLS
    jb .cursor_ok
    mov r14d, TERMINAL_COLS - 1
.cursor_ok:
    ; x
    mov edx, r8d
    add edx, 8
    mov eax, r14d
    shl eax, 3
    add edx, eax
    ; y
    mov eax, r13d
    shl eax, 4
    add eax, r9d
    add eax, JANELA_TITULO_ALTURA + 8
    add eax, 14          ; base do cursor
    mov edi, 0x00C0C0C0
    mov ebx, 2
    mov ecx, 8
    call barra_tarefas_preencher_retangulo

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

; ------------------------------------------------------------
; terminal_janela_desenhar_cursor
; ------------------------------------------------------------
terminal_janela_desenhar_cursor:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9

    cmp dword [terminal_janela_idx], 0xFFFFFFFF
    je .fim
    mov eax, [terminal_janela_idx]
    call janela_ptr
    cmp dword [rsi + J_OFF_ATIVA], 0
    je .fim
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]

    mov eax, [terminal_linha_atual]
    sub eax, [terminal_scroll_top]
    cmp eax, TERMINAL_ROWS
    jae .fim
    mov ecx, eax
    movzx edx, byte [terminal_cursor_x]
    cmp edx, TERMINAL_COLS
    jb .xok
    mov edx, TERMINAL_COLS - 1
.xok:
    ; x
    mov eax, edx
    shl eax, 3
    add eax, r8d
    add eax, 8
    mov edx, eax
    ; y
    mov eax, ecx
    shl eax, 4
    add eax, r9d
    add eax, JANELA_TITULO_ALTURA + 8 + 14
    mov edi, 0x00C0C0C0
    mov ebx, 2
    mov ecx, 8
    call barra_tarefas_preencher_retangulo
.fim:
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
; terminal_janela_apagar_cursor
; ------------------------------------------------------------
terminal_janela_apagar_cursor:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9

    cmp dword [terminal_janela_idx], 0xFFFFFFFF
    je .fim
    mov eax, [terminal_janela_idx]
    call janela_ptr
    cmp dword [rsi + J_OFF_ATIVA], 0
    je .fim
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]

    mov eax, [terminal_linha_atual]
    sub eax, [terminal_scroll_top]
    cmp eax, TERMINAL_ROWS
    jae .fim
    mov ecx, eax
    movzx edx, byte [terminal_cursor_x]
    cmp edx, TERMINAL_COLS
    jb .xok
    mov edx, TERMINAL_COLS - 1
.xok:
    mov eax, edx
    shl eax, 3
    add eax, r8d
    add eax, 8
    mov edx, eax
    mov eax, ecx
    shl eax, 4
    add eax, r9d
    add eax, JANELA_TITULO_ALTURA + 8 + 14
    mov edi, 0x00000000
    mov ebx, 2
    mov ecx, 8
    call barra_tarefas_preencher_retangulo
.fim:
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
; terminal_janela_processar_tecla
; Entrada: AL = tecla ASCII
; ------------------------------------------------------------
terminal_janela_processar_tecla:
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

    cmp byte [terminal_janela_ativo], 0
    je .fim

    cmp al, 10
    je .enter
    cmp al, 13
    je .enter
    cmp al, 8
    je .backspace
    ; ignorar caracteres de controle/outros
    cmp al, 32
    jb .fim

    ; caractere normal (incremental, sem redraw total)
    mov ecx, [terminal_input_len]
    cmp ecx, TAMANHO_BUFFER_ENTRADA - 1
    jae .fim
    lea rdi, [rel buffer_entrada]
    mov [rdi + rcx], al
    inc ecx
    mov [terminal_input_len], ecx

    ; desenhar char diretamente
    call cursor_ocultar
    call terminal_janela_apagar_cursor
    ; pegar posição atual antes de avançar
    movzx r10d, byte [terminal_cursor_x]
    mov r11d, [terminal_linha_atual]
    mov bl, al
    push rax
    call terminal_io_escrever_caractere
    pop rax
    ; desenhar glyph na tela
    mov eax, [terminal_janela_idx]
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    ; x = win_x + 8 + r10d*8
    mov edi, r8d
    add edi, 8
    mov eax, r10d
    shl eax, 3
    add edi, eax
    ; y = win_y + titulo + 8 + (linha_atual-scroll_top)*16
    mov eax, r11d
    sub eax, [terminal_scroll_top]
    shl eax, 4
    add eax, r9d
    add eax, JANELA_TITULO_ALTURA + 8
    mov esi, eax
    ; char salvo em bl anteriormente? recupera do buffer
    mov ecx, [terminal_input_len]
    dec ecx
    lea rdx, [rel buffer_entrada]
    movzx eax, byte [rdx + rcx]
    mov ebx, 0x00C0C0C0
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_char
    ; redesenhar cursor
    mov eax, [terminal_janela_idx]
    call terminal_janela_desenhar_cursor
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    jmp .fim

.backspace:
    mov ecx, [terminal_input_len]
    cmp ecx, 0
    je .fim
    dec ecx
    mov [terminal_input_len], ecx
    call cursor_ocultar
    ; apagar cursor atual
    call terminal_janela_apagar_cursor
    mov bl, 8
    call terminal_io_escrever_caractere
    ; apagar char na tela
    movzx r10d, byte [terminal_cursor_x]
    mov r11d, [terminal_linha_atual]
    mov eax, [terminal_janela_idx]
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov edi, r8d
    add edi, 8
    mov eax, r10d
    shl eax, 3
    add edi, eax
    mov eax, r11d
    sub eax, [terminal_scroll_top]
    shl eax, 4
    add eax, r9d
    add eax, JANELA_TITULO_ALTURA + 8
    ; limpar célula 8x16
    mov edx, edi        ; x
    mov edi, 0x00000000
    mov ebx, 16
    mov ecx, 8
    call barra_tarefas_preencher_retangulo
    ; cursor novo
    mov eax, [terminal_janela_idx]
    call terminal_janela_desenhar_cursor
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    jmp .fim

.enter:
    ; terminar string
    mov ecx, [terminal_input_len]
    lea rdi, [rel buffer_entrada]
    mov byte [rdi + rcx], 0
    mov bl, 10
    call terminal_io_escrever_caractere
    mov dword [terminal_input_len], 0
    cmp ecx, 0
    je .prompt
    call terminal_processar_linha
.prompt:
    call terminal_imprimir_prompt
    mov dword [terminal_input_len], 0
    ; redraw sem limpar fundo inteiro (evita piscar)
    call cursor_ocultar
    call desktop_redesenhar_rapido
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao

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
; terminal_janela_hit_titulo
; Entrada: EAX=x mouse, EBX=y mouse, ECX=idx
; Saída: AL=1 se no título (área arrastável)
; ------------------------------------------------------------
terminal_janela_hit_titulo:
    push rbx
    push rcx
    push rdx
    push rsi
    push r8
    push r9
    push r10
    push r11
    mov r8d, eax
    mov r9d, ebx
    mov eax, ecx
    call janela_ptr
    mov r10d, [rsi + J_OFF_X]
    mov r11d, [rsi + J_OFF_Y]
    ; titulo: x+2 .. x+w-60, y+2 .. y+2+20
    mov eax, r10d
    add eax, 2
    cmp r8d, eax
    jb .nao
    mov eax, r10d
    add eax, [rsi + J_OFF_LARGURA]
    sub eax, 60
    cmp r8d, eax
    jae .nao
    mov eax, r11d
    add eax, 2
    cmp r9d, eax
    jb .nao
    add eax, JANELA_TITULO_ALTURA
    cmp r9d, eax
    jae .nao
    mov al, 1
    jmp .fim
.nao:
    xor al, al
.fim:
    pop r11
    pop r10
    pop r9
    pop r8
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

terminal_janela_hit_close:
    push rbx
    push rcx
    push rdx
    push rsi
    push r8
    push r9
    push r10
    push r11
    mov r8d, eax
    mov r9d, ebx
    mov eax, ecx
    call janela_ptr
    mov r10d, [rsi + J_OFF_X]
    mov r11d, [rsi + J_OFF_Y]
    mov edx, [rsi + J_OFF_LARGURA]
    ; close: x+w-20, y+4, 16x14
    mov eax, r10d
    add eax, edx
    sub eax, 20
    cmp r8d, eax
    jb .nao
    add eax, 16
    cmp r8d, eax
    jae .nao
    mov eax, r11d
    add eax, 4
    cmp r9d, eax
    jb .nao
    add eax, 14
    cmp r9d, eax
    jae .nao
    mov al, 1
    jmp .fim
.nao:
    xor al, al
.fim:
    pop r11
    pop r10
    pop r9
    pop r8
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

terminal_janela_hit_minimizar:
    push rbx
    push rcx
    push rdx
    push rsi
    push r8
    push r9
    push r10
    push r11
    mov r8d, eax
    mov r9d, ebx
    mov eax, ecx
    call janela_ptr
    mov r10d, [rsi + J_OFF_X]
    mov r11d, [rsi + J_OFF_Y]
    mov edx, [rsi + J_OFF_LARGURA]
    ; min: x+w-56, y+4, 16x14
    mov eax, r10d
    add eax, edx
    sub eax, 56
    cmp r8d, eax
    jb .nao
    add eax, 16
    cmp r8d, eax
    jae .nao
    mov eax, r11d
    add eax, 4
    cmp r9d, eax
    jb .nao
    add eax, 14
    cmp r9d, eax
    jae .nao
    mov al, 1
    jmp .fim
.nao:
    xor al, al
.fim:
    pop r11
    pop r10
    pop r9
    pop r8
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

terminal_janela_hit_maximizar:
    push rbx
    push rcx
    push rdx
    push rsi
    push r8
    push r9
    push r10
    push r11
    mov r8d, eax
    mov r9d, ebx
    mov eax, ecx
    call janela_ptr
    mov r10d, [rsi + J_OFF_X]
    mov r11d, [rsi + J_OFF_Y]
    mov edx, [rsi + J_OFF_LARGURA]
    ; max: x+w-38, y+4, 16x14
    mov eax, r10d
    add eax, edx
    sub eax, 38
    cmp r8d, eax
    jb .nao
    add eax, 16
    cmp r8d, eax
    jae .nao
    mov eax, r11d
    add eax, 4
    cmp r9d, eax
    jb .nao
    add eax, 14
    cmp r9d, eax
    jae .nao
    mov al, 1
    jmp .fim
.nao:
    xor al, al
.fim:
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
; terminal_janela_processar_mouse
; Saída: AL=1 consumiu/redraw, AH=acao (0 nada, 2 fechar, 3 minimizar)
; ------------------------------------------------------------
terminal_janela_processar_mouse:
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

    xor r15d, r15d
    mov byte [terminal_janela_acao_tmp], 0

    cmp dword [terminal_janela_idx], 0xFFFFFFFF
    je .fim
    mov eax, [terminal_janela_idx]
    call janela_ptr
    cmp dword [rsi + J_OFF_ATIVA], 0
    je .fim
    cmp dword [rsi + J_OFF_MINIMIZADA], 0
    jne .fim
    mov r12d, [terminal_janela_idx]

    mov al, [mouse_botoes]
    and al, 1
    mov r13b, al

    cmp r13b, 1
    je .down
    jmp .up

.down:
    ; se arrastando, mover contorno
    cmp byte [janela_arrastando], 1
    jne .down_novo
    mov eax, r12d
    call janela_ptr
    mov eax, [mouse_x]
    sub eax, [rsi + J_OFF_DRAG_DX]
    mov ebx, [mouse_y]
    sub ebx, [rsi + J_OFF_DRAG_DY]
    cmp eax, 0
    jge .dx1
    xor eax, eax
.dx1:
    cmp ebx, 0
    jge .dy1
    xor ebx, ebx
.dy1:
    ; limitar
    mov ecx, [fb_info + 8]
    sub ecx, 40
    cmp eax, ecx
    jle .dx2
    mov eax, ecx
.dx2:
    mov ecx, [fb_info + 16]
    sub ecx, BARRA_TAREFAS_ALTURA
    sub ecx, [janela_drag_h]
    cmp ebx, ecx
    jle .dy2
    mov ebx, ecx
.dy2:
    cmp ebx, 0
    jge .dy2b
    xor ebx, ebx
.dy2b:
    cmp eax, [janela_drag_outline_x]
    jne .move_outline
    cmp ebx, [janela_drag_outline_y]
    jne .move_outline
    mov r15d, 1
    jmp .fim
.move_outline:
    call cursor_ocultar
    mov eax, [janela_drag_outline_x]
    mov ebx, [janela_drag_outline_y]
    mov ecx, [janela_drag_w]
    mov edx, [janela_drag_h]
    call janela_outline_restaurar
    mov eax, [mouse_x]
    mov r8d, eax
    mov eax, r12d
    call janela_ptr
    sub r8d, [rsi + J_OFF_DRAG_DX]
    mov r9d, [mouse_y]
    sub r9d, [rsi + J_OFF_DRAG_DY]
    cmp r8d, 0
    jge .mx1
    xor r8d, r8d
.mx1:
    cmp r9d, 0
    jge .my1
    xor r9d, r9d
.my1:
    mov ecx, [fb_info + 16]
    sub ecx, BARRA_TAREFAS_ALTURA
    sub ecx, [janela_drag_h]
    cmp r9d, ecx
    jle .my2
    mov r9d, ecx
.my2:
    cmp r9d, 0
    jge .my3
    xor r9d, r9d
.my3:
    mov [janela_drag_outline_x], r8d
    mov [janela_drag_outline_y], r9d
    mov eax, r8d
    mov ebx, r9d
    mov ecx, [janela_drag_w]
    mov edx, [janela_drag_h]
    call janela_outline_capturar
    mov eax, [janela_drag_outline_x]
    mov ebx, [janela_drag_outline_y]
    mov ecx, [janela_drag_w]
    mov edx, [janela_drag_h]
    call janela_outline_desenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    mov r15d, 1
    jmp .fim

.down_novo:
    ; fechar?
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    call terminal_janela_hit_close
    cmp al, 1
    jne .chk_min
    mov byte [terminal_janela_acao_tmp], 2
    mov r15d, 1
    jmp .fim

.chk_min:
    ; minimizar?
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    call terminal_janela_hit_minimizar
    cmp al, 1
    jne .chk_max
    mov eax, r12d
    call janela_minimizar
    call cursor_ocultar
    call desktop_redesenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    mov byte [terminal_janela_acao_tmp], 0
    mov r15d, 1
    jmp .fim

.chk_max:
    ; maximizar/restaurar?
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    call terminal_janela_hit_maximizar
    cmp al, 1
    jne .chk_title
    mov eax, r12d
    call janela_toggle_maximizar
    call cursor_ocultar
    call desktop_redesenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    mov byte [terminal_janela_acao_tmp], 0
    mov r15d, 1
    jmp .fim

.chk_title:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    call terminal_janela_hit_titulo
    cmp al, 1
    jne .chk_dentro

    ; duplo clique no título => maximizar/restaurar
    mov eax, r12d
    call janela_titulo_duplo_clique
    cmp al, 1
    jne .titulo_sem_dblclick
    mov eax, r12d
    call janela_toggle_maximizar
    mov eax, r12d
    call janela_trazer_para_frente
    call cursor_ocultar
    call desktop_redesenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    mov r15d, 1
    jmp .fim

.titulo_sem_dblclick:
    ; se maximizada, não arrastar (apenas foco/esperar duplo clique)
    mov eax, r12d
    call janela_ptr
    cmp dword [rsi + J_OFF_MAXIMIZADA], 0
    jne .title_focus_only
    ; iniciar arrasto por contorno (primeiro clique)
    mov eax, r12d
    call janela_ptr
    mov eax, [mouse_x]
    sub eax, [rsi + J_OFF_X]
    mov [rsi + J_OFF_DRAG_DX], eax
    mov eax, [mouse_y]
    sub eax, [rsi + J_OFF_Y]
    mov [rsi + J_OFF_DRAG_DY], eax
    mov eax, [rsi + J_OFF_X]
    mov [janela_drag_outline_x], eax
    mov eax, [rsi + J_OFF_Y]
    mov [janela_drag_outline_y], eax
    mov eax, [rsi + J_OFF_LARGURA]
    mov [janela_drag_w], eax
    mov eax, [rsi + J_OFF_ALTURA]
    mov [janela_drag_h], eax
    mov [janela_drag_idx], r12d
    ; se menu iniciar aberto, fechar antes de iniciar arrasto
    cmp byte [menu_iniciar_aberto], 0
    je .sem_menu_drag
    mov byte [iniciar_botao_estado], 0
    call menu_iniciar_fechar
.sem_menu_drag:
    mov byte [janela_drag_ativo], 1
    mov byte [janela_arrastando], 1
    call cursor_ocultar
    mov eax, [janela_drag_outline_x]
    mov ebx, [janela_drag_outline_y]
    mov ecx, [janela_drag_w]
    mov edx, [janela_drag_h]
    call janela_outline_capturar
    mov eax, [janela_drag_outline_x]
    mov ebx, [janela_drag_outline_y]
    mov ecx, [janela_drag_w]
    mov edx, [janela_drag_h]
    call janela_outline_desenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    mov eax, r12d
    call janela_trazer_para_frente
    mov r15d, 1
    jmp .fim

.title_focus_only:
    ; maximizada: não mover; só foca se necessário (evita flicker)
    cmp [janela_foco], r12d
    je .title_focus_only_done
    mov eax, r12d
    call janela_trazer_para_frente
    call cursor_ocultar
    call desktop_redesenhar_rapido
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
.title_focus_only_done:
    mov r15d, 1
    jmp .fim

.chk_dentro:
    ; clicar dentro da janela => foco
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov r11d, [rsi + J_OFF_ALTURA]
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    cmp eax, r8d
    jb .fim
    mov ecx, r8d
    add ecx, r10d
    cmp eax, ecx
    jae .fim
    cmp ebx, r9d
    jb .fim
    mov ecx, r9d
    add ecx, r11d
    cmp ebx, ecx
    jae .fim
    mov eax, r12d
    cmp eax, [janela_foco]
    je .ja_foco
    call janela_trazer_para_frente
    call cursor_ocultar
    call desktop_redesenhar_rapido
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    mov r15d, 1
    jmp .fim
.ja_foco:
    mov r15d, 1
    jmp .fim

.up:
    cmp byte [janela_arrastando], 1
    jne .fim
    ; finalizar arrasto
    mov byte [janela_arrastando], 0
    cmp byte [janela_drag_ativo], 0
    je .up_sem_outline
    call cursor_ocultar
    mov eax, [janela_drag_outline_x]
    mov ebx, [janela_drag_outline_y]
    mov ecx, [janela_drag_w]
    mov edx, [janela_drag_h]
    call janela_outline_restaurar
.up_sem_outline:
    mov eax, r12d
    call janela_ptr
    mov eax, [janela_drag_outline_x]
    mov [rsi + J_OFF_X], eax
    mov eax, [janela_drag_outline_y]
    mov [rsi + J_OFF_Y], eax
    mov byte [janela_drag_ativo], 0
    mov dword [janela_drag_idx], 0xFFFFFFFF
    call cursor_ocultar
    call desktop_redesenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    mov r15d, 1

.fim:
    mov eax, r15d
    mov ah, [terminal_janela_acao_tmp]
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

terminal_janela_acao_tmp: db 0

terminal_janela_fechar:
    push rax
    push rbx
    cmp dword [terminal_janela_idx], 0xFFFFFFFF
    je .fim
    mov eax, [terminal_janela_idx]
    call janela_ptr
    cmp dword [rsi + J_OFF_ATIVA], 0
    je .limpa
    mov eax, [terminal_janela_idx]
    call janela_fechar
.limpa:
    mov dword [terminal_janela_idx], 0xFFFFFFFF
    mov byte [terminal_janela_ativo], 0
    mov dword [terminal_input_len], 0
    call cursor_ocultar
    call desktop_redesenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
.fim:
    pop rbx
    pop rax
    ret
