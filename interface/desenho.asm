; ============================================================
; MailOS - Interface gráfica
; Desenho por framebuffer
; ============================================================

; Estrutura de info do framebuffer (preenchida por SYS_OBTER_FB_INFO)
fb_info:
    dq 0 ; +0  endereco
    dd 0 ; +8  pitch
    dd 0 ; +12 largura
    dd 0 ; +16 altura
    db 0 ; +20 bpp
    db 0 ; +21 red_pos
    db 0 ; +22 red_size
    db 0 ; +23 green_pos
    db 0 ; +24 green_size
    db 0 ; +25 blue_pos
    db 0 ; +26 blue_size
    db 0 ; +27 disponivel
    db 0 ; +28 alinhamento

; ------------------------------------------------------------
; desenho_carregar_fb_info
; Saída: RAX = 0 ok, 1 indisponível
; ------------------------------------------------------------
desenho_carregar_fb_info:
    push rbx
    mov rbx, fb_info
    mov rax, SYS_OBTER_FB_INFO
    int 0x80
    cmp byte [fb_info + 27], 0
    je .nao
    xor rax, rax
    pop rbx
    ret
.nao:
    mov rax, 1
    pop rbx
    ret

; ------------------------------------------------------------
; desenho_converter_cor
; Entrada: EAX = 0x00RRGGBB
; Saída: EAX = pixel (BGR 24/32bpp padrão)
; ------------------------------------------------------------
desenho_converter_cor:
    push rbx
    push rcx
    push rdx

    mov ebx, eax            ; original
    shr ebx, 16
    and ebx, 0xFF           ; R
    mov ecx, eax
    shr ecx, 8
    and ecx, 0xFF           ; G
    mov edx, eax
    and edx, 0xFF           ; B

    ; padrão 24/32bpp: 0x00RRGGBB -> bytes B,G,R
    mov eax, ebx
    shl eax, 16
    mov ebx, ecx
    shl ebx, 8
    or eax, ebx
    or eax, edx

    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; desenho_preencher_tela
; Entrada: EDI = cor 0x00RRGGBB
; ------------------------------------------------------------
desenho_preencher_tela:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8

    mov eax, edi
    call desenho_converter_cor
    mov r8d, eax                ; pixel

    mov rdi, [fb_info + 0]      ; endereco
    mov eax, [fb_info + 16]     ; altura
    mov edx, [fb_info + 8]      ; pitch
    imul rax, rdx
    mov rcx, rax                ; bytes totais

    movzx eax, byte [fb_info + 20]
    cmp al, 24
    je .bpp24

    ; 32bpp (padrão)
    shr rcx, 2
    mov eax, r8d
    rep stosd
    jmp .fim

.bpp24:
    mov rbx, rcx
    xor rcx, rcx
    mov eax, r8d
.loop24:
    cmp rcx, rbx
    jae .fim
    mov [rdi], al
    mov [rdi+1], ah
    shr eax, 16
    mov [rdi+2], al
    mov eax, r8d
    add rdi, 3
    add rcx, 3
    jmp .loop24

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
; desenho_colocar_pixel
; Entrada: EAX=x, EBX=y, EDI=cor 0x00RRGGBB
; ------------------------------------------------------------
desenho_colocar_pixel:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8

    cmp eax, [fb_info + 12]
    jae .fim
    cmp ebx, [fb_info + 16]
    jae .fim

    mov r8d, eax
    mov eax, edi
    call desenho_converter_cor

    mov ecx, ebx
    mov edx, [fb_info + 8]
    imul rcx, rdx
    movzx edx, byte [fb_info + 20]
    cmp dl, 24
    je .b24
    ; 32bpp
    shl r8, 2
    add rcx, r8
    mov rdi, [fb_info + 0]
    add rdi, rcx
    mov [rdi], eax
    jmp .fim
.b24:
    lea rcx, [rcx + r8*2]
    add rcx, r8
    mov rdi, [fb_info + 0]
    add rdi, rcx
    mov [rdi], al
    shr eax, 8
    mov [rdi+1], al
    shr eax, 8
    mov [rdi+2], al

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
; desenho_ler_pixel
; Entrada: EAX=x, EBX=y
; Saída: EAX=cor 0x00RRGGBB
; ------------------------------------------------------------
desenho_ler_pixel:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8

    cmp eax, [fb_info + 12]
    jae .fora
    cmp ebx, [fb_info + 16]
    jae .fora

    mov r8d, eax
    mov ecx, ebx
    mov edx, [fb_info + 8]
    imul rcx, rdx
    movzx edx, byte [fb_info + 20]
    mov rsi, [fb_info + 0]
    cmp dl, 24
    je .b24
    shl r8, 2
    add rcx, r8
    mov eax, [rsi + rcx]
    and eax, 0x00FFFFFF
    jmp .fim
.b24:
    lea rcx, [rcx + r8*2]
    add rcx, r8
    movzx eax, byte [rsi + rcx]
    movzx edx, byte [rsi + rcx + 1]
    shl edx, 8
    or eax, edx
    movzx edx, byte [rsi + rcx + 2]
    shl edx, 16
    or eax, edx
    jmp .fim
.fora:
    xor eax, eax
.fim:
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret
