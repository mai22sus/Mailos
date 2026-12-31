; ============================================================
; MailOS - JPEG leitor / bitreader / marcadores
; ============================================================

; ------------------------------------------------------------
; jpg_resetar_estado
; Zera estado do decodificador
; ------------------------------------------------------------
jpg_resetar_estado:
    push rax
    push rcx
    push rdi

    mov dword [jpg_erro], 0
    mov dword [jpg_largura], 0
    mov dword [jpg_altura], 0
    mov dword [jpg_componentes], 0
    mov dword [jpg_restart_interval], 0
    mov dword [jpg_bit_buffer], 0
    mov dword [jpg_bits_restantes], 0
    mov dword [jpg_pred_dc], 0
    mov dword [jpg_pred_dc+4], 0
    mov dword [jpg_pred_dc+8], 0
    mov dword [jpg_pred_dc+12], 0

    ; limpar tabelas presentes
    lea rdi, [jpg_qt_presente]
    mov rcx, 4
    xor eax, eax
.l1: mov [rdi], al
    inc rdi
    dec rcx
    jnz .l1
    lea rdi, [jpg_ht_dc_presente]
    mov rcx, 4
.l2: mov [rdi], al
    inc rdi
    dec rcx
    jnz .l2
    lea rdi, [jpg_ht_ac_presente]
    mov rcx, 4
.l3: mov [rdi], al
    inc rdi
    dec rcx
    jnz .l3

    pop rdi
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; jpg_ler_byte
; Saída: AL = byte, CF=1 erro
; ------------------------------------------------------------
jpg_ler_byte:
    push rbx
    mov rbx, [jpg_ptr]
    cmp rbx, [jpg_fim]
    jae .erro
    mov al, [rbx]
    inc rbx
    mov [jpg_ptr], rbx
    clc
    pop rbx
    ret
.erro:
    stc
    mov dword [jpg_erro], 1
    pop rbx
    ret

; ------------------------------------------------------------
; jpg_ler_word
; Saída: AX = word (big-endian), CF=1 erro
; ------------------------------------------------------------
jpg_ler_word:
    push rbx
    call jpg_ler_byte
    jc .erro
    mov ah, al
    call jpg_ler_byte
    jc .erro
    ; AX = (primeiro<<8) | segundo
    clc
    pop rbx
    ret
.erro:
    pop rbx
    ret

; ------------------------------------------------------------
; jpg_peek_byte
; Saída: AL = byte (não avança), CF=1 erro
; ------------------------------------------------------------
jpg_peek_byte:
    push rbx
    mov rbx, [jpg_ptr]
    cmp rbx, [jpg_fim]
    jae .erro
    mov al, [rbx]
    clc
    pop rbx
    ret
.erro:
    stc
    pop rbx
    ret

; ------------------------------------------------------------
; jpg_avancar
; Entrada: RCX = bytes
; ------------------------------------------------------------
jpg_avancar:
    push rax
    mov rax, [jpg_ptr]
    add rax, rcx
    cmp rax, [jpg_fim]
    jbe .ok
    mov rax, [jpg_fim]
    mov dword [jpg_erro], 1
.ok:
    mov [jpg_ptr], rax
    pop rax
    ret

; ------------------------------------------------------------
; jpg_bitreader_reset
; ------------------------------------------------------------
jpg_bitreader_reset:
    mov dword [jpg_bit_buffer], 0
    mov dword [jpg_bits_restantes], 0
    ret

; ------------------------------------------------------------
; jpg_ler_bit
; Saída: EAX = bit (0/1), CF=1 erro
; ------------------------------------------------------------
jpg_ler_bit:
    push rbx
    push rcx
    push rdx

    mov ecx, [jpg_bits_restantes]
    cmp ecx, 0
    jne .tem

.ler_mais:
    ; ler byte
    mov rbx, [jpg_ptr]
    cmp rbx, [jpg_fim]
    jae .erro
    movzx eax, byte [rbx]
    inc rbx
    mov [jpg_ptr], rbx

    cmp al, 0xFF
    jne .guardar

    ; byte stuffing / marcador
    cmp rbx, [jpg_fim]
    jae .guardar_ff
    mov dl, [rbx]
    cmp dl, 0x00
    je .stuff
    ; marcador (RST/DNL/EOI etc). para restart, tratar fora; aqui erro simples
    ; Se for RSTm (D0-D7), ignorar e continuar (sem reset aqui; o caller controla)
    cmp dl, 0xD0
    jb .marcador
    cmp dl, 0xD7
    ja .marcador
    ; restart marker: pular marcador e limpar bit buffer/preditores
    inc rbx
    mov [jpg_ptr], rbx
    mov dword [jpg_bits_restantes], 0
    mov dword [jpg_bit_buffer], 0
    mov dword [jpg_pred_dc], 0
    mov dword [jpg_pred_dc+4], 0
    mov dword [jpg_pred_dc+8], 0
    mov dword [jpg_pred_dc+12], 0
    jmp .ler_mais

.marcador:
    ; marcador dentro de dados - erro/termino
    mov dword [jpg_erro], 0xFF
    jmp .erro

.stuff:
    inc rbx
    mov [jpg_ptr], rbx
    mov eax, 0xFF
    jmp .guardar

.guardar_ff:
    mov eax, 0xFF
.guardar:
    mov [jpg_bit_buffer], eax
    mov dword [jpg_bits_restantes], 8
    mov ecx, 8

.tem:
    dec ecx
    mov [jpg_bits_restantes], ecx
    mov eax, [jpg_bit_buffer]
    shr eax, cl
    and eax, 1
    clc
    pop rdx
    pop rcx
    pop rbx
    ret

.erro:
    xor eax, eax
    stc
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; jpg_ler_bits
; Entrada: ECX = numero de bits (1..16)
; Saída: EAX = valor, CF=1 erro
; ------------------------------------------------------------
jpg_ler_bits:
    push rbx
    push rcx
    push rdx
    push r8

    mov r8d, ecx
    xor ebx, ebx
.loop:
    cmp r8d, 0
    je .ok
    shl ebx, 1
    call jpg_ler_bit
    jc .erro
    or ebx, eax
    dec r8d
    jmp .loop
.ok:
    mov eax, ebx
    clc
    pop r8
    pop rdx
    pop rcx
    pop rbx
    ret
.erro:
    xor eax, eax
    stc
    pop r8
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; jpg_receber_extender
; Entrada: EAX = bits lidos, ECX = tamanho categoria
; Saída: EAX = valor com sinal
; ------------------------------------------------------------
jpg_receber_extender:
    push rbx
    push rcx
    push rdx
    push r8

    cmp ecx, 0
    je .zero

    mov ebx, eax        ; val
    mov r8d, ecx        ; size
    mov edx, 1
    mov ecx, r8d
    dec ecx
    shl edx, cl         ; vt = 1<<(size-1)
    cmp ebx, edx
    jae .positivo

    ; negativo: val - ((1<<size)-1)
    mov edx, 1
    mov ecx, r8d
    shl edx, cl
    dec edx
    mov eax, ebx
    sub eax, edx
    jmp .fim

.positivo:
    mov eax, ebx
    jmp .fim

.zero:
    xor eax, eax
.fim:
    pop r8
    pop rdx
    pop rcx
    pop rbx
    ret
