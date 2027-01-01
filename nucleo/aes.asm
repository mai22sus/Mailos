; ============================================================
; MailOS - AES-128 (CBC) base
; Implementação compacta para uso na camada TLS
; ============================================================

aes_sbox:
    db 0x63,0x7c,0x77,0x7b,0xf2,0x6b,0x6f,0xc5,0x30,0x01,0x67,0x2b,0xfe,0xd7,0xab,0x76
    db 0xca,0x82,0xc9,0x7d,0xfa,0x59,0x47,0xf0,0xad,0xd4,0xa2,0xaf,0x9c,0xa4,0x72,0xc0
    db 0xb7,0xfd,0x93,0x26,0x36,0x3f,0xf7,0xcc,0x34,0xa5,0xe5,0xf1,0x71,0xd8,0x31,0x15
    db 0x04,0xc7,0x23,0xc3,0x18,0x96,0x05,0x9a,0x07,0x12,0x80,0xe2,0xeb,0x27,0xb2,0x75
    db 0x09,0x83,0x2c,0x1a,0x1b,0x6e,0x5a,0xa0,0x52,0x3b,0xd6,0xb3,0x29,0xe3,0x2f,0x84
    db 0x53,0xd1,0x00,0xed,0x20,0xfc,0xb1,0x5b,0x6a,0xcb,0xbe,0x39,0x4a,0x4c,0x58,0xcf
    db 0xd0,0xef,0xaa,0xfb,0x43,0x4d,0x33,0x85,0x45,0xf9,0x02,0x7f,0x50,0x3c,0x9f,0xa8
    db 0x51,0xa3,0x40,0x8f,0x92,0x9d,0x38,0xf5,0xbc,0xb6,0xda,0x21,0x10,0xff,0xf3,0xd2
    db 0xcd,0x0c,0x13,0xec,0x5f,0x97,0x44,0x17,0xc4,0xa7,0x7e,0x3d,0x64,0x5d,0x19,0x73
    db 0x60,0x81,0x4f,0xdc,0x22,0x2a,0x90,0x88,0x46,0xee,0xb8,0x14,0xde,0x5e,0x0b,0xdb
    db 0xe0,0x32,0x3a,0x0a,0x49,0x06,0x24,0x5c,0xc2,0xd3,0xac,0x62,0x91,0x95,0xe4,0x79
    db 0xe7,0xc8,0x37,0x6d,0x8d,0xd5,0x4e,0xa9,0x6c,0x56,0xf4,0xea,0x65,0x7a,0xae,0x08
    db 0xba,0x78,0x25,0x2e,0x1c,0xa6,0xb4,0xc6,0xe8,0xdd,0x74,0x1f,0x4b,0xbd,0x8b,0x8a
    db 0x70,0x3e,0xb5,0x66,0x48,0x03,0xf6,0x0e,0x61,0x35,0x57,0xb9,0x86,0xc1,0x1d,0x9e
    db 0xe1,0xf8,0x98,0x11,0x69,0xd9,0x8e,0x94,0x9b,0x1e,0x87,0xe9,0xce,0x55,0x28,0xdf
    db 0x8c,0xa1,0x89,0x0d,0xbf,0xe6,0x42,0x68,0x41,0x99,0x2d,0x0f,0xb0,0x54,0xbb,0x16

aes_inv_sbox:
    db 0x52,0x09,0x6a,0xd5,0x30,0x36,0xa5,0x38,0xbf,0x40,0xa3,0x9e,0x81,0xf3,0xd7,0xfb
    db 0x7c,0xe3,0x39,0x82,0x9b,0x2f,0xff,0x87,0x34,0x8e,0x43,0x44,0xc4,0xde,0xe9,0xcb
    db 0x54,0x7b,0x94,0x32,0xa6,0xc2,0x23,0x3d,0xee,0x4c,0x95,0x0b,0x42,0xfa,0xc3,0x4e
    db 0x08,0x2e,0xa1,0x66,0x28,0xd9,0x24,0xb2,0x76,0x5b,0xa2,0x49,0x6d,0x8b,0xd1,0x25
    db 0x72,0xf8,0xf6,0x64,0x86,0x68,0x98,0x16,0xd4,0xa4,0x5c,0xcc,0x5d,0x65,0xb6,0x92
    db 0x6c,0x70,0x48,0x50,0xfd,0xed,0xb9,0xda,0x5e,0x15,0x46,0x57,0xa7,0x8d,0x9d,0x84
    db 0x90,0xd8,0xab,0x00,0x8c,0xbc,0xd3,0x0a,0xf7,0xe4,0x58,0x05,0xb8,0xb3,0x45,0x06
    db 0xd0,0x2c,0x1e,0x8f,0xca,0x3f,0x0f,0x02,0xc1,0xaf,0xbd,0x03,0x01,0x13,0x8a,0x6b
    db 0x3a,0x91,0x11,0x41,0x4f,0x67,0xdc,0xea,0x97,0xf2,0xcf,0xce,0xf0,0xb4,0xe6,0x73
    db 0x96,0xac,0x74,0x22,0xe7,0xad,0x35,0x85,0xe2,0xf9,0x37,0xe8,0x1c,0x75,0xdf,0x6e
    db 0x47,0xf1,0x1a,0x71,0x1d,0x29,0xc5,0x89,0x6f,0xb7,0x62,0x0e,0xaa,0x18,0xbe,0x1b
    db 0xfc,0x56,0x3e,0x4b,0xc6,0xd2,0x79,0x20,0x9a,0xdb,0xc0,0xfe,0x78,0xcd,0x5a,0xf4
    db 0x1f,0xdd,0xa8,0x33,0x88,0x07,0xc7,0x31,0xb1,0x12,0x10,0x59,0x27,0x80,0xec,0x5f
    db 0x60,0x51,0x7f,0xa9,0x19,0xb5,0x4a,0x0d,0x2d,0xe5,0x7a,0x9f,0x93,0xc9,0x9c,0xef
    db 0xa0,0xe0,0x3b,0x4d,0xae,0x2a,0xf5,0xb0,0xc8,0xeb,0xbb,0x3c,0x83,0x53,0x99,0x61
    db 0x17,0x2b,0x04,0x7e,0xba,0x77,0xd6,0x26,0xe1,0x69,0x14,0x63,0x55,0x21,0x0c,0x7d

aes_rcon:
    db 0x01,0x02,0x04,0x08,0x10,0x20,0x40,0x80,0x1b,0x36

aes_round_keys: times 176 db 0
aes_state:      times 16 db 0

; AES-128 key expansion
; RSI=key(16)
aes128_key_expand:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    ; copy key
    lea rdi, [aes_round_keys]
    mov rcx, 16
.kc:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jnz .kc

    mov ecx, 16          ; i
    mov edx, 0           ; rcon index
.expand:
    cmp ecx, 176
    jae .done
    ; temp = word[i-4]
    mov r8b,  [aes_round_keys + rcx - 4]
    mov r9b,  [aes_round_keys + rcx - 3]
    mov r10b, [aes_round_keys + rcx - 2]
    mov r11b, [aes_round_keys + rcx - 1]

    test ecx, 15
    jnz .no_core
    ; RotWord
    mov al, r9b
    mov bl, r10b
    mov dl, r11b
    mov r12b, r8b
    mov r8b, al
    mov r9b, bl
    mov r10b, dl
    mov r11b, r12b
    ; SubWord
    movzx eax, r8b
    mov r8b, [aes_sbox + rax]
    movzx eax, r9b
    mov r9b, [aes_sbox + rax]
    movzx eax, r10b
    mov r10b, [aes_sbox + rax]
    movzx eax, r11b
    mov r11b, [aes_sbox + rax]
    ; Rcon
    movzx eax, dl
    mov al, [aes_rcon + rax]
    xor r8b, al
    inc edx
.no_core:
    mov al, [aes_round_keys + rcx - 16]
    xor al, r8b
    mov [aes_round_keys + rcx], al
    mov al, [aes_round_keys + rcx - 15]
    xor al, r9b
    mov [aes_round_keys + rcx + 1], al
    mov al, [aes_round_keys + rcx - 14]
    xor al, r10b
    mov [aes_round_keys + rcx + 2], al
    mov al, [aes_round_keys + rcx - 13]
    xor al, r11b
    mov [aes_round_keys + rcx + 3], al
    add ecx, 4
    jmp .expand
.done:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; XOR state with round key (round in ECX)
aes_add_round_key:
    push rax
    push rcx
    push rsi
    push rdi
    shl ecx, 4
    xor eax, eax
.arl:
    cmp eax, 16
    jae .ar_done
    mov dl, [aes_round_keys + rcx + rax]
    xor [aes_state + rax], dl
    inc eax
    jmp .arl
