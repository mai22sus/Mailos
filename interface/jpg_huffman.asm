; ============================================================
; MailOS - JPEG Huffman (construção e decodificação)
; Estrutura da tabela (base RBX):
;   +0   counts[16] (bytes)
;   +16  symbols[256] (bytes)
;   +272 mincode[16] (dd)
;   +336 maxcode[16] (dd, -1 = nenhum)
;   +400 valptr[16]  (dd)
; ============================================================

; ------------------------------------------------------------
; jpg_huffman_construir
; Entrada: RBX = ponteiro para tabela
; ------------------------------------------------------------
jpg_huffman_construir:
    push rax
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11

    ; gerar huffsize/huffcode? Mais simples: método JPEG (JPEG-itu T.81 Annex C)
    ; construir mincode/maxcode/valptr
    xor r8d, r8d            ; i = 0 (bit length index 0..15)
    xor r9d, r9d            ; code = 0
    xor r10d, r10d           ; si = symbol index (cumulative)

.loop:
    cmp r8d, 16
    jae .fim

    movzx ecx, byte [rbx + r8]   ; counts[i]
    cmp ecx, 0
    je .vazio

    ; mincode[i] = code
    mov [rbx + 272 + r8*4], r9d
    ; valptr[i] = si
    mov [rbx + 400 + r8*4], r10d
    ; maxcode[i] = code + count - 1
    mov eax, r9d
    add eax, ecx
    dec eax
    mov [rbx + 336 + r8*4], eax
    ; si += count
    add r10d, ecx
    ; code = (code + count)
    add r9d, ecx
    ; code <<= 1
    shl r9d, 1
    inc r8d
    jmp .loop

.vazio:
    mov dword [rbx + 272 + r8*4], 0
    mov dword [rbx + 336 + r8*4], 0xFFFFFFFF
    mov dword [rbx + 400 + r8*4], 0
    shl r9d, 1
    inc r8d
    jmp .loop

.fim:
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; jpg_huffman_decodificar
; Entrada: RBX = ponteiro para tabela
; Saída: EAX = símbolo, CF=1 erro
; ------------------------------------------------------------
jpg_huffman_decodificar:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9

    xor r8d, r8d            ; code = 0
    xor r9d, r9d            ; i = 0 (bit length index)

.loop:
    cmp r9d, 16
    jae .erro

    ; ler 1 bit
    push rbx
    call jpg_ler_bit
    mov edx, eax            ; bit
    pop rbx
    jc .erro

    shl r8d, 1
    or r8d, edx             ; code = (code<<1)|bit

    ; se maxcode[i] == -1 -> continuar
    mov eax, [rbx + 336 + r9*4]
    cmp eax, 0xFFFFFFFF
    je .proximo

    ; se code <= maxcode[i]
    cmp r8d, eax
    ja .proximo

    ; j = valptr[i] + (code - mincode[i])
    mov ecx, [rbx + 400 + r9*4]
    mov edx, [rbx + 272 + r9*4]
    mov eax, r8d
    sub eax, edx
    add eax, ecx
    ; símbolo = symbols[j]
    movzx eax, byte [rbx + 16 + rax]
    clc
    jmp .fim

.proximo:
    inc r9d
    jmp .loop

.erro:
    xor eax, eax
    stc
.fim:
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret
