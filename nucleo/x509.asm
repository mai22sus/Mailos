; ============================================================
; MailOS - X.509 / ASN.1 DER (base)
; Parse mínimo + validação estrutural
; ============================================================

x509_last_error: dd 0 ; 0=ok 1=asn1 2=cert_invalido 3=hostname 4=expirado

; Ler tag ASN.1
; RSI=ptr -> AL=tag, RSI avança
asn1_read_tag:
    mov al, [rsi]
    inc rsi
    ret

; Ler comprimento ASN.1 DER (curto/longo até 4 bytes)
; RSI=ptr -> RAX=len, RSI avança; CF=1 erro
asn1_read_len:
    push rbx
    push rcx
    xor rax, rax
    mov al, [rsi]
    inc rsi
    cmp al, 0x80
    jb .short
    cmp al, 0x81
    je .len1
    cmp al, 0x82
    je .len2
    cmp al, 0x84
    jbe .len_n
    stc
    jmp .out
.short:
    clc
    jmp .out
.len1:
    movzx rax, byte [rsi]
    inc rsi
    clc
    jmp .out
.len2:
    movzx rax, byte [rsi]
    shl rax, 8
    mov al, [rsi+1]
    add rsi, 2
    clc
    jmp .out
.len_n:
    mov cl, al
    and cl, 0x7F
    xor rax, rax
.ln:
    cmp cl, 0
    je .ln_ok
    shl rax, 8
    mov bl, [rsi]
    mov al, bl
    inc rsi
    dec cl
    jmp .ln
.ln_ok:
    clc
.out:
    pop rcx
    pop rbx
    ret

; x509_parse_cert_basico
; RSI=cert DER, RCX=tamanho
; Retorna CF=0 se estrutura básica ASN.1 SEQUENCE válida
x509_parse_cert_basico:
    push rax
    push rsi
    push rcx
    mov dword [x509_last_error], 0
    cmp rcx, 2
    jb .bad
    call asn1_read_tag
    cmp al, 0x30
    jne .bad
    call asn1_read_len
    jc .bad
    cmp rax, 0
    je .bad
    clc
    jmp .out
.bad:
    mov dword [x509_last_error], 2
    stc
.out:
    pop rcx
    pop rsi
    pop rax
    ret

; x509_validar_hostname (simplificado)
; RSI=hostname esperado (zstr), RDI=hostname certificado (zstr)
; CF=0 se igual
x509_validar_hostname:
    push rsi
    push rdi
    push rax
.loop:
    mov al, [rsi]
    mov ah, [rdi]
    cmp al, ah
    jne .bad
    cmp al, 0
    je .ok
    inc rsi
    inc rdi
    jmp .loop
.ok:
    mov dword [x509_last_error], 0
    clc
    jmp .out
.bad:
    mov dword [x509_last_error], 3
    stc
.out:
    pop rax
    pop rdi
    pop rsi
    ret

; x509_validar_validade (stub estrutural)
; RSI=ponteiro para dados de tempo (não implementado parsing completo)
; CF=0 por enquanto (aceita estruturalmente) e marca validação como pendente real
x509_validar_validade:
    ; Placeholder: parsing UTCTime/GeneralizedTime e comparação RTC reais pendentes
    clc
    ret
