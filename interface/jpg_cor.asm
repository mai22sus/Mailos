; ============================================================
; MailOS - JPEG conversão YCbCr->RGB e renderização
; ============================================================

; Buffers para amostras do MCU atual (max 16x16 por componente)
jpg_mcu_y:  times 256 db 0
jpg_mcu_cb: times 256 db 0
jpg_mcu_cr: times 256 db 0

jpg_mcu_x_atual: dd 0
jpg_mcu_y_atual: dd 0
jpg_img_offset_x: dd 0
jpg_img_offset_y: dd 0
jpg_tmp_expand_x: dd 0
jpg_tmp_expand_y: dd 0
jpg_scale: dd 1
jpg_draw_w: dd 0
jpg_draw_h: dd 0

; ------------------------------------------------------------
; jpg_ycbcr_para_rgb
; Entrada: EAX=Y, EBX=Cb, ECX=Cr (0..255)
; Saída: EAX = 0x00RRGGBB
; ------------------------------------------------------------
jpg_ycbcr_para_rgb:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10

    mov r8d, eax        ; Y
    mov r9d, ebx        ; Cb
    mov r10d, ecx       ; Cr

    ; R = Y + 1.402 * (Cr-128)
    mov eax, r10d
    sub eax, 128
    imul eax, 359       ; 1.402 * 256
    sar eax, 8
    add eax, r8d
    call .clamp
    mov esi, eax        ; R

    ; G = Y - 0.344136*(Cb-128) - 0.714136*(Cr-128)
    mov eax, r9d
    sub eax, 128
    imul eax, 88        ; 0.344136*256
    sar eax, 8
    mov edx, eax
    mov eax, r10d
    sub eax, 128
    imul eax, 183       ; 0.714136*256
    sar eax, 8
    add edx, eax
    mov eax, r8d
    sub eax, edx
    call .clamp
    mov edi, eax        ; G

    ; B = Y + 1.772*(Cb-128)
    mov eax, r9d
    sub eax, 128
    imul eax, 454       ; 1.772*256
    sar eax, 8
    add eax, r8d
    call .clamp
    ; B em EAX

    ; montar 0x00RRGGBB
    and eax, 0xFF
    mov edx, edi
    and edx, 0xFF
    shl edx, 8
    or eax, edx
    mov edx, esi
    and edx, 0xFF
    shl edx, 16
    or eax, edx

    pop r10
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

.clamp:
    cmp eax, 0
    jge .c1
    xor eax, eax
.c1:
    cmp eax, 255
    jle .c2
    mov eax, 255
.c2:
    ret

; ------------------------------------------------------------
; jpg_renderizar_mcu
; Renderiza MCU atual no framebuffer
; Usa: jpg_mcu_x_atual, jpg_mcu_y_atual, jpg_mcu_largura, jpg_mcu_altura
;      jpg_mcu_y/cb/cr, e amostragem dos componentes
; ------------------------------------------------------------
jpg_renderizar_mcu:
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

    mov r12d, 0             ; py
.py:
    cmp r12d, [jpg_mcu_altura]
    jae .fim
    mov r13d, 0             ; px
.px:
    cmp r13d, [jpg_mcu_largura]
    jae .next_py

    ; calcular posição na imagem
    mov eax, [jpg_mcu_x_atual]
    add eax, r13d
    mov r14d, eax           ; img_x
    mov eax, [jpg_mcu_y_atual]
    add eax, r12d
    mov r15d, eax           ; img_y

    ; clip imagem
    cmp r14d, [jpg_largura]
    jae .skip
    cmp r15d, [jpg_altura]
    jae .skip

    ; escala (desenhar 1 a cada N pixels)
    mov ecx, [jpg_scale]
    cmp ecx, 1
    jbe .no_scale
    mov eax, r14d
    xor edx, edx
    div ecx
    cmp edx, 0
    jne .skip
    mov r8d, eax            ; dst_x sem offset
    mov eax, r15d
    xor edx, edx
    div ecx
    cmp edx, 0
    jne .skip
    mov r9d, eax            ; dst_y sem offset
    jmp .scale_done
.no_scale:
    mov r8d, r14d
    mov r9d, r15d
.scale_done:
    add r8d, [jpg_img_offset_x]
    add r9d, [jpg_img_offset_y]
    cmp r8d, [fb_info + 12]
    jae .skip
    cmp r9d, [fb_info + 16]
    jae .skip

    ; pegar Y
    mov ecx, r12d
    imul ecx, [jpg_mcu_largura]
    add ecx, r13d
    movzx eax, byte [jpg_mcu_y + rcx]
    push rax
    push r8
    push r9

    ; pegar Cb/Cr (já expandidos no tamanho do MCU)
    mov ecx, r12d
    imul ecx, [jpg_mcu_largura]
    add ecx, r13d
    movzx ebx, byte [jpg_mcu_cb + rcx]
    movzx ecx, byte [jpg_mcu_cr + rcx]

    pop r9
    pop r8
    pop rax                 ; Y
    ; eax=Y, ebx=Cb, ecx=Cr
    push r8
    push r9
    call jpg_ycbcr_para_rgb
    mov edi, eax
    pop rbx                 ; dst_y
    pop rax                 ; dst_x
    call desenho_colocar_pixel

.skip:
    inc r13d
    jmp .px
.next_py:
    inc r12d
    jmp .py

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
