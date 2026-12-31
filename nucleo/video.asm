; ============================================================
; Módulo de vídeo
; Suporta framebuffer linear (fornecido pelo bootloader) para
; texto e modo gráfico simples. Fallback para VGA texto 0xB8000.
; ============================================================

LARGURA_TEXTO_PADRAO equ 80
ALTURA_TEXTO_PADRAO  equ 25
ENDERECO_VIDEO_TEXTO equ 0xB8000
COR_PADRAO_VGA equ 0x07
cor_atributo_vga_atual: db 0x07
ENDERECO_FONTE_PADRAO equ 0x000FFA6E
fonte_endereco: dq ENDERECO_FONTE_PADRAO
fonte_salva: times 4096 db 0
fonte_salva_ok: db 0

cursor_linha:   db 0
cursor_coluna:  db 0
texto_colunas:  dd LARGURA_TEXTO_PADRAO
texto_linhas:   dd ALTURA_TEXTO_PADRAO
cor_texto_rgb:  dd 0x00FFFFFF
cor_fundo_rgb:  dd 0x00000000

fb_disponivel:  db 0
fb_ativo:       db 0
fb_endereco:    dq 0
fb_pitch:       dd 0
fb_largura:     dd 0
fb_altura:      dd 0
fb_bpp:         db 0
fb_tipo:        db 0
fb_vermelho_pos:    db 0
fb_vermelho_tam:    db 0
fb_verde_pos:       db 0
fb_verde_tam:       db 0
fb_azul_pos:        db 0
fb_azul_tam:        db 0

; ------------------------------------------------------------
; video_inicializar
; Lê info de framebuffer do boot e limpa a tela (texto)
; ------------------------------------------------------------
video_inicializar:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi

    mov byte [cursor_linha], 0
    mov byte [cursor_coluna], 0
    mov dword [cor_texto_rgb], 0x00FFFFFF
    mov dword [cor_fundo_rgb], 0x00000000

    ; Ler info do boot (0x9000)
    mov rsi, ENDERECO_INFO_INICIALIZACAO

    ; fonte 8x16 (seg:off -> linear)
    movzx eax, word [rsi + 38]
    shl eax, 4
    movzx ebx, word [rsi + 40]
    add eax, ebx
    test eax, eax
    jnz .fonte_ptr_ok
    mov eax, ENDERECO_FONTE_PADRAO
.fonte_ptr_ok:
    mov [fonte_endereco], rax

    movzx eax, word [rsi + 10]
    and eax, 1
    mov [fb_disponivel], al
    mov byte [fb_ativo], 0
    cmp al, 0
    je .modo_texto_vga

    mov eax, [rsi + 12]
    mov [fb_endereco], rax
    mov eax, [rsi + 16]
    mov [fb_pitch], eax
    mov eax, [rsi + 20]
    mov [fb_largura], eax
    mov eax, [rsi + 24]
    mov [fb_altura], eax
    mov al, [rsi + 28]
    mov [fb_bpp], al
    mov al, [rsi + 29]
    mov [fb_tipo], al
    mov al, [rsi + 30]
    mov [fb_vermelho_pos], al
    mov al, [rsi + 31]
    mov [fb_vermelho_tam], al
    mov al, [rsi + 32]
    mov [fb_verde_pos], al
    mov al, [rsi + 33]
    mov [fb_verde_tam], al
    mov al, [rsi + 34]
    mov [fb_azul_pos], al
    mov al, [rsi + 35]
    mov [fb_azul_tam], al

    ; validar endereço
    cmp qword [fb_endereco], 0
    jne .fb_info_ok
    mov byte [fb_disponivel], 0
.fb_info_ok:

.modo_texto_vga:
    mov dword [texto_colunas], LARGURA_TEXTO_PADRAO
    mov dword [texto_linhas], ALTURA_TEXTO_PADRAO
    ; limpar VGA texto
    mov rdi, ENDERECO_VIDEO_TEXTO
    mov rcx, LARGURA_TEXTO_PADRAO * ALTURA_TEXTO_PADRAO
    mov ah, [cor_atributo_vga_atual]
    mov al, ' '
