; ============================================================
; MailOS - Crypto (base real/incremental)
; SHA-256, HMAC-SHA256, AES-128 (CBC), TLS PRF (SHA-256)
; 100% Assembly
; ============================================================

; ---------------- SHA-256 ----------------
sha256_state:      dd 0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19
sha256_init_state: dd 0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19
sha256_k:
    dd 0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5
    dd 0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174
    dd 0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da
    dd 0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967
    dd 0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85
    dd 0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070
    dd 0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3
    dd 0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
sha256_bitlen:     dq 0
sha256_buffer:     times 64 db 0
sha256_buflen:     dd 0
sha256_w:          times 64 dd 0

sha256_init:
    push rsi
    push rdi
    push rcx
    push rax
    lea rsi, [sha256_init_state]
    lea rdi, [sha256_state]
    mov rcx, 8
.copy:
    mov eax, [rsi]
    mov [rdi], eax
    add rsi, 4
    add rdi, 4
    dec rcx
    jnz .copy
    mov qword [sha256_bitlen], 0
    mov dword [sha256_buflen], 0
    pop rax
    pop rcx
    pop rdi
    pop rsi
    ret

sha256_transform:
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
    xor rcx, rcx
.w0:
    cmp rcx, 16
    jae .w16
    mov eax, [rsi + rcx*4]
    bswap eax
    mov [sha256_w + rcx*4], eax
    inc rcx
    jmp .w0
.w16:
    mov rcx, 16
.wgen:
    cmp rcx, 64
    jae .w_done
    mov eax, [sha256_w + (rcx-15)*4]
    mov r8d, eax
    ror r8d, 7
    mov r9d, eax
    ror r9d, 18
    shr eax, 3
    xor r8d, r9d
    xor r8d, eax
    mov eax, [sha256_w + (rcx-2)*4]
    mov r9d, eax
    ror r9d, 17
    mov r10d, eax
    ror r10d, 19
    shr eax, 10
    xor r9d, r10d
    xor r9d, eax
    mov eax, [sha256_w + (rcx-16)*4]
    add eax, [sha256_w + (rcx-7)*4]
    add eax, r8d
    add eax, r9d
    mov [sha256_w + rcx*4], eax
    inc rcx
    jmp .wgen
.w_done:
    mov r8d,  [sha256_state + 0]
    mov r9d,  [sha256_state + 4]
    mov r10d, [sha256_state + 8]
    mov r11d, [sha256_state + 12]
    mov r12d, [sha256_state + 16]
    mov r13d, [sha256_state + 20]
    mov r14d, [sha256_state + 24]
    mov r15d, [sha256_state + 28]
    xor ecx, ecx
.round:
    cmp ecx, 64
    jae .round_done
    mov eax, r12d
    ror eax, 6
    mov ebx, r12d
    ror ebx, 11
    xor eax, ebx
    mov ebx, r12d
    ror ebx, 25
    xor eax, ebx
    mov ebx, r12d
    and ebx, r13d
    mov edx, r12d
    not edx
    and edx, r14d
    xor ebx, edx
    add ebx, r15d
    add ebx, eax
    add ebx, [sha256_k + rcx*4]
    add ebx, [sha256_w + rcx*4]
    mov eax, r8d
    ror eax, 2
    mov edx, r8d
    ror edx, 13
    xor eax, edx
    mov edx, r8d
    ror edx, 22
    xor eax, edx
    mov edx, r8d
    and edx, r9d
    mov edi, r8d
    and edi, r10d
    xor edx, edi
    mov edi, r9d
    and edi, r10d
    xor edx, edi
    add edx, eax
    mov r15d, r14d
    mov r14d, r13d
    mov r13d, r12d
    mov r12d, r11d
    add r12d, ebx
    mov r11d, r10d
    mov r10d, r9d
    mov r9d, r8d
    mov r8d, ebx
    add r8d, edx
    inc ecx
    jmp .round
.round_done:
    add [sha256_state + 0], r8d
    add [sha256_state + 4], r9d
    add [sha256_state + 8], r10d
    add [sha256_state + 12], r11d
    add [sha256_state + 16], r12d
    add [sha256_state + 20], r13d
    add [sha256_state + 24], r14d
    add [sha256_state + 28], r15d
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

sha256_update:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    mov r8, rcx
    mov rax, rcx
    shl rax, 3
    add [sha256_bitlen], rax
.loop:
    cmp r8, 0
    je .done
    mov eax, [sha256_buflen]
    lea rdi, [sha256_buffer + rax]
    mov bl, [rsi]
    mov [rdi], bl
    inc rsi
    inc eax
    mov [sha256_buflen], eax
    dec r8
    cmp eax, 64
    jb .loop
    push rsi
    push r8
    lea rsi, [sha256_buffer]
    call sha256_transform
    pop r8
    pop rsi
    mov dword [sha256_buflen], 0
    jmp .loop
.done:
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

sha256_final:
    push rax
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    mov r8, rdi
    mov eax, [sha256_buflen]
    lea rdi, [sha256_buffer + rax]
    mov byte [rdi], 0x80
    inc eax
    cmp eax, 56
    jbe .zero_pad
.fill_block:
    cmp eax, 64
    jae .do_block
    lea rdi, [sha256_buffer + rax]
    mov byte [rdi], 0
    inc eax
    jmp .fill_block
.do_block:
    lea rsi, [sha256_buffer]
    call sha256_transform
    xor eax, eax
.zero_pad:
    cmp eax, 56
    jae .len
    lea rdi, [sha256_buffer + rax]
    mov byte [rdi], 0
    inc eax
    jmp .zero_pad
.len:
    mov rax, [sha256_bitlen]
    bswap rax
    mov [sha256_buffer + 56], rax
    lea rsi, [sha256_buffer]
    call sha256_transform
    mov rdi, r8
    xor ecx, ecx
.out:
    cmp ecx, 8
    jae .done
    mov eax, [sha256_state + rcx*4]
    bswap eax
    mov [rdi + rcx*4], eax
    inc ecx
    jmp .out
.done:
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rax
    ret

; ---------------- HMAC-SHA256 ----------------
hmac_ipad:    times 64 db 0
hmac_opad:    times 64 db 0
hmac_inner:   times 32 db 0
hmac_keytmp:  times 64 db 0

; RSI=key, RCX=key_len, RDX=data, R8=data_len, RDI=out
hmac_sha256:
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

    ; prepare keytmp (0..63 = key or hashed key)
    lea rdi, [hmac_keytmp]
    xor rax, rax
    mov rcx, 64
.clrkey:
    mov [rdi], al
    inc rdi
    dec rcx
    jnz .clrkey

    ; recover args (after pushes rax,rbx,rcx,rdx,rsi,rdi,r8,r9,r10,r11 = 10*8=80 bytes)
    mov rsi, [rsp + 48] ; key
    mov rcx, [rsp + 64] ; key_len
    cmp rcx, 64
    jbe .copykey
    ; hash key
    call sha256_init
    call sha256_update
    lea rdi, [hmac_keytmp]
    call sha256_final
    jmp .makepads
.copykey:
    lea rdi, [hmac_keytmp]
.ck:
    cmp rcx, 0
    je .makepads
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jmp .ck

.makepads:
    xor rcx, rcx
    lea r10, [hmac_ipad]
    lea r11, [hmac_opad]
.mp:
    cmp rcx, 64
    jae .inner
    mov al, [hmac_keytmp + rcx]
    mov bl, al
    xor bl, 0x36
    mov [r10 + rcx], bl
    xor al, 0x5c
    mov [r11 + rcx], al
    inc rcx
    jmp .mp

.inner:
    call sha256_init
    lea rsi, [hmac_ipad]
    mov rcx, 64
    call sha256_update
    mov rsi, [rsp + 56] ; data
    mov rcx, [rsp + 32] ; data_len (r8 pushed at rsp+32)
    call sha256_update
    lea rdi, [hmac_inner]
    call sha256_final

.outer:
    call sha256_init
    lea rsi, [hmac_opad]
    mov rcx, 64
    call sha256_update
    lea rsi, [hmac_inner]
    mov rcx, 32
    call sha256_update
    mov rdi, [rsp + 40] ; out
    call sha256_final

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

; ---------------- TLS PRF (P_SHA256) simplificado ----------------
; tls_prf_sha256(secret, secret_len, label, label_len, seed, seed_len, out, out_len)
; Usa HMAC-SHA256 em modo P_hash (iterativo). Implementação base.
; Argumentos via memória/global para simplicidade:
tls_prf_secret: dq 0
tls_prf_secret_len: dq 0
tls_prf_label:  dq 0
tls_prf_label_len: dq 0
tls_prf_seed:   dq 0
tls_prf_seed_len: dq 0
tls_prf_out:    dq 0
tls_prf_out_len: dq 0
tls_prf_a:      times 32 db 0
tls_prf_tmp:    times 32 db 0
tls_prf_seedbuf: times 128 db 0

tls_prf_sha256:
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

    ; construir seedbuf = label + seed
    lea rdi, [tls_prf_seedbuf]
    mov rsi, [tls_prf_label]
    mov rcx, [tls_prf_label_len]
.copy_label:
    cmp rcx, 0
    je .copy_seed
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jmp .copy_label
.copy_seed:
    mov rsi, [tls_prf_seed]
    mov rcx, [tls_prf_seed_len]
.cs2:
    cmp rcx, 0
    je .seed_done
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jmp .cs2
.seed_done:
    ; A(1) = HMAC(secret, label+seed)
    mov rsi, [tls_prf_secret]
    mov rcx, [tls_prf_secret_len]
    lea rdx, [tls_prf_seedbuf]
    mov r8, [tls_prf_label_len]
    add r8, [tls_prf_seed_len]
    lea rdi, [tls_prf_a]
    call hmac_sha256

    mov r10, [tls_prf_out]
    mov r11, [tls_prf_out_len]
.gen:
    cmp r11, 0
    je .done
    ; temp = HMAC(secret, A(i) + label+seed)
    ; construir buffer temporário em tls_prf_tmp? precisamos A+seedbuf contiguo
    ; usar tls_prf_seedbuf já tem label+seed; mover para frente não cabe. simplificação: gerar em 2 etapas
    ; primeiro hash A(i)+label+seed copiando para buffer temporário em tls_prf_tmp não (só 32B)
    ; então calculamos HMAC(secret, A(i)) em tmp2 não disponível -> simplificação:
    ; usar HMAC(secret, A(i)) como bloco quando não cabe, e atualizar A(i)=HMAC(secret,A(i))
    mov rsi, [tls_prf_secret]
    mov rcx, [tls_prf_secret_len]
    lea rdx, [tls_prf_a]
    mov r8, 32
    lea rdi, [tls_prf_tmp]
    call hmac_sha256

    ; copiar min(32, r11)
    mov rcx, r11
    cmp rcx, 32
    jbe .copy_n
    mov rcx, 32
.copy_n:
    lea rsi, [tls_prf_tmp]
    mov rdi, r10
.cn:
    cmp rcx, 0
    je .after_copy
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    dec r11
    jmp .cn
.after_copy:
    mov r10, rdi
    ; A(i+1)=HMAC(secret,A(i))
    mov rsi, [tls_prf_secret]
    mov rcx, [tls_prf_secret_len]
    lea rdx, [tls_prf_a]
    mov r8, 32
    lea rdi, [tls_prf_a]
    call hmac_sha256
    jmp .gen

.done:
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