.ar_done:
    pop rdi
    pop rsi
    pop rcx
    pop rax
    ret

aes_sub_bytes:
    push rax
    push rcx
    xor ecx, ecx
.sb:
    cmp ecx, 16
    jae .sb_done
    movzx eax, byte [aes_state + rcx]
    mov al, [aes_sbox + rax]
    mov [aes_state + rcx], al
    inc ecx
    jmp .sb
.sb_done:
    pop rcx
    pop rax
    ret

aes_shift_rows:
    push rax
    push rbx
    ; row 1: [1,5,9,13]
    mov al, [aes_state+1]
    mov bl, [aes_state+5]
    mov [aes_state+1], bl
    mov bl, [aes_state+9]
    mov [aes_state+5], bl
    mov bl, [aes_state+13]
    mov [aes_state+9], bl
    mov [aes_state+13], al
    ; row 2: [2,6,10,14]
    mov al, [aes_state+2]
    mov bl, [aes_state+10]
    mov [aes_state+2], bl
    mov [aes_state+10], al
    mov al, [aes_state+6]
    mov bl, [aes_state+14]
    mov [aes_state+6], bl
    mov [aes_state+14], al
    ; row 3: [3,7,11,15]
    mov al, [aes_state+15]
    mov bl, [aes_state+11]
    mov [aes_state+15], bl
    mov bl, [aes_state+7]
    mov [aes_state+11], bl
    mov bl, [aes_state+3]
    mov [aes_state+7], bl
    mov [aes_state+3], al
    pop rbx
    pop rax
    ret

; multiply by 2 in GF(2^8)
aes_xtime:
    ; al in/out
    shl al, 1
    jnc .xok
    xor al, 0x1b
.xok:
    ret

aes_mix_columns:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    xor ecx, ecx
.mc:
    cmp ecx, 4
    jae .mc_done
    mov esi, ecx
    shl esi, 2
    mov al, [aes_state + rsi]
    mov bl, [aes_state + rsi + 1]
    mov dl, [aes_state + rsi + 2]
    mov r13b, [aes_state + rsi + 3]
    ; a'=2a^3b^c^d etc (simplificado)
    mov r8b, al
    xor r8b, bl
    xor r8b, dl
    xor r8b, r13b
    ; col0
    mov r9b, al
    xor r9b, bl
    mov al, r9b
    call aes_xtime
    xor al, r8b
    xor al, [aes_state + rsi]
    mov r10b, al
    ; col1
    mov r9b, bl
    xor r9b, dl
    mov al, r9b
    call aes_xtime
    xor al, r8b
    xor al, [aes_state + rsi + 1]
    mov r11b, al
    ; col2
    mov r9b, dl
    xor r9b, r13b
    mov al, r9b
    call aes_xtime
    xor al, r8b
    xor al, [aes_state + rsi + 2]
    mov r12b, al
    ; col3
    mov r9b, r13b
    xor r9b, [aes_state + rsi]
    mov al, r9b
    call aes_xtime
    xor al, r8b
    xor al, [aes_state + rsi + 3]
    mov [aes_state + rsi], r10b
    mov [aes_state + rsi + 1], r11b
    mov [aes_state + rsi + 2], r12b
    mov [aes_state + rsi + 3], al
    inc ecx
    jmp .mc
.mc_done:
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; AES-128 encrypt block
; RSI=input(16), RDI=output(16), RDX=key(16)
aes128_encrypt_block:
    push rax
    push rcx
    push rsi
    push rdi
    push rdx
    ; key expand
    mov rsi, rdx
    call aes128_key_expand
    ; copy input to state
    pop rdx
    pop rdi
    pop rsi
    push rsi
    push rdi
    push rdx
    mov rcx, 16
.cin:
    mov al, [rsi]
    mov [aes_state + rcx - 16 + 16 - 16], al ; no-op confusion avoided below
    inc rsi
    loop .cin
    ; fix copy properly
    pop rdx
    pop rdi
    pop rsi
    push rsi
    push rdi
    push rdx
    lea rdi, [aes_state]
    mov rcx, 16
.copy_in:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jnz .copy_in

    xor ecx, ecx
    call aes_add_round_key
    mov ecx, 1
.rounds:
    cmp ecx, 10
    jae .last
    push rcx
    call aes_sub_bytes
    call aes_shift_rows
    call aes_mix_columns
    pop rcx
    call aes_add_round_key
    inc ecx
    jmp .rounds
.last:
    call aes_sub_bytes
    call aes_shift_rows
    mov ecx, 10
    call aes_add_round_key

    ; output
    pop rdx
    pop rdi
    pop rsi
    lea rsi, [aes_state]
    mov rcx, 16
.copy_out:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jnz .copy_out
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; AES-128 decrypt helpers
; ------------------------------------------------------------
aes_inv_shift_rows:
    push rax
    push rbx
    ; row 1 inverse
    mov al, [aes_state+13]
    mov bl, [aes_state+9]
    mov [aes_state+13], bl
    mov bl, [aes_state+5]
    mov [aes_state+9], bl
    mov bl, [aes_state+1]
    mov [aes_state+5], bl
    mov [aes_state+1], al
    ; row 2 same
    mov al, [aes_state+2]
    mov bl, [aes_state+10]
    mov [aes_state+2], bl
    mov [aes_state+10], al
    mov al, [aes_state+6]
    mov bl, [aes_state+14]
    mov [aes_state+6], bl
    mov [aes_state+14], al
    ; row 3 inverse
    mov al, [aes_state+3]
    mov bl, [aes_state+7]
    mov [aes_state+3], bl
    mov bl, [aes_state+11]
    mov [aes_state+7], bl
    mov bl, [aes_state+15]
    mov [aes_state+11], bl
    mov [aes_state+15], al
    pop rbx
    pop rax
    ret

aes_inv_sub_bytes:
    push rax
    push rcx
    xor ecx, ecx
.isb:
    cmp ecx, 16
    jae .isb_done
    movzx eax, byte [aes_state + rcx]
    mov al, [aes_inv_sbox + rax]
    mov [aes_state + rcx], al
    inc ecx
    jmp .isb
.isb_done:
    pop rcx
    pop rax
    ret

; gf mul by 9,b,d,e for InvMixColumns
aes_mul_gf:
    ; al=value, bl=factor(9,b,d,e) -> al
    push rcx
    push rdx
    mov dl, al
    xor al, al
    mov cl, 8
.mg:
    test bl, 1
    jz .mg_nox
    xor al, dl
.mg_nox:
    ; xtime dl
    shl dl, 1
    jnc .mg_nc
    xor dl, 0x1b
.mg_nc:
    shr bl, 1
    dec cl
    jnz .mg
    pop rdx
    pop rcx
    ret

aes_inv_mix_columns:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push r8
    push r9
    push r10
    push r11
    xor ecx, ecx
.imc:
    cmp ecx, 4
    jae .imc_done
    mov esi, ecx
    shl esi, 2
    mov r8b, [aes_state + rsi]
    mov r9b, [aes_state + rsi + 1]
    mov r10b,[aes_state + rsi + 2]
    mov r11b,[aes_state + rsi + 3]

    ; a = 0e*r8 ^ 0b*r9 ^ 0d*r10 ^ 09*r11
    mov al, r8b
    mov bl, 0x0e
    call aes_mul_gf
    mov dl, al
    mov al, r9b
    mov bl, 0x0b
    call aes_mul_gf
    xor dl, al
    mov al, r10b
    mov bl, 0x0d
    call aes_mul_gf
    xor dl, al
    mov al, r11b
    mov bl, 0x09
    call aes_mul_gf
    xor dl, al
    mov [aes_state + rsi], dl

    mov al, r8b
    mov bl, 0x09
    call aes_mul_gf
    mov dl, al
    mov al, r9b
    mov bl, 0x0e
    call aes_mul_gf
    xor dl, al
    mov al, r10b
    mov bl, 0x0b
    call aes_mul_gf
    xor dl, al
    mov al, r11b
    mov bl, 0x0d
    call aes_mul_gf
    xor dl, al
    mov [aes_state + rsi + 1], dl

    mov al, r8b
    mov bl, 0x0d
    call aes_mul_gf
    mov dl, al
    mov al, r9b
    mov bl, 0x09
    call aes_mul_gf
    xor dl, al
    mov al, r10b
    mov bl, 0x0e
    call aes_mul_gf
    xor dl, al
    mov al, r11b
    mov bl, 0x0b
    call aes_mul_gf
    xor dl, al
    mov [aes_state + rsi + 2], dl

    mov al, r8b
    mov bl, 0x0b
    call aes_mul_gf
    mov dl, al
    mov al, r9b
    mov bl, 0x0d
    call aes_mul_gf
    xor dl, al
    mov al, r10b
    mov bl, 0x09
    call aes_mul_gf
    xor dl, al
    mov al, r11b
    mov bl, 0x0e
    call aes_mul_gf
    xor dl, al
    mov [aes_state + rsi + 3], dl

    inc ecx
    jmp .imc
.imc_done:
    pop r11
    pop r10
    pop r9
    pop r8
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; AES-128 decrypt block
; RSI=input, RDI=output, RDX=key
aes128_decrypt_block:
    push rax
    push rcx
    push rsi
    push rdi
    push rdx
    mov rsi, rdx
    call aes128_key_expand
    pop rdx
    pop rdi
    pop rsi
    push rsi
    push rdi
    push rdx
    lea rdi, [aes_state]
    mov rcx, 16
.copy_in:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jnz .copy_in

    mov ecx, 10
    call aes_add_round_key
    mov ecx, 9
.rounds:
    cmp ecx, 0
    je .last
    push rcx
    call aes_inv_shift_rows
    call aes_inv_sub_bytes
    pop rcx
    call aes_add_round_key
    push rcx
    call aes_inv_mix_columns
    pop rcx
    dec ecx
    jmp .rounds
.last:
    call aes_inv_shift_rows
    call aes_inv_sub_bytes
    xor ecx, ecx
    call aes_add_round_key

    pop rdx
    pop rdi
    pop rsi
    lea rsi, [aes_state]
    mov rcx, 16
.copy_out:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jnz .copy_out
    pop rcx
    pop rax
    ret

; AES-128-CBC encrypt
; RSI=in, RDI=out, RDX=key, RCX=len(16 múltiplo), R8=iv
aes128_cbc_encrypt:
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
    mov r10, rsi
    mov r11, rdi
    mov r9, rcx
    ; copy iv to ivbuf
    mov rsi, r8
    lea rdi, [aes_cbc_iv]
    mov rcx, 16
.civ:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jnz .civ
.blk:
    cmp r9, 0
    je .done
    ; xor block with iv
    xor rcx, rcx
.xor:
    cmp rcx, 16
    jae .enc
    mov al, [r10 + rcx]
    xor al, [aes_cbc_iv + rcx]
    mov [aes_cbc_tmp + rcx], al
    inc rcx
    jmp .xor
.enc:
    lea rsi, [aes_cbc_tmp]
    mov rdi, r11
    mov rdx, [rsp + 48] ; key (pushed at 6th from start: rax,rbx,rcx,rdx,rsi,rdi,r8,r9,r10,r11 => rdx at rsp+56)
    ; easier: just use rbx saved? not saved; use stack offset carefully
    ; correct offset: after 10 pushes (80 bytes), rdx is at rsp+56
    mov rdx, [rsp + 56]
    call aes128_encrypt_block
    ; iv = out
    mov rsi, r11
    lea rdi, [aes_cbc_iv]
    mov rcx, 16
.uiv:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jnz .uiv
    add r10, 16
    add r11, 16
    sub r9, 16
    jmp .blk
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

aes_cbc_iv:  times 16 db 0
aes_cbc_tmp: times 16 db 0

; AES-128-CBC decrypt
; RSI=in, RDI=out, RDX=key, RCX=len(16 múltiplo), R8=iv
aes128_cbc_decrypt:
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
    mov r10, rsi
    mov r11, rdi
    mov r9, rcx
    mov r12, r8
    ; iv copy
    mov rsi, r12
    lea rdi, [aes_cbc_iv]
    mov rcx, 16
.civ:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jnz .civ
.blk:
    cmp r9, 0
    je .done
    ; decrypt block into tmp
    mov rsi, r10
    lea rdi, [aes_cbc_tmp]
    mov rdx, [rsp + 64] ; key
    call aes128_decrypt_block
    ; xor with iv -> out
    xor rcx, rcx
.xor:
    cmp rcx, 16
    jae .next
    mov al, [aes_cbc_tmp + rcx]
    xor al, [aes_cbc_iv + rcx]
    mov [r11 + rcx], al
    inc rcx
    jmp .xor
.next:
    ; iv = ciphertext block
    mov rsi, r10
    lea rdi, [aes_cbc_iv]
    mov rcx, 16
.uiv:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jnz .uiv
    add r10, 16
    add r11, 16
    sub r9, 16
    jmp .blk
.done:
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
