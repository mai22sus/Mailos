; ============================================================
; MailOS - Interface gráfica
; Barra de tarefas (estilo Windows 95)
; ============================================================

BARRA_TAREFAS_ALTURA equ 40

; Cores (RGB 0x00RRGGBB)
COR_BARRA_FUNDO        equ 0x00C0C0C0 ; cinza claro (192,192,192)
COR_BARRA_BRANCO       equ 0x00FFFFFF ; branco (borda superior)
COR_BARRA_CINZA_ESCURO equ 0x00808080 ; cinza escuro (128,128,128)
COR_BARRA_PRETO        equ 0x00000000 ; preto

; ------------------------------------------------------------
; barra_tarefas_desenhar
; Desenha a barra de tarefas na parte inferior da tela.
; Usa dimensões reais do framebuffer (fb_info).
; Apenas a barra (sem botões/textos/ícones).
; ------------------------------------------------------------
barra_tarefas_desenhar:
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

    mov eax, [fb_info + 16]      ; altura
    cmp eax, BARRA_TAREFAS_ALTURA
    jbe .fim
    sub eax, BARRA_TAREFAS_ALTURA
    mov r10d, eax                ; y_inicio
    mov r11d, [fb_info + 12]     ; largura

    ; Fundo cinza claro
    mov edi, COR_BARRA_FUNDO
    mov eax, r10d                ; y
    mov ebx, BARRA_TAREFAS_ALTURA ; altura
    mov ecx, r11d                ; largura
    xor edx, edx                 ; x = 0
    call barra_tarefas_preencher_retangulo_raw

    ; Borda superior branca (linha 1px no topo da barra)
    mov edi, COR_BARRA_BRANCO
    mov eax, r10d
    mov ebx, 1
    mov ecx, r11d
    xor edx, edx
    call barra_tarefas_preencher_retangulo_raw

    ; Detalhe inferior cinza escuro (penúltima linha)
    mov edi, COR_BARRA_CINZA_ESCURO
    mov eax, r10d
    add eax, BARRA_TAREFAS_ALTURA - 2
    mov ebx, 1
    mov ecx, r11d
    xor edx, edx
    call barra_tarefas_preencher_retangulo_raw

    ; Detalhe inferior preto (última linha)
    mov edi, COR_BARRA_PRETO
    mov eax, r10d
    add eax, BARRA_TAREFAS_ALTURA - 1
    mov ebx, 1
    mov ecx, r11d
    xor edx, edx
    call barra_tarefas_preencher_retangulo_raw

    ; Botões de programas/janelas abertas (região intermediária)
    call barra_tarefas_desenhar_botoes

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
; barra_tarefas_preencher_retangulo
; Versão padrão: NÃO desenha sobre a barra de tarefas (janelas ficam atrás).
; Entrada:
;   EDX = x
;   EAX = y
;   ECX = largura
;   EBX = altura
;   EDI = cor 0x00RRGGBB
; ------------------------------------------------------------
barra_tarefas_preencher_retangulo:
    push r14
    push r15
    mov r14d, [fb_info + 16]
    sub r14d, BARRA_TAREFAS_ALTURA      ; topo da barra
    cmp eax, r14d
    jge .btpr_fora
    lea r15d, [eax + ebx]               ; y + altura
    cmp r15d, r14d
    jle .btpr_ok
    mov ebx, r14d
    sub ebx, eax                        ; corta altura para não invadir barra
    jle .btpr_fora
.btpr_ok:
    pop r15
    pop r14
    jmp barra_tarefas_preencher_retangulo_raw
.btpr_fora:
    pop r15
    pop r14
    ret

; ------------------------------------------------------------
; barra_tarefas_preencher_retangulo_raw
; Sem recorte da barra (usado para desenhar a própria barra/botão iniciar).
; Entrada igual.
; ------------------------------------------------------------
barra_tarefas_preencher_retangulo_raw:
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

    ; salvar args
    mov r8d, edx                 ; x
    mov r9d, eax                 ; y
    mov r10d, ecx                ; largura
    mov r11d, ebx                ; altura
    mov eax, edi
    call desenho_converter_cor
    mov r12d, eax                ; pixel convertido

    mov r13d, [fb_info + 8]      ; pitch
    movzx eax, byte [fb_info + 20]
    mov esi, eax                 ; bpp

    xor ebx, ebx                 ; dy = 0
.linha:
    cmp ebx, r11d
    jae .fim

    mov eax, r9d
    add eax, ebx                 ; y atual
    cmp eax, [fb_info + 16]
    jae .proxima_linha

    ; offset = y * pitch
    mov edi, eax
    imul rdi, r13

    ; offset += x * bytespp
    mov eax, r8d
    cmp esi, 24
    je .b24_off
    ; 32bpp
    shl rax, 2
    add rdi, rax
    jmp .off_ok
.b24_off:
    lea rax, [rax + rax*2]
    add rdi, rax
.off_ok:
    mov rax, [fb_info + 0]
    add rdi, rax                 ; destino

    ; desenhar largura pixels
    xor ecx, ecx                 ; dx
    cmp esi, 24
    je .linha_24

.linha_32:
    cmp ecx, r10d
    jae .proxima_linha
    mov eax, r8d
    add eax, ecx
    cmp eax, [fb_info + 12]
    jae .proxima_linha
    mov eax, r12d
    mov [rdi], eax
    add rdi, 4
    inc ecx
    jmp .linha_32

.linha_24:
    cmp ecx, r10d
    jae .proxima_linha
    mov eax, r8d
    add eax, ecx
    cmp eax, [fb_info + 12]
    jae .proxima_linha
    mov eax, r12d
    mov [rdi], al
    mov [rdi+1], ah
    shr eax, 16
    mov [rdi+2], al
    add rdi, 3
    inc ecx
    jmp .linha_24

.proxima_linha:
    inc ebx
    jmp .linha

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
