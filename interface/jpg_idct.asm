; ============================================================
; MailOS - JPEG IDCT + desquantização
; ============================================================

align 16
jpg_idct_cos:
    dd 1448,1448,1448,1448,1448,1448,1448,1448
    dd 2009,1703,1138,400,-400,-1138,-1703,-2009
    dd 1892,784,-784,-1892,-1892,-784,784,1892
    dd 1703,-400,-2009,-1138,1138,2009,400,-1703
    dd 1448,-1448,-1448,1448,1448,-1448,-1448,1448
    dd 1138,-2009,400,1703,-1703,-400,2009,-1138
    dd 784,-1892,1892,-784,-784,1892,-1892,784
    dd 400,-1138,1703,-2009,2009,-1703,1138,-400

; Ordem zigzag
jpg_zigzag:
    db 0, 1, 8, 16, 9, 2, 3, 10
    db 17, 24, 32, 25, 18, 11, 4, 5
    db 12, 19, 26, 33, 40, 48, 41, 34
    db 27, 20, 13, 6, 7, 14, 21, 28
    db 35, 42, 49, 56, 57, 50, 43, 36
    db 29, 22, 15, 23, 30, 37, 44, 51
    db 58, 59, 52, 45, 38, 31, 39, 46
    db 53, 60, 61, 54, 47, 55, 62, 63

; ------------------------------------------------------------
; jpg_dequantizar
; Entrada: RBX = ponteiro para tabela quant (64 bytes)
;          RDI = ponteiro para bloco coef (64 dd)
; ------------------------------------------------------------
jpg_dequantizar:
    push rax
    push rcx
    push rdx
    push rsi
    push rdi
    push r8

    xor ecx, ecx
.loop:
    cmp ecx, 64
    jae .fim
    mov eax, [rdi + rcx*4]
    movzx edx, byte [rbx + rcx]
    imul eax, edx
    mov [rdi + rcx*4], eax
    inc ecx
    jmp .loop
.fim:
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; jpg_idct
; Entrada: RSI = ponteiro coef (64 dd), RDI = saída 8x8 bytes
; Usa fórmula direta com ponto fixo (escala 2048)
; ------------------------------------------------------------
jpg_idct:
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

    ; para y = 0..7
    xor r12d, r12d          ; y
.y:
    cmp r12d, 8
    jae .fim
    xor r13d, r13d          ; x
.x:
    cmp r13d, 8
    jae .next_y

    xor r14d, r14d          ; soma
    xor r10d, r10d          ; v
.v:
    cmp r10d, 8
    jae .store
    xor r11d, r11d          ; u
.u:
    cmp r11d, 8
    jae .next_v

    ; coef = coeff[v*8+u]
    mov eax, r10d
    shl eax, 3
    add eax, r11d
    mov eax, [rsi + rax*4]
    cmp eax, 0
    je .skip

    ; cv = cos(v,y)
    mov ecx, r10d
    shl ecx, 5              ; v*32 (8*4)
    mov edx, r12d
    shl edx, 2              ; y*4
    add ecx, edx
    movsxd r8, dword [jpg_idct_cos + rcx]

    ; cu = cos(u,x)
    mov ecx, r11d
    shl ecx, 5
    mov edx, r13d
    shl edx, 2
    add ecx, edx
    movsxd r9, dword [jpg_idct_cos + rcx]

    ; soma += coef * cv * cu
    movsxd rax, eax
    imul rax, r8
    imul rax, r9
    add r14, rax
.skip:
    inc r11d
    jmp .u

.next_v:
    inc r10d
    jmp .v

.store:
    ; pixel = (soma / (2048*2048/ (1?))) + 128
    ; nossos cossenos já incluem alpha e escala 2048, então produto tem escala 2048*2048
    ; e fórmula tem fator 0.25 => dividir por 4
    ; total: soma / (2048*2048) * 0.25? Precisamos ajustar.
    ; alpha(u)*alpha(v): para u=0 alpha=1/sqrt(2), else 1. cos scaled 2048 inclui alpha.
    ; Então soma escala = 2048*2048. IDCT dá 0.25 * sum(...) => divide por 4 também.
    ; Resultado = soma / (2048*2048) / 4? Isso seria muito pequeno.
    ; Melhor: soma / (2048*2048) gives the real value; then *0.25 means /4.
    ; So final = (soma >> 22) >> 2? 2048*2048 = 2^22. Yes.
    ; pixel = (soma >> 22) / 4? wait: 2^11*2^11 = 2^22. so divide by 2^22 gives value. Then 1/4 factor.
    ; But our alpha already gives 1/sqrt(2) factors. Standard formula: 1/4 * sum sum C(u)C(v)...
    ; Yes. So result = (soma / 4194304) / 1? Wait: (coef * (alpha*cos*2048) * (alpha*cos*2048)) = coef*alpha*alpha*cos*cos*4194304
    ; sum gives 4194304 * sum(coef*alpha*alpha*cos*cos). Then 1/4 * that = 1048576 * ...
    ; That would mean divide by 1048576 (2^20) not 2^22. Let's handle empirically with right shift.
    ; Use: val = soma >> 20 (divide by 1048576) which corresponds to 1/4 factor with 2048 scale.
    mov rax, r14
    ; arredondar: escala 2^24 (cos*2048 * cos*2048 * 0.25)
    add rax, (1 << 23)
    sar rax, 24
    add eax, 128
    cmp eax, 0
    jge .c1
    xor eax, eax
.c1:
    cmp eax, 255
    jle .c2
    mov eax, 255
.c2:
    mov ecx, r12d
    shl ecx, 3
    add ecx, r13d
    mov [rdi + rcx], al

    inc r13d
    jmp .x
.next_y:
    inc r12d
    jmp .y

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