.limpar_vga:
    mov [rdi], ax
    add rdi, 2
    dec rcx
    jnz .limpar_vga
    call video_atualizar_cursor_hardware

.fim:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; video_preencher_tela_cor
; Entrada: EDI = cor RGB (0x00RRGGBB)
; ------------------------------------------------------------
video_preencher_tela_cor:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9

    cmp byte [fb_ativo], 0
    je .fim

    mov eax, edi
    call video_converter_cor
    mov r8d, eax                ; pixel convertido

    mov rdi, [fb_endereco]
    mov eax, [fb_altura]
    mov ecx, [fb_pitch]
    mul ecx                     ; EDX:EAX = bytes totais (aprox pitch*altura)
    ; usar pitch*altura (assumindo <4GB)
    mov eax, [fb_altura]
    mov edx, [fb_pitch]
    imul rax, rdx
    mov rcx, rax

    ; preencher por dwords (32bpp)
    cmp byte [fb_bpp], 32
    jne .bytes

    shr rcx, 2
    mov eax, r8d
    rep stosd
    jmp .fim

.bytes:
    ; fallback byte a byte (para 24bpp raro) - preenche simples
    mov eax, r8d
    ; para 24bpp, escreve 3 bytes
    mov rbx, rcx
    xor rcx, rcx
.loop24:
    cmp rcx, rbx
    jae .fim
    mov byte [rdi], al
    mov byte [rdi+1], ah
    shr eax, 16
    mov byte [rdi+2], al
    mov eax, r8d
    add rdi, 3
    add rcx, 3
    jmp .loop24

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
; video_converter_cor
; Entrada: EAX = 0x00RRGGBB
; Saída: EAX = valor de pixel conforme formato do framebuffer
; ------------------------------------------------------------
video_converter_cor:
    push rbx
    push rcx
    push rdx
    push rsi
    push r8
    push r9
    push r10

    mov r8d, eax            ; cor original
    ; extrair componentes
    mov eax, r8d
    shr eax, 16
    and eax, 0xFF           ; R
    mov r9d, eax
    mov eax, r8d
    shr eax, 8
    and eax, 0xFF           ; G
    mov r10d, eax
    mov eax, r8d
    and eax, 0xFF           ; B
    mov ebx, eax

    ; se formato desconhecido, assume 0x00RRGGBB
    cmp byte [fb_ativo], 0
    je .simples

    ; construir pixel (padrão BGR para 24/32bpp)
    cmp byte [fb_bpp], 24
    je .bgr_padrao
    cmp byte [fb_bpp], 32
    je .bgr_padrao

    xor edx, edx
    ; vermelho
    mov eax, r9d
    movzx ecx, byte [fb_vermelho_tam]
    call .escala_componente
    movzx ecx, byte [fb_vermelho_pos]
    shl eax, cl
    or edx, eax
    ; verde
    mov eax, r10d
    movzx ecx, byte [fb_verde_tam]
    call .escala_componente
    movzx ecx, byte [fb_verde_pos]
    shl eax, cl
    or edx, eax
    ; azul
    mov eax, ebx
    movzx ecx, byte [fb_azul_tam]
    call .escala_componente
    movzx ecx, byte [fb_azul_pos]
    shl eax, cl
    or edx, eax
    mov eax, edx
    jmp .fim

.bgr_padrao:
    ; 0x00RRGGBB -> bytes B,G,R
    mov eax, r9d
    shl eax, 16
    mov edx, r10d
    shl edx, 8
    or eax, edx
    or eax, ebx
    jmp .fim

.simples:
    mov eax, r8d
.fim:
    pop r10
    pop r9
    pop r8
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

.escala_componente:
    ; entrada: EAX=componente 0-255, ECX=tamanho bits
    ; saída: EAX=escalado
    cmp ecx, 0
    je .zero
    cmp ecx, 8
    je .ok8
    cmp ecx, 5
    je .s5
    cmp ecx, 6
    je .s6
    ; genérico: shift right (8 - size)
    push rdx
    mov edx, 8
    sub edx, ecx
    cmp edx, 0
    jle .sem_shift
    push rcx
    mov ecx, edx
    shr eax, cl
    pop rcx
.sem_shift:
    pop rdx
    jmp .mascara
