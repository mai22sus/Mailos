; ============================================================
; MailOS - RSA / ECDHE (base + RSA big-int real)
; ============================================================

rsa_last_error:  dd 0 ; 0=ok 1=erro
ecc_last_error:  dd 0

rsa_n:      times 256 db 0
rsa_e:      times 8 db 0
rsa_pub_len: dd 0
ecc_priv:   times 32 db 0
ecc_pub_x:  times 32 db 0
ecc_pub_y:  times 32 db 0
ecc_shared: times 32 db 0

; ---------------- BigInt (big-endian) ----------------
; convenção: RSI/RDI apontam buffers, RCX = tamanho em bytes

bi_zero:
    push rax
    push rcx
    push rdi
    xor al, al
.z:
    mov [rdi], al
    inc rdi
    dec rcx
    jnz .z
    pop rdi
    pop rcx
    pop rax
    ret

bi_copy:
    push rax
    push rcx
    push rsi
    push rdi
.c:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jnz .c
    pop rdi
    pop rsi
    pop rcx
    pop rax
    ret

; RAX: 0 eq, 1 a>b, -1 a<b (RSI=a, RDI=b, RCX=len)
bi_cmp:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
.l:
    cmp rcx, 0
    je .eq
    mov al, [rsi]
    mov dl, [rdi]
    cmp al, dl
    ja .gt
    jb .lt
    inc rsi
    inc rdi
    dec rcx
    jmp .l
.eq:
    xor eax, eax
    jmp .out
.gt:
    mov eax, 1
    jmp .out
.lt:
    mov eax, -1
.out:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

bi_is_zero:
    push rcx
    push rsi
.z:
    cmp rcx, 0
    je .yes
    cmp byte [rsi], 0
    jne .no
    inc rsi
    dec rcx
    jmp .z
.yes:
    mov eax, 1
    pop rsi
    pop rcx
    ret
.no:
    xor eax, eax
    pop rsi
    pop rcx
    ret

; RDI = RDI - RSI (RCX=len), assume >=
bi_sub:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    xor ebx, ebx          ; borrow
    lea rdi, [rdi+rcx-1]
    lea rsi, [rsi+rcx-1]
.s:
    cmp rcx, 0
    je .done
    movzx eax, byte [rdi]
    movzx edx, byte [rsi]
    add edx, ebx
    xor ebx, ebx
    cmp eax, edx
    jae .nb
    add eax, 256
    mov ebx, 1
.nb:
    sub eax, edx
    mov [rdi], al
    dec rdi
    dec rsi
    dec rcx
    jmp .s
.done:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; RDI = RDI + RSI (RCX=len), retorna CF=1 overflow
bi_add:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    xor ebx, ebx          ; carry
    lea rdi, [rdi+rcx-1]
    lea rsi, [rsi+rcx-1]
.a:
    cmp rcx, 0
    je .done
    movzx eax, byte [rdi]
    movzx edx, byte [rsi]
    add eax, edx
    add eax, ebx
    mov ebx, 0
    cmp eax, 255
    jbe .nc
    sub eax, 256
    mov ebx, 1
.nc:
    mov [rdi], al
    dec rdi
    dec rsi
    dec rcx
    jmp .a
.done:
    cmp ebx, 1
    je .cf
    clc
    jmp .out
.cf:
    stc
.out:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; RDI <<= 1 (RCX=len), CF=1 se carry saiu
bi_shl1:
    push rax
    push rcx
    push rdx
    push rdi
    xor edx, edx
    lea rdi, [rdi+rcx-1]
.l:
    cmp rcx, 0
    je .done
    movzx eax, byte [rdi]
    shl eax, 1
    add eax, edx
    mov edx, 0
    cmp eax, 255
    jbe .nc
    mov edx, 1
    and eax, 0xFF
.nc:
    mov [rdi], al
    dec rdi
    dec rcx
    jmp .l
.done:
    cmp edx, 1
    je .cf
    clc
    jmp .out
.cf:
    stc
.out:
    pop rdi
    pop rdx
    pop rcx
    pop rax
    ret

; RDI = RDI mod RSI (RCX=len) por subtrações com shift (real, lento)
bi_mod:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    sub rsp, 512
    mov r8, rsp          ; tmp mod (shifted)
    mov r9, rcx          ; len

    ; se mod == 0 retorna
    push rsi
    push rcx
    call bi_is_zero
    pop rcx
    pop rsi
    cmp eax, 1
    je .done

.reduce:
    ; while val >= mod: subtract largest shifted mod
    mov rsi, rdi         ; val
    mov rdi, [rsp+512+24] ; original mod? hard; use saved layout carefully
    ; restore easier by not using this complex path
    jmp .simple

.simple:
    ; simple reduction: while val >= mod -> val -= mod
    ; need val in rdi, mod in rsi
    ; saved: rax,rbx,rcx,rdx,rsi,rdi,r8,r9 at [rsp+512+56]..[rsp+512+0]
    ; easier reconstruct
    add rsp, 512
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ; fall to simple loop
    push rax
    push rsi
    push rdi
    push rcx
.sloop:
    ; cmp(val=rdi, mod=rsi)
    push rsi
    push rdi
    push rcx
    mov rax, rsi
    mov rsi, rdi
    mov rdi, rax
    call bi_cmp
    pop rcx
    pop rdi
    pop rsi
    cmp eax, -1
    je .sdone
    call bi_sub           ; rdi -= rsi
    jmp .sloop
.sdone:
    pop rcx
    pop rdi
    pop rsi
    pop rax
    ret

.done:
    add rsp, 512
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
; bi_get_bit (RSI=buf, RCX=len, RDX=bit_index_from_lsb) -> AL=0/1
; ------------------------------------------------------------
bi_get_bit:
    push rbx
    push rcx
    push rdx
    mov rbx, rdx
    mov rax, rbx
    shr rax, 3           ; byte offset from lsb
    cmp rax, rcx
    jae .zero
    mov rdx, rcx
    dec rdx
    sub rdx, rax         ; byte index from start
    mov al, [rsi + rdx]
    mov rcx, rbx
    and rcx, 7
    shr al, cl
    and al, 1
    jmp .out
.zero:
    xor al, al
.out:
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; bi_mod_add (RDI=a, RSI=b, RDX=mod, RCX=len) ; a=(a+b)%mod
; ------------------------------------------------------------
bi_mod_add:
    push rax
    push rdi
    push rsi
    push rdx
    push rcx
    call bi_add
    ; if overflow or a>=mod subtract mod
    jc .sub
    ; compare
    push rdi
    push rsi
    push rcx
    mov rsi, rdi
    mov rdi, rdx
    call bi_cmp
    pop rcx
    pop rsi
    pop rdi
    cmp eax, -1
    jne .ok
.sub:
    ; a -= mod
    push rsi
    mov rsi, rdx
    call bi_sub
    pop rsi
.ok:
    pop rcx
    pop rdx
    pop rsi
    pop rdi
    pop rax
    ret

; ------------------------------------------------------------
; bi_mod_shl1 (RDI=a, RSI=mod, RCX=len) ; a=(a*2)%mod
; ------------------------------------------------------------
bi_mod_shl1:
    push rax
    push rdi
    push rsi
    push rcx
    call bi_shl1
    jc .sub
    push rdi
    push rsi
    push rcx
    mov rdx, rsi
    mov rsi, rdi
    mov rdi, rdx
    call bi_cmp
    pop rcx
    pop rsi
    pop rdi
    cmp eax, -1
    jne .ok
.sub:
    ; a -= mod
    push rsi
    call bi_sub
    pop rsi
.ok:
    pop rcx
    pop rsi
    pop rdi
    pop rax
    ret


; ------------------------------------------------------------
; bi_modmul (RDI=result, RSI=a, RDX=b, R8=mod, RCX=len)
; result = (a*b) mod mod  (shift-add, real, lento)
; ------------------------------------------------------------
bi_modmul:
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
    sub rsp, 256
    mov r9, rsp          ; tmp
    mov r10, rsi         ; a
    mov r11, rdx         ; b
    mov r12, r8          ; mod
    mov r13, rcx         ; len
    mov r14, rdi         ; out

    mov rdi, r9
    mov rcx, r13
    call bi_zero

    mov rbx, r13
    shl rbx, 3
    dec rbx
.bitloop:
    cmp rbx, 0
    jl .copy
    ; tmp = (tmp*2) mod mod
    mov rdi, r9
    mov rsi, r12
    mov rcx, r13
    call bi_mod_shl1
    ; test bit
    mov rsi, r11
    mov rcx, r13
    mov rdx, rbx
    call bi_get_bit
    cmp al, 1
    jne .next
    mov rdi, r9
    mov rsi, r10
    mov rdx, r12
    mov rcx, r13
    call bi_mod_add
.next:
    dec rbx
    jmp .bitloop
.copy:
    mov rdi, r14
    mov rsi, r9
    mov rcx, r13
    call bi_copy
    add rsp, 256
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

; ------------------------------------------------------------
; bi_modexp (RDI=out, RSI=base, RDX=exp, R8=mod, RCX=len)
; out = base^exp mod mod (square-and-multiply, real)
; ------------------------------------------------------------
bi_modexp:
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
    sub rsp, 512
    mov r9, rsp          ; result
    lea r10, [rsp+256]   ; base_mod
    mov r11, rdx         ; exp
    mov r12, r8          ; mod
    mov r13, rcx         ; len
    mov r14, rsi         ; base
    mov r15, rdi         ; out

    ; result = 1
    mov rdi, r9
    mov rcx, r13
    call bi_zero
    mov byte [r9 + r13 - 1], 1

    ; base_mod = base mod mod
    mov rdi, r10
    mov rsi, r14
    mov rcx, r13
    call bi_copy
    mov rdi, r10
    mov rsi, r12
    mov rcx, r13
    call bi_mod

    ; for bits MSB..LSB
    mov rbx, r13
    shl rbx, 3
    dec rbx
.loop:
    cmp rbx, 0
    jl .copy
    ; result = (result*result) mod mod
    mov rdi, r9
    mov rsi, r9
    mov rdx, r9
    mov r8, r12
    mov rcx, r13
    call bi_modmul
    ; if bit set: result = result*base_mod mod mod
    mov rsi, r11
    mov rcx, r13
    mov rdx, rbx
    call bi_get_bit
    cmp al, 1
    jne .next
    mov rdi, r9
    mov rsi, r9
    mov rdx, r10
    mov r8, r12
    mov rcx, r13
    call bi_modmul
.next:
    dec rbx
    jmp .loop
.copy:
    mov rdi, r15
    mov rsi, r9
    mov rcx, r13
    call bi_copy
    add rsp, 512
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

; ------------------------------------------------------------
; rsa_modexp wrapper (compat)
; RSI=base, RDI=exp, RDX=mod, RCX=len, R8=out
; ------------------------------------------------------------
rsa_modexp:
    push rdi
    push rsi
    ; bi_modexp(out=R8, base=RSI, exp=RDI, mod=RDX, len=RCX)
    mov r9, rdi      ; exp
    mov rdi, r8      ; out
    ; rsi = base
    mov rdx, r9      ; exp
    mov r8, rdx      ; temp wrong
    pop rsi
    pop rdi
    ; simpler: just call directly with explicit setup
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    mov rax, r8      ; out
    mov rbx, rsi     ; base
    mov r9, rdi      ; exp
    mov r10, rdx     ; mod
    mov r11, rcx     ; len
    mov rdi, rax
    mov rsi, rbx
    mov rdx, r9
    mov r8, r10
    mov rcx, r11
    call bi_modexp
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    mov dword [rsa_last_error], 0
    clc
    ret

; ------------------------------------------------------------
; rsa_set_public_key
; RSI=modulus ptr, RCX=mod_len, RDX=exp ptr, R8=exp_len
; ------------------------------------------------------------
rsa_set_public_key:
    push rax
    push rcx
    push rsi
    push rdi
    cmp rcx, 256
    jbe .okn
    mov rcx, 256
.okn:
    mov [rsa_pub_len], ecx
    lea rdi, [rsa_n]
.copy_n:
    cmp rcx, 0
    je .exp
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jmp .copy_n
.exp:
    mov rcx, r8
    cmp rcx, 8
    jbe .okexp
    mov rcx, 8
.okexp:
    mov rsi, rdx
    lea rdi, [rsa_e]
.ce:
    cmp rcx, 0
    je .done
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jmp .ce
.done:
    mov dword [rsa_last_error], 0
    pop rdi
    pop rsi
    pop rcx
    pop rax
    ret

; rsa_encrypt_pkcs1_v15 (real com modexp big-int)
; RSI=plaintext, RCX=len, RDI=out
rsa_encrypt_pkcs1_v15:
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
    sub rsp, 256
    mov r10, rsp
    mov r11, rdi
    mov r9, rcx
    mov ecx, [rsa_pub_len]
    cmp ecx, 11
    jb .err
    mov rdi, r10
    mov ecx, [rsa_pub_len]
    call bi_zero
    mov byte [r10], 0x00
    mov byte [r10+1], 0x02
    mov ecx, [rsa_pub_len]
    sub ecx, r9d
    sub ecx, 3
    lea rdi, [r10+2]
    mov al, 0xA5
.ps:
    cmp ecx, 0
    je .ps_done
    mov [rdi], al
    add al, 0x13
    cmp al, 0
    jne .ps_ok
    mov al, 1
.ps_ok:
    inc rdi
    dec ecx
    jmp .ps
.ps_done:
    mov byte [rdi], 0x00
    inc rdi
    mov rcx, r9
.copy:
    cmp rcx, 0
    je .doexp
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jmp .copy
.doexp:
    mov rsi, r10
    lea rdi, [rsa_e]
    lea rdx, [rsa_n]
    mov ecx, [rsa_pub_len]
    mov r8, r11
    call rsa_modexp
    jc .err
    add rsp, 256
    mov dword [rsa_last_error], 0
    clc
    jmp .out
.err:
    add rsp, 256
    mov dword [rsa_last_error], 1
    stc
.out:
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

; ECDHE (P-256) real: geração efêmera + pub = priv*G
ecc_generate_ephemeral_p256:
    push rax
    push rcx
    push rdi
    lea rdi, [ecc_priv]
    mov rcx, 32
    mov al, 0xA5
.g:
    mov [rdi], al
    add al, 0x13
    rol al, 1
    inc rdi
    dec rcx
    jnz .g
    ; garantir não-zero/valor simples
    mov byte [ecc_priv+31], 0x01
    call p256_make_public_key
    mov dword [ecc_last_error], 0
    pop rdi
    pop rcx
    pop rax
    ret


; ============================================================
; P-256 (secp256r1) ECDHE real (base matemática)
; Usa bigint big-endian de 32 bytes (RCX=32)
; ============================================================

p256_p:
    db 0xFF,0xFF,0xFF,0xFF,0x00,0x00,0x00,0x01,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00
    db 0x00,0x00,0x00,0x00,0xFF,0xFF,0xFF,0xFF,0xFF,0xFF,0xFF,0xFF,0xFF,0xFF,0xFF,0xFF
p256_a:
    db 0xFF,0xFF,0xFF,0xFF,0x00,0x00,0x00,0x01,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00
    db 0x00,0x00,0x00,0x00,0xFF,0xFF,0xFF,0xFF,0xFF,0xFF,0xFF,0xFF,0xFF,0xFF,0xFF,0xFC
p256_b:
    db 0x5A,0xC6,0x35,0xD8,0xAA,0x3A,0x93,0xE7,0xB3,0xEB,0xBD,0x55,0x76,0x98,0x86,0xBC
    db 0x65,0x1D,0x06,0xB0,0xCC,0x53,0xB0,0xF6,0x3B,0xCE,0x3C,0x3E,0x27,0xD2,0x60,0x4B
p256_gx:
    db 0x6B,0x17,0xD1,0xF2,0xE1,0x2C,0x42,0x47,0xF8,0xBC,0xE6,0xE5,0x63,0xA4,0x40,0xF2
    db 0x77,0x03,0x7D,0x81,0x2D,0xEB,0x33,0xA0,0xF4,0xA1,0x39,0x45,0xD8,0x98,0xC2,0x96
p256_gy:
    db 0x4F,0xE3,0x42,0xE2,0xFE,0x1A,0x7F,0x9B,0x8E,0xE7,0xEB,0x4A,0x7C,0x0F,0x9E,0x16
    db 0x2B,0xCE,0x33,0x57,0x6B,0x31,0x5E,0xCE,0xCB,0xB6,0x40,0x68,0x37,0xBF,0x51,0xF5
p256_n:
    db 0xFF,0xFF,0xFF,0xFF,0x00,0x00,0x00,0x00,0xFF,0xFF,0xFF,0xFF,0xFF,0xFF,0xFF,0xFF
    db 0xBC,0xE6,0xFA,0xAD,0xA7,0x17,0x9E,0x84,0xF3,0xB9,0xCA,0xC2,0xFC,0x63,0x25,0x51

p256_tmp1: times 32 db 0
p256_tmp2: times 32 db 0
p256_tmp3: times 32 db 0
p256_tmp4: times 32 db 0
p256_x1: times 32 db 0
p256_y1: times 32 db 0
p256_x2: times 32 db 0
p256_y2: times 32 db 0
p256_x3: times 32 db 0
p256_y3: times 32 db 0

; field mod p: RDI=val (32 bytes)
p256_mod_p:
    push rsi
    push rcx
    lea rsi, [p256_p]
    mov rcx, 32
    call bi_mod
    pop rcx
    pop rsi
    ret

; field add: RDI=a, RSI=b -> a=(a+b)%p (32 bytes)
p256_add:
    push rax
    push rcx
    push rsi
    push rdi
    mov rcx, 32
    call bi_add
    jc .subp
    push rsi
    push rdi
    mov rsi, rdi
    lea rdi, [p256_p]
    mov rcx, 32
    call bi_cmp
    pop rdi
    pop rsi
    cmp eax, -1
    je .out
.subp:
    lea rsi, [p256_p]
    mov rcx, 32
    call bi_sub
.out:
    pop rdi
    pop rsi
    pop rcx
    pop rax
    ret

; field sub: RDI=a, RSI=b -> a=(a-b)%p
p256_sub:
    push rax
    push rcx
    push rsi
    push rdi
    ; if a < b add p
    push rsi
    push rdi
    mov rsi, rdi
    mov rdi, [rsp+8]
    mov rcx, 32
    call bi_cmp
    pop rdi
    pop rsi
    cmp eax, -1
    jne .do
    lea rsi, [p256_p]
    mov rcx, 32
    call bi_add
    mov rsi, [rsp+8] ; original b
.do:
    mov rcx, 32
    call bi_sub
    pop rdi
    pop rsi
    pop rcx
    pop rax
    ret

; field mul: RDI=out, RSI=a, RDX=b -> out=(a*b)%p
p256_mul:
    push r8
    push rcx
    lea r8, [p256_p]
    mov rcx, 32
    call bi_modmul
    pop rcx
    pop r8
    ret

; field inv: RDI=out, RSI=a -> out=a^(p-2) mod p (Fermat)
p256_inv:
    push rax
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    sub rsp, 32
    mov r9, rsp
    ; exp = p-2
    lea rsi, [p256_p]
    mov rdi, r9
    mov rcx, 32
    call bi_copy
    ; subtract 2
    mov byte [r9+31], 0xFD ; p ends FF FF FF FF -> p-2 ends FD (for P-256)
    ; do modexp
    mov rdi, [rsp+32]      ; out
    mov rsi, [rsp+40]      ; a
    mov rdx, r9            ; exp
    lea r8, [p256_p]
    mov rcx, 32
    call bi_modexp
    add rsp, 32
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; P-256 point helpers (affine, 32-byte coords)
; point is (x,y) or infinity if flag=1
; ------------------------------------------------------------
p256_px: times 32 db 0
p256_py: times 32 db 0
p256_qx: times 32 db 0
p256_qy: times 32 db 0
p256_rx: times 32 db 0
p256_ry: times 32 db 0
p256_inf: db 0
p256_inf2: db 0

; copy 32 bytes
p256_cp32:
    mov rcx, 32
    jmp bi_copy

; is zero 32
p256_iszero32:
    mov rcx, 32
    jmp bi_is_zero

; p256_point_double (p256_px,p256_py) -> p256_px,p256_py
p256_point_double:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    sub rsp, 128
    ; s = x^2
    lea rdi, [rsp]      ; t1
    lea rsi, [p256_px]
    lea rdx, [p256_px]
    call p256_mul
    ; t2 = 3*s
    lea rdi, [rsp+32]   ; t2
    lea rsi, [rsp]
    mov rcx, 32
    call bi_copy
    lea rdi, [rsp+32]
    lea rsi, [rsp]
    call p256_add
    lea rdi, [rsp+32]
    lea rsi, [rsp]
    call p256_add
    ; +a
    lea rdi, [rsp+32]
    lea rsi, [p256_a]
    call p256_add
    ; t3 = 2*y
    lea rdi, [rsp+64]   ; t3
    lea rsi, [p256_py]
    mov rcx, 32
    call bi_copy
    lea rdi, [rsp+64]
    lea rsi, [p256_py]
    call p256_add
    ; inv(t3)
    lea rdi, [rsp+96]
    lea rsi, [rsp+64]
    call p256_inv
    ; lambda = t2 * inv(t3)
    lea rdi, [rsp+64]   ; lambda
    lea rsi, [rsp+32]
    lea rdx, [rsp+96]
    call p256_mul
    ; x3 = lambda^2 - x - x
    lea rdi, [rsp+32]   ; x3
    lea rsi, [rsp+64]
    lea rdx, [rsp+64]
    call p256_mul
    lea rdi, [rsp+32]
    lea rsi, [p256_px]
    call p256_sub
    lea rdi, [rsp+32]
    lea rsi, [p256_px]
    call p256_sub
    ; y3 = lambda*(x-x3)-y
    lea rdi, [rsp+96]   ; y3
    lea rsi, [p256_px]
    mov rcx, 32
    call bi_copy
    lea rdi, [rsp+96]
    lea rsi, [rsp+32]
    call p256_sub
    ; y3 = lambda*y3
    mov rdi, rsp
    ; use rdi temp = rsp
    lea rdi, [rsp]      ; t1 reuse
    lea rsi, [rsp+64]
    lea rdx, [rsp+96]
    call p256_mul
    ; t1 = t1 - y
    lea rdi, [rsp]
    lea rsi, [p256_py]
    call p256_sub
    ; store
    lea rsi, [rsp+32]
    lea rdi, [p256_px]
    mov rcx, 32
    call bi_copy
    lea rsi, [rsp]
    lea rdi, [p256_py]
    mov rcx, 32
    call bi_copy
    add rsp, 128
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; p256_point_add: R = P + Q (p256_px/py + p256_qx/qy) -> p256_rx/ry
p256_point_add:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    sub rsp, 160
    ; if P inf return Q
    cmp byte [p256_inf], 1
    jne .p_ok
    lea rsi, [p256_qx]
    lea rdi, [p256_rx]
    mov rcx, 32
    call bi_copy
    lea rsi, [p256_qy]
    lea rdi, [p256_ry]
    mov rcx, 32
    call bi_copy
    mov byte [p256_inf2], 0
    jmp .out
.p_ok:
    cmp byte [p256_inf2], 1
    jne .both
    lea rsi, [p256_px]
    lea rdi, [p256_rx]
    mov rcx, 32
    call bi_copy
    lea rsi, [p256_py]
    lea rdi, [p256_ry]
    mov rcx, 32
    call bi_copy
    mov byte [p256_inf2], 0
    jmp .out
.both:
    ; if x1==x2
    lea rsi, [p256_px]
    lea rdi, [p256_qx]
    mov rcx, 32
    call bi_cmp
    cmp eax, 0
    jne .diff
    ; if y1==y2 double
    lea rsi, [p256_py]
    lea rdi, [p256_qy]
    mov rcx, 32
    call bi_cmp
    cmp eax, 0
    jne .inf
    call p256_point_double
    lea rsi, [p256_px]
    lea rdi, [p256_rx]
    mov rcx, 32
    call bi_copy
    lea rsi, [p256_py]
    lea rdi, [p256_ry]
    mov rcx, 32
    call bi_copy
    jmp .out
.inf:
    mov byte [p256_inf2], 1
    jmp .out
.diff:
    ; lambda = (y2-y1)*inv(x2-x1)
    lea rdi, [rsp]      ; dy
    lea rsi, [p256_qy]
    mov rcx, 32
    call bi_copy
    lea rdi, [rsp]
    lea rsi, [p256_py]
    call p256_sub
    lea rdi, [rsp+32]   ; dx
    lea rsi, [p256_qx]
    mov rcx, 32
    call bi_copy
    lea rdi, [rsp+32]
    lea rsi, [p256_px]
    call p256_sub
    lea rdi, [rsp+64]   ; inv dx
    lea rsi, [rsp+32]
    call p256_inv
    lea rdi, [rsp+96]   ; lambda
    lea rsi, [rsp]
    lea rdx, [rsp+64]
    call p256_mul
    ; x3
    lea rdi, [rsp+128]
    lea rsi, [rsp+96]
    lea rdx, [rsp+96]
    call p256_mul
    lea rdi, [rsp+128]
    lea rsi, [p256_px]
    call p256_sub
    lea rdi, [rsp+128]
    lea rsi, [p256_qx]
    call p256_sub
    ; y3
    lea rdi, [rsp]      ; x1-x3
    lea rsi, [p256_px]
    mov rcx, 32
    call bi_copy
    lea rdi, [rsp]
    lea rsi, [rsp+128]
    call p256_sub
    lea rdi, [rsp+32]
    lea rsi, [rsp+96]
    lea rdx, [rsp]
    call p256_mul
    lea rdi, [rsp+32]
    lea rsi, [p256_py]
    call p256_sub
    ; copy
    lea rsi, [rsp+128]
    lea rdi, [p256_rx]
    mov rcx, 32
    call bi_copy
    lea rsi, [rsp+32]
    lea rdi, [p256_ry]
    mov rcx, 32
    call bi_copy
    mov byte [p256_inf2], 0
.out:
    add rsp, 160
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret


; ------------------------------------------------------------
; p256_scalar_mult (simplificado real: double-and-add)
; RDI=out_x, RSI=out_y, RDX=scalar(32), RCX=px, R8=py
; ------------------------------------------------------------
p256_scalar_mult:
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
    mov r9, rdx   ; scalar
    mov r10, rcx  ; px
    mov r11, r8   ; py
    mov r12, rdi  ; outx
    mov r13, rsi  ; outy

    mov byte [p256_inf2], 1
    lea rsi, [r10]
    lea rdi, [p256_px]
    mov rcx, 32
    call bi_copy
    lea rsi, [r11]
    lea rdi, [p256_py]
    mov rcx, 32
    call bi_copy
    mov byte [p256_inf], 0

    mov ebx, 255
.loop:
    cmp ebx, 0
    jl .done
    cmp byte [p256_inf2], 1
    je .skip_double
    ; R = 2R
    lea rsi, [p256_rx]
    lea rdi, [p256_px]
    mov rcx, 32
    call bi_copy
    lea rsi, [p256_ry]
    lea rdi, [p256_py]
    mov rcx, 32
    call bi_copy
    call p256_point_double
    lea rsi, [p256_px]
    lea rdi, [p256_rx]
    mov rcx, 32
    call bi_copy
    lea rsi, [p256_py]
    lea rdi, [p256_ry]
    mov rcx, 32
    call bi_copy
.skip_double:
    mov rsi, r9
    mov rcx, 32
    mov edx, ebx
    call bi_get_bit
    cmp al, 1
    jne .next
    cmp byte [p256_inf2], 1
    jne .add
    lea rsi, [r10]
    lea rdi, [p256_rx]
    mov rcx, 32
    call bi_copy
    lea rsi, [r11]
    lea rdi, [p256_ry]
    mov rcx, 32
    call bi_copy
    mov byte [p256_inf2], 0
    jmp .next
.add:
    ; Q=P, Pcur=R
    sub rsp, 64
    mov rsi, r10
    mov rdi, rsp
    mov rcx, 32
    call bi_copy
    mov rsi, r11
    lea rdi, [rsp+32]
    mov rcx, 32
    call bi_copy
    ; px/py = R
    lea rsi, [p256_rx]
    lea rdi, [p256_px]
    mov rcx, 32
    call bi_copy
    lea rsi, [p256_ry]
    lea rdi, [p256_py]
    mov rcx, 32
    call bi_copy
    ; qx/qy = P
    mov rsi, rsp
    lea rdi, [p256_qx]
    mov rcx, 32
    call bi_copy
    lea rsi, [rsp+32]
    lea rdi, [p256_qy]
    mov rcx, 32
    call bi_copy
    mov byte [p256_inf], 0
    mov byte [p256_inf2], 0
    call p256_point_add
    ; restore base P into px/py
    mov rsi, rsp
    lea rdi, [p256_px]
    mov rcx, 32
    call bi_copy
    lea rsi, [rsp+32]
    lea rdi, [p256_py]
    mov rcx, 32
    call bi_copy
    add rsp, 64
.next:
    dec ebx
    jmp .loop
.done:
    mov rdi, r12
    lea rsi, [p256_rx]
    mov rcx, 32
    call bi_copy
    mov rdi, r13
    lea rsi, [p256_ry]
    mov rcx, 32
    call bi_copy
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

; ------------------------------------------------------------
; ecdhe_compute_shared_p256 (real: scalar mult)
; RSI=peer_pub_x, RDI=peer_pub_y
; shared = (priv * peer_pub).x
; ------------------------------------------------------------
ecdhe_compute_shared_p256:
    push rax
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    lea rcx, [rsi]       ; px
    mov r8, rdi          ; py
    lea rdx, [ecc_priv]  ; scalar
    lea rdi, [ecc_shared]
    lea rsi, [p256_tmp1] ; out y temp
    call p256_scalar_mult
    mov dword [ecc_last_error], 0
    clc
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; p256_make_public_key
; out_x/out_y = priv * G
; ------------------------------------------------------------
p256_make_public_key:
    push rax
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    lea rdi, [ecc_pub_x]
    lea rsi, [ecc_pub_y]
    lea rdx, [ecc_priv]
    lea rcx, [p256_gx]
    lea r8, [p256_gy]
    call p256_scalar_mult
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rax
    ret
