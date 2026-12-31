; ============================================================
; MailOS - Interface gráfica
; Cursor do mouse (estilo clássico Windows 95)
; ============================================================

CURSOR_LARGURA equ 12
CURSOR_ALTURA  equ 19
CURSOR_BYTESPP equ 4         ; salvamos/restauramos em 32bpp

; Posição atual do cursor (topo-esquerda do sprite)
cursor_x: dd 0
cursor_y: dd 0
cursor_visivel: db 0
cursor_fundo_salvo: db 0

; Buffer para salvar fundo sob o cursor (12*19*4 bytes = 912 bytes)
cursor_fundo: times (CURSOR_LARGURA * CURSOR_ALTURA * 4) db 0

; Mapa do cursor: 0=transparente, 1=branco, 2=preto
cursor_mapa:
    db 2,0,0,0,0,0,0,0,0,0,0,0
    db 2,2,0,0,0,0,0,0,0,0,0,0
    db 2,1,2,0,0,0,0,0,0,0,0,0
    db 2,1,1,2,0,0,0,0,0,0,0,0
    db 2,1,1,1,2,0,0,0,0,0,0,0
    db 2,1,1,1,1,2,0,0,0,0,0,0
    db 2,1,1,1,1,1,2,0,0,0,0,0
    db 2,1,1,1,1,1,1,2,0,0,0,0
    db 2,1,1,1,1,1,1,1,2,0,0,0
    db 2,1,1,1,1,1,1,1,1,2,0,0
    db 2,1,1,1,1,1,1,1,1,1,2,0
    db 2,1,1,1,1,1,1,2,2,2,2,2
    db 2,1,1,1,2,1,1,2,0,0,0,0
    db 2,1,1,2,0,2,1,1,2,0,0,0
    db 2,1,2,0,0,2,1,1,2,0,0,0
    db 2,2,0,0,0,0,2,1,1,2,0,0
    db 2,0,0,0,0,0,2,1,1,2,0,0
    db 0,0,0,0,0,0,0,2,1,2,0,0
    db 0,0,0,0,0,0,0,2,2,0,0,0

; ------------------------------------------------------------
; cursor_salvar_fundo
; Salva pixels sob o cursor na posição (cursor_x,cursor_y)
; ------------------------------------------------------------
cursor_salvar_fundo:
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

    mov r10d, [cursor_y]
    xor r9d, r9d                ; dy
.linha:
    cmp r9d, CURSOR_ALTURA
    jae .fim
    xor r8d, r8d                ; dx
.coluna:
    cmp r8d, CURSOR_LARGURA
    jae .prox_linha

    mov eax, [cursor_x]
    add eax, r8d
    mov ebx, r10d
    add ebx, r9d

    ; verifica limites
    cmp eax, [fb_info + 12]
    jae .fora
    cmp ebx, [fb_info + 16]
    jae .fora

    push r8
    push r9
    call desenho_ler_pixel
    pop r9
    pop r8
    jmp .guardar

.fora:
    mov eax, COR_FUNDO_INTERFACE

.guardar:
    ; offset = (dy*CURSOR_LARGURA + dx) * 4
    mov edi, r9d
    imul edi, CURSOR_LARGURA
    add edi, r8d
    shl edi, 2
    lea rsi, [cursor_fundo]
    mov [rsi + rdi], eax

    inc r8d
    jmp .coluna

.prox_linha:
    inc r9d
    jmp .linha

.fim:
    mov byte [cursor_fundo_salvo], 1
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
; cursor_restaurar_fundo
; Restaura pixels salvos
; ------------------------------------------------------------
cursor_restaurar_fundo:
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

    cmp byte [cursor_fundo_salvo], 0
    je .fim

    mov r10d, [cursor_y]
    xor r9d, r9d
.linha:
    cmp r9d, CURSOR_ALTURA
    jae .fim
    xor r8d, r8d
.coluna:
    cmp r8d, CURSOR_LARGURA
    jae .prox_linha

    mov eax, [cursor_x]
    add eax, r8d
    mov ebx, r10d
    add ebx, r9d

    cmp eax, [fb_info + 12]
    jae .skip
    cmp ebx, [fb_info + 16]
    jae .skip

    ; ler cor salva
    mov edi, r9d
    imul edi, CURSOR_LARGURA
    add edi, r8d
    shl edi, 2
    lea rsi, [cursor_fundo]
    mov edi, [rsi + rdi]        ; cor

    push r8
    push r9
    call desenho_colocar_pixel
    pop r9
    pop r8

.skip:
    inc r8d
    jmp .coluna
.prox_linha:
    inc r9d
    jmp .linha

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
; cursor_desenhar
; Desenha o cursor na posição atual
; ------------------------------------------------------------
cursor_desenhar:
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

    mov r10d, [cursor_y]
    xor r9d, r9d
.linha:
    cmp r9d, CURSOR_ALTURA
    jae .fim
    xor r8d, r8d
.coluna:
    cmp r8d, CURSOR_LARGURA
    jae .prox_linha

    ; tipo do pixel do mapa
    mov edi, r9d
    imul edi, CURSOR_LARGURA
    add edi, r8d
    lea rsi, [cursor_mapa]
    movzx eax, byte [rsi + rdi]
    cmp al, 0
    je .skip                    ; transparente

    cmp al, 1
    jne .preto
    mov edi, 0x00FFFFFF
    jmp .desenha
.preto:
    mov edi, 0x00000000

.desenha:
    mov eax, [cursor_x]
    add eax, r8d
    mov ebx, r10d
    add ebx, r9d

    cmp eax, [fb_info + 12]
    jae .skip
    cmp ebx, [fb_info + 16]
    jae .skip

    push r8
    push r9
    call desenho_colocar_pixel
    pop r9
    pop r8

.skip:
    inc r8d
    jmp .coluna
.prox_linha:
    inc r9d
    jmp .linha

.fim:
    mov byte [cursor_visivel], 1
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
; cursor_atualizar_posicao
; Entrada: EAX=x, EBX=y (novas coordenadas)
; Restaura fundo antigo, salva novo, desenha
; ------------------------------------------------------------
cursor_atualizar_posicao:
    push rax
    push rbx

    ; se posição igual e já visível, nada
    cmp byte [cursor_visivel], 0
    je .mover
    cmp eax, [cursor_x]
    jne .mover
    cmp ebx, [cursor_y]
    jne .mover
    pop rbx
    pop rax
    ret

.mover:
    ; restaurar fundo na posição antiga
    cmp byte [cursor_visivel], 0
    je .sem_restaurar
    call cursor_restaurar_fundo
.sem_restaurar:
    pop rbx
    pop rax
    mov [cursor_x], eax
    mov [cursor_y], ebx
    call cursor_salvar_fundo
    call cursor_desenhar
    ret

; ------------------------------------------------------------
; cursor_mostrar
; Mostra cursor na posição atual (mouse_x/mouse_y)
; ------------------------------------------------------------
cursor_mostrar:
    push rax
    push rbx
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov [cursor_x], eax
    mov [cursor_y], ebx
    call cursor_salvar_fundo
    call cursor_desenhar
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; cursor_ocultar
; Restaura fundo e marca invisível
; ------------------------------------------------------------
cursor_ocultar:
    cmp byte [cursor_visivel], 0
    je .fim
    call cursor_restaurar_fundo
    mov byte [cursor_visivel], 0
.fim:
    ret