.s5:
    shr eax, 3
    jmp .mascara
.s6:
    shr eax, 2
    jmp .mascara
.ok8:
    jmp .mascara
.zero:
    xor eax, eax
    ret
.mascara:
    push rcx
    mov edx, 1
    shl edx, cl
    dec edx
    and eax, edx
    pop rcx
    ret
; ------------------------------------------------------------
; video_colocar_pixel
; Entrada: EAX = x, EBX = y, EDI = cor RGB (0x00RRGGBB)
; ------------------------------------------------------------
video_colocar_pixel:
    push rax
    push rbx
    push rcx
    push rdx
    push rdi
    push r8

    cmp byte [fb_ativo], 0
    je .fim

    cmp eax, [fb_largura]
    jae .fim
    cmp ebx, [fb_altura]
    jae .fim

    mov r8d, eax            ; x
    mov eax, edi
    call video_converter_cor ; eax = pixel

    mov ecx, ebx            ; y
    mov edx, [fb_pitch]
    imul rcx, rdx
    ; r8d já contém x (zero-extendido)
    ; offset = y*pitch + x*bytespp
    mov edx, 4
    cmp byte [fb_bpp], 32
    je .bpp_ok
    cmp byte [fb_bpp], 24
    jne .bpp32
    mov edx, 3
    jmp .bpp_ok
.bpp32:
    mov edx, 4
.bpp_ok:
    imul r8, rdx
    add rcx, r8
    mov rdi, [fb_endereco]
    add rdi, rcx

    cmp edx, 4
    je .p32
    ; 24bpp
    mov [rdi], al
    shr eax, 8
    mov [rdi+1], al
    shr eax, 8
    mov [rdi+2], al
    jmp .fim
.p32:
    mov [rdi], eax

.fim:
    pop r8
    pop rdi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; video_desenhar_glyph_fb
; Entrada: AL = caractere, EBX = coluna texto, ECX = linha texto
; ------------------------------------------------------------
video_desenhar_glyph_fb:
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

    cmp byte [fb_ativo], 0
    je .fim

    movzx r8d, al           ; caractere
    mov r9d, ebx            ; coluna
    mov r10d, ecx           ; linha

    ; ponteiro glyph = fonte + char*16
    mov rsi, [fonte_endereco]
    mov eax, r8d
    shl eax, 4
    add rsi, rax

    ; posição pixel base
    mov r11d, r9d
    shl r11d, 3             ; x = col*8
    mov eax, r10d
    shl eax, 4              ; y = lin*16

    xor edx, edx            ; linha do glyph 0..15
.linha_glyph:
    cmp edx, 16
    jae .fim
    mov bl, [rsi + rdx]     ; bits
    mov ecx, 0              ; coluna do glyph 0..7
.col_glyph:
    cmp ecx, 8
    jae .prox_linha
    mov bh, bl
    push rcx
    mov cl, 7
    sub cl, byte [rsp]      ; (7 - col) but easier test bit 7 down
    pop rcx
    ; testar bit (7-ecx)
    mov al, bl
    push rcx
    mov cl, 7
    sub cl, byte [rsp]
    shr al, cl
    pop rcx
    and al, 1
    jz .fundo

    mov eax, r11d
    add eax, ecx            ; x
    push rdx
    mov ebx, r10d
    shl ebx, 4
    add ebx, edx            ; y
    mov edi, [cor_texto_rgb]
    call video_colocar_pixel
    pop rdx
    jmp .prox_col

.fundo:
    mov eax, r11d
    add eax, ecx
    push rdx
    mov ebx, r10d
    shl ebx, 4
    add ebx, edx
    mov edi, [cor_fundo_rgb]
    call video_colocar_pixel
    pop rdx

.prox_col:
    inc ecx
    jmp .col_glyph

.prox_linha:
    inc edx
    jmp .linha_glyph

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
; video_escrever_caractere
; Entrada: AL = caractere
; ------------------------------------------------------------
video_escrever_caractere:
    push rax
    push rbx
    push rcx
    push rdx
    push rdi

    cmp byte [fb_ativo], 0
    jne .fb

    ; --- modo texto VGA ---
    cmp al, 10
    je .vga_nova_linha
    cmp al, 13
    je .vga_retorno
    cmp al, 8
    je .vga_back

    movzx rdi, byte [cursor_linha]
    imul rdi, LARGURA_TEXTO_PADRAO
    movzx rbx, byte [cursor_coluna]
    add rdi, rbx
    shl rdi, 1
    add rdi, ENDERECO_VIDEO_TEXTO
    mov ah, [cor_atributo_vga_atual]
    mov [rdi], ax

    inc byte [cursor_coluna]
    cmp byte [cursor_coluna], LARGURA_TEXTO_PADRAO
    jb .vga_fim

.vga_nova_linha:
    mov byte [cursor_coluna], 0
    inc byte [cursor_linha]
    cmp byte [cursor_linha], ALTURA_TEXTO_PADRAO
    jb .vga_fim
    call video_rolar_tela
    jmp .vga_fim

.vga_retorno:
    mov byte [cursor_coluna], 0
    jmp .vga_fim

.vga_back:
    cmp byte [cursor_coluna], 0
    je .vga_fim
    dec byte [cursor_coluna]
    movzx rdi, byte [cursor_linha]
    imul rdi, LARGURA_TEXTO_PADRAO
    movzx rbx, byte [cursor_coluna]
    add rdi, rbx
    shl rdi, 1
    add rdi, ENDERECO_VIDEO_TEXTO
    mov ah, [cor_atributo_vga_atual]
    mov al, ' '
    mov [rdi], ax
    jmp .vga_fim

.vga_fim:
    call video_atualizar_cursor_hardware
    jmp .fim

.fb:
    cmp al, 10
    je .fb_nova_linha
    cmp al, 13
    je .fb_retorno
    cmp al, 8
    je .fb_back

    ; desenhar caractere
    movzx ebx, byte [cursor_coluna]
    movzx ecx, byte [cursor_linha]
    call video_desenhar_glyph_fb

    inc byte [cursor_coluna]
    mov eax, [texto_colunas]
    cmp byte [cursor_coluna], al
    jb .fim

.fb_nova_linha:
    mov byte [cursor_coluna], 0
    inc byte [cursor_linha]
    mov eax, [texto_linhas]
    cmp byte [cursor_linha], al
    jb .fim
    call video_rolar_tela
    jmp .fim

.fb_retorno:
    mov byte [cursor_coluna], 0
    jmp .fim

.fb_back:
    cmp byte [cursor_coluna], 0
    je .fim
    dec byte [cursor_coluna]
    mov al, ' '
    movzx ebx, byte [cursor_coluna]
    movzx ecx, byte [cursor_linha]
    call video_desenhar_glyph_fb
    jmp .fim

.fim:
    pop rdi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret
; ------------------------------------------------------------
; video_escrever_texto
; Entrada: RSI = ponteiro para string terminada em 0
; ------------------------------------------------------------
video_escrever_texto:
    push rax
    push rsi
.loop:
    lodsb
    cmp al, 0
    je .fim
    call video_escrever_caractere
    jmp .loop
.fim:
    pop rsi
    pop rax
    ret

; ------------------------------------------------------------
; video_escrever_texto_tamanho
; Entrada: RSI = ponteiro, RCX = tamanho
; ------------------------------------------------------------
video_escrever_texto_tamanho:
    push rax
    push rcx
    push rsi
.loop:
    cmp rcx, 0
    je .fim
    lodsb
    call video_escrever_caractere
    dec rcx
    jmp .loop
.fim:
    pop rsi
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; video_rolar_tela
; ------------------------------------------------------------
video_rolar_tela:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8

    cmp byte [fb_ativo], 0
    jne .fb

    ; VGA texto
    mov rdi, ENDERECO_VIDEO_TEXTO
    mov rsi, ENDERECO_VIDEO_TEXTO + (LARGURA_TEXTO_PADRAO * 2)
    mov rcx, LARGURA_TEXTO_PADRAO * (ALTURA_TEXTO_PADRAO - 1)
.copiar_vga:
    mov ax, [rsi]
    mov [rdi], ax
    add rsi, 2
    add rdi, 2
    dec rcx
    jnz .copiar_vga
    mov rcx, LARGURA_TEXTO_PADRAO
    mov ah, [cor_atributo_vga_atual]
    mov al, ' '
.limpar_ultima_vga:
    mov [rdi], ax
    add rdi, 2
    dec rcx
    jnz .limpar_ultima_vga
    mov byte [cursor_linha], ALTURA_TEXTO_PADRAO - 1
    mov byte [cursor_coluna], 0
    jmp .fim

.fb:
    ; mover memoria do framebuffer para cima em 16 linhas de pixels
    mov rdi, [fb_endereco]
    mov eax, [fb_pitch]
    mov ecx, 16
    imul rax, rcx              ; bytes por linha de texto (16 pixels)
    mov rsi, rdi
    add rsi, rax

    ; bytes a copiar = (linhas_texto-1)*16*pitch
    mov eax, [texto_linhas]
    dec eax
    mov ecx, 16
    imul eax, ecx
    mov ecx, [fb_pitch]
    imul rax, rcx
    mov rcx, rax
    shr rcx, 3                 ; qwords
    rep movsq

    ; limpar última faixa (16 linhas de pixels)
    mov rdi, [fb_endereco]
    mov eax, [texto_linhas]
    dec eax
    mov ecx, 16
    imul eax, ecx
    mov ecx, [fb_pitch]
    imul rax, rcx
    add rdi, rax
    ; tamanho = 16*pitch
    mov eax, [fb_pitch]
    mov ecx, 16
    imul rax, rcx
    mov rcx, rax
    shr rcx, 2
    mov eax, [cor_fundo_rgb]
    push rax
    call video_converter_cor
    mov r8d, eax
    pop rax
    mov eax, r8d
    rep stosd

    mov eax, [texto_linhas]
    dec eax
    mov [cursor_linha], al
    mov byte [cursor_coluna], 0

.fim:
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; video_atualizar_cursor_hardware
; (sem cursor de hardware no framebuffer; no VGA texto atualiza porta)
; ------------------------------------------------------------
video_atualizar_cursor_hardware:
    push rax
    push rbx
    push rdx

    cmp byte [fb_ativo], 0
    jne .fim

    movzx ax, byte [cursor_linha]
    mov bl, LARGURA_TEXTO_PADRAO
    mul bl
    movzx bx, byte [cursor_coluna]
    add ax, bx
    mov bx, ax

    ; porta 0x3D4/0x3D5
    mov dx, 0x3D4
    mov al, 0x0F
    out dx, al
    mov dx, 0x3D5
    mov al, bl
    out dx, al

    mov dx, 0x3D4
    mov al, 0x0E
    out dx, al
    mov dx, 0x3D5
    mov al, bh
    out dx, al

.fim:
    pop rdx
    pop rbx
    pop rax
    ret
; ------------------------------------------------------------
; grafico_ativar_framebuffer
; Ativa modo gráfico via Bochs VBE DISPI (QEMU/Bochs)
; ------------------------------------------------------------
grafico_ativar_framebuffer:
    push rax
    push rbx
    push rcx
    push rdx

    ; desabilitar
    mov dx, 0x01CE
    mov ax, 0x0004
    out dx, ax
    mov dx, 0x01CF
    xor ax, ax
    out dx, ax

    ; XRES
    mov dx, 0x01CE
    mov ax, 0x0001
    out dx, ax
    mov dx, 0x01CF
    mov ax, word [fb_largura]
    out dx, ax

    ; YRES
    mov dx, 0x01CE
    mov ax, 0x0002
    out dx, ax
    mov dx, 0x01CF
    mov ax, word [fb_altura]
    out dx, ax

    ; BPP
    mov dx, 0x01CE
    mov ax, 0x0003
    out dx, ax
    mov dx, 0x01CF
    movzx ax, byte [fb_bpp]
    out dx, ax

    ; ENABLE = LFB + enabled
    mov dx, 0x01CE
    mov ax, 0x0004
    out dx, ax
    mov dx, 0x01CF
    mov ax, 0x0041
    out dx, ax

    mov byte [fb_ativo], 1
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; vga_salvar_fonte_8x16
; Salva a fonte 8x16 atual da VGA (plano 2) para buffer em memória
; ------------------------------------------------------------
vga_salvar_fonte_8x16:
    push rax
    push rcx
    push rdx
    push rsi
    push rdi

    ; Sequencer: ler plano 2
    mov dx, 0x3C4
    mov ax, 0x0100
    out dx, ax
    mov ax, 0x0402
    out dx, ax
    mov ax, 0x0704
    out dx, ax
    mov ax, 0x0300
    out dx, ax

    ; Graphics controller: acesso ao plano 2 em A0000
    mov dx, 0x3CE
    mov ax, 0x0204
    out dx, ax
    mov ax, 0x0005
    out dx, ax
    mov ax, 0x0006
    out dx, ax

    ; Copiar 256 chars (stride 32, pegar 16 bytes) de 0xA0000 para fonte_salva
    mov rsi, 0x000A0000
    mov rdi, fonte_salva
    mov rcx, 256
.salva_char:
    push rcx
    mov rcx, 16
    rep movsb
    add rsi, 16
    pop rcx
    dec rcx
    jnz .salva_char

    mov byte [fonte_salva_ok], 1

    ; Restaurar sequencer
    mov dx, 0x3C4
    mov ax, 0x0100
    out dx, ax
    mov ax, 0x0302
    out dx, ax
    mov ax, 0x0304
    out dx, ax
    mov ax, 0x0300
    out dx, ax

    ; Restaurar graphics controller para modo texto
    mov dx, 0x3CE
    mov ax, 0x0004
    out dx, ax
    mov ax, 0x1005
    out dx, ax
    mov ax, 0x0E06
    out dx, ax

    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; vga_carregar_fonte_8x16
; Carrega fonte 8x16 no plano 2 da VGA (modo texto)
; ------------------------------------------------------------
vga_carregar_fonte_8x16:
    push rax
    push rcx
    push rdx
    push rsi
    push rdi

    cmp byte [fonte_salva_ok], 1
    jne .fim

    ; Sequencer: permitir escrita no plano 2
    mov dx, 0x3C4
    mov ax, 0x0100
    out dx, ax
    mov ax, 0x0402
    out dx, ax
    mov ax, 0x0704
    out dx, ax
    mov ax, 0x0300
    out dx, ax

    ; Graphics controller: acesso ao plano 2 em A0000
    mov dx, 0x3CE
    mov ax, 0x0204
    out dx, ax
    mov ax, 0x0005
    out dx, ax
    mov ax, 0x0006
    out dx, ax

    ; Copiar fonte (256 chars * 32 bytes stride, 16 bytes usados) para 0xA0000
    mov rsi, fonte_salva
    mov rdi, 0x000A0000
    mov rcx, 256
.copia_char:
    push rcx
    mov rcx, 16
    rep movsb
    ; preencher restante do slot (16 bytes) com 0
    mov rcx, 16
    xor al, al
    rep stosb
    pop rcx
    dec rcx
    jnz .copia_char

    ; Restaurar sequencer
    mov dx, 0x3C4
    mov ax, 0x0100
    out dx, ax
    mov ax, 0x0302
    out dx, ax
    mov ax, 0x0304
    out dx, ax
    mov ax, 0x0300
    out dx, ax

    ; Restaurar graphics controller para modo texto
    mov dx, 0x3CE
    mov ax, 0x0004
    out dx, ax
    mov ax, 0x1005
    out dx, ax
    mov ax, 0x0E06
    out dx, ax

.fim:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; grafico_desativar_framebuffer
; Volta para modo texto VGA
; ------------------------------------------------------------
grafico_desativar_framebuffer:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi

    ; Desabilitar Bochs VBE DISPI
    mov dx, 0x01CE
    mov ax, 0x0004
    out dx, ax
    mov dx, 0x01CF
    xor ax, ax
    out dx, ax

    mov byte [fb_ativo], 0

    ; Restaurar modo texto 80x25 (modo 3) via registradores VGA
    ; Misc output
    mov dx, 0x3C2
    mov al, 0x67
    out dx, al

    ; Sequencer
    mov dx, 0x3C4
    mov ax, 0x0100
    out dx, ax          ; sync reset
    mov ax, 0x0101
    out dx, ax
    mov ax, 0x0302
    out dx, ax
    mov ax, 0x0003
    out dx, ax
    mov ax, 0x0204
    out dx, ax
    mov ax, 0x0300
    out dx, ax          ; clear reset

    ; Desbloquear CRTC
    mov dx, 0x3D4
    mov ax, 0x0E11
    out dx, ax

    ; CRTC (valores típicos do modo 80x25)
    mov ax, 0x5F00
    out dx, ax
    mov ax, 0x4F01
    out dx, ax
    mov ax, 0x5002
    out dx, ax
    mov ax, 0x8203
    out dx, ax
    mov ax, 0x5504
    out dx, ax
    mov ax, 0x8105
    out dx, ax
    mov ax, 0xBF06
    out dx, ax
    mov ax, 0x1F07
    out dx, ax
    mov ax, 0x0008
    out dx, ax
    mov ax, 0x4F09
    out dx, ax
    mov ax, 0x0D0A
    out dx, ax
    mov ax, 0x0E0B
    out dx, ax
    mov ax, 0x000C
    out dx, ax
    mov ax, 0x000D
    out dx, ax
    mov ax, 0x000E
    out dx, ax
    mov ax, 0x000F
    out dx, ax
    mov ax, 0x9C10
    out dx, ax
    mov ax, 0x8E11
    out dx, ax
    mov ax, 0x8F12
    out dx, ax
    mov ax, 0x2813
    out dx, ax
    mov ax, 0x1F14
    out dx, ax
    mov ax, 0x9615
    out dx, ax
    mov ax, 0xB916
    out dx, ax
    mov ax, 0xA317
    out dx, ax

    ; Graphics controller
    mov dx, 0x3CE
    mov ax, 0x0005
    out dx, ax
    mov ax, 0x0E06
    out dx, ax
    mov ax, 0x0007
    out dx, ax
    mov ax, 0xFF08
    out dx, ax

    ; Attribute controller: paleta identidade + modo texto
    mov dx, 0x3DA
    in al, dx
    mov dx, 0x3C0
    xor bl, bl
.ac_pal:
    mov al, bl
    out dx, al
    mov al, bl
    out dx, al
    inc bl
    cmp bl, 16
    jb .ac_pal
    ; modo (10h) e overscan/borda etc
    mov al, 0x10
    out dx, al
    mov al, 0x0C
    out dx, al
    mov al, 0x12
    out dx, al
    mov al, 0x0F
    out dx, al
    mov al, 0x13
    out dx, al
    mov al, 0x08
    out dx, al
    mov dx, 0x3DA
    in al, dx
    mov dx, 0x3C0
    mov al, 0x20
    out dx, al          ; enable vídeo

    ; recarregar fonte (pode ter sido corrompida ao sair do modo gráfico)
    call vga_carregar_fonte_8x16

    ; limpar buffer de texto VGA
    mov rdi, ENDERECO_VIDEO_TEXTO
    mov rcx, LARGURA_TEXTO_PADRAO * ALTURA_TEXTO_PADRAO
    mov ah, [cor_atributo_vga_atual]
    mov al, ' '
.limpar_vga:
    mov [rdi], ax
    add rdi, 2
    dec rcx
    jnz .limpar_vga

    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; grafico_mostrar_tela_mailos
; Entra no modo gráfico (framebuffer), limpa com cor teal do Win95,
; aguarda ESC e retorna ao terminal de texto.
; Saída: RAX = 0 ok, RAX = 1 se framebuffer indisponível
; ------------------------------------------------------------
grafico_mostrar_tela_mailos:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi

    cmp byte [fb_disponivel], 0
    je .sem_framebuffer

    call grafico_ativar_framebuffer

    ; Limpar tela inteira com verde-azulado (ajustável)
    mov edi, 0x0000A064
    call video_preencher_tela_cor

.aguardar_esc:
    call teclado_ler_caractere
    cmp al, 27                  ; ESC
    jne .aguardar_esc

    ; Voltar ao terminal de texto
    call grafico_desativar_framebuffer
    call video_inicializar
    xor rax, rax
    jmp .fim

.sem_framebuffer:
    mov rax, 1

.fim:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret
