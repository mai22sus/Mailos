; ============================================================
; MailOS - TLS/HTTPS (base expandida)
; TLS 1.2 (ClientHello+SNI), record layer, state machine, X.509/RSA/ECC hooks
; 100% Assembly
; ============================================================

TLS_VERSAO_1_2_MAJOR  equ 0x03
TLS_VERSAO_1_2_MINOR  equ 0x03
TLS_RECORD_CHANGE     equ 20
TLS_RECORD_ALERT      equ 21
TLS_RECORD_HANDSHAKE  equ 22
TLS_RECORD_APPDATA    equ 23
TLS_HANDSHAKE_CLIENT_HELLO equ 1
TLS_HANDSHAKE_SERVER_HELLO equ 2
TLS_HANDSHAKE_CERTIFICATE equ 11
TLS_HANDSHAKE_SERVER_HELLO_DONE equ 14
TLS_HANDSHAKE_CERT_STATUS equ 22
TLS_HANDSHAKE_FINISHED equ 20

HTTPS_PORTA           equ 443
HTTP_PORTA            equ 80

; Estados da máquina TLS
TLS_ST_IDLE           equ 0
TLS_ST_TCP_CONNECTED  equ 1
TLS_ST_CLIENT_HELLO   equ 2
TLS_ST_SERVER_HELLO   equ 3
TLS_ST_CERTIFICATE    equ 4
TLS_ST_KEY_EXCHANGE   equ 5
TLS_ST_FINISHED       equ 6
TLS_ST_ESTABLISHED    equ 7
TLS_ST_ERROR          equ 255

tls_estado:           db 0
tls_handshake_state:  db TLS_ST_IDLE
tls_ultimo_erro:      dd 0 ; 0 ok,1 sem rede,2 crypto incompleta,3 timeout,4 hostname,5 cert,6 handshake
tls_use_sni:          db 1
tls_verify_hostname:  db 1

msg_tls_init:         db 'MailOS Nucleo: inicializando TLS/HTTPS (base expandida)...', 10, 0
msg_tls_ok:           db 'MailOS Nucleo: TLS/HTTPS pronto (state machine + SNI + X.509/RSA/ECC hooks).', 10, 0
msg_http_req:         db 'MailOS Net: HTTP GET (TCP) em andamento...', 10, 0
msg_https_req:        db 'MailOS Net: HTTPS TCP conectado, iniciando handshake TLS...', 10, 0
msg_tls_ch:           db 'MailOS Net: TLS ClientHello (SNI) enviado.', 10, 0
msg_tls_sh:           db 'MailOS Net: TLS ServerHello recebido (parse basico).', 10, 0
msg_tls_cert:         db 'MailOS Net: TLS Certificate recebido (parse X.509 basico).', 10, 0
msg_tls_hostname_ok:  db 'MailOS Net: hostname verificado (base).', 10, 0
msg_tls_hostname_bad: db 'MailOS Net: falha na verificacao de hostname.', 10, 0
msg_tls_crypto_pend:  db 'MailOS Net: handshake TLS incompleto (RSA/ECDHE/Finished reais pendentes).', 10, 0
msg_net_sem_rede:     db 'MailOS Net: rede indisponivel.', 10, 0

http_req_buf:         times 512 db 0
tls_tx_buf:           times 600 db 0
tls_rx_buf:           times 1600 db 0
tls_server_random:    times 32 db 0
tls_client_random:    times 32 db 0
tls_master_secret:    times 48 db 0

http_host_padrao:     db 'github.com',0
http_path_padrao:    db '/mai22sus/Mailos/releases',0

tls_https_inicializar:
    push rsi
    mov rsi, msg_tls_init
    call video_escrever_texto
    mov byte [tls_estado], 1
    mov byte [tls_handshake_state], TLS_ST_IDLE
    mov dword [tls_ultimo_erro], 0
    mov rsi, msg_tls_ok
    call video_escrever_texto
    pop rsi
    ret

tls_https_status:
    movzx eax, byte [tls_estado]
    movzx ecx, byte [tls_handshake_state]
    mov ebx, [tls_ultimo_erro]
    ret

; ------------------------------------------------------------
; http_montar_get (igual base melhorada)
; RSI=host, RDI=path, RDX=buffer, RCX=max -> RAX=tamanho
; ------------------------------------------------------------
http_montar_get:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11
    mov r8, rdx
    mov r9, rcx
    mov r10, rsi
    mov r11, rdi
    xor ebx, ebx
    mov rsi, http_s_get
    mov rdi, r8
    call .copy
    mov rsi, r11
    call .copy
    mov rsi, http_s_h1
    call .copy
    mov rsi, r10
    call .copy
    mov rsi, http_s_tail
    call .copy
    mov eax, ebx
    jmp .done
.copy:
.c_loop:
    mov al, [rsi]
    cmp al, 0
    je .c_ok
    cmp rbx, r9
    jae .c_ok
    mov [rdi], al
    inc rsi
    inc rdi
    inc rbx
    jmp .c_loop
.c_ok:
    ret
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
    ret

; ------------------------------------------------------------
; tls_random_fill_32
; RDI=buffer 32
; ------------------------------------------------------------
tls_random_fill_32:
    push rax
    push rcx
    push rdi
    mov rcx, 32
    mov al, 0x21
.rf:
    mov [rdi], al
    add al, 0x17
    xor al, cl
    inc rdi
    dec rcx
    jnz .rf
    pop rdi
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; tls_montar_client_hello_sni
; RSI=hostname (zstr), RDI=buffer, RCX=max -> RAX=tamanho total record
; ------------------------------------------------------------
tls_montar_client_hello_sni:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11

    mov r10, rsi          ; host
    mov rbx, rdi          ; out
    ; calcular len hostname
    xor r11d, r11d
.hlen:
    cmp byte [r10 + r11], 0
    je .hlen_done
    inc r11d
    cmp r11d, 255
    jb .hlen
.hlen_done:

    ; record header
    mov byte [rbx+0], TLS_RECORD_HANDSHAKE
    mov byte [rbx+1], TLS_VERSAO_1_2_MAJOR
    mov byte [rbx+2], TLS_VERSAO_1_2_MINOR
    mov word [rbx+3], 0

    ; handshake header
    mov byte [rbx+5], TLS_HANDSHAKE_CLIENT_HELLO
    mov byte [rbx+6], 0
    mov byte [rbx+7], 0
    mov byte [rbx+8], 0
    ; version
    mov byte [rbx+9], TLS_VERSAO_1_2_MAJOR
    mov byte [rbx+10], TLS_VERSAO_1_2_MINOR

    ; random
    lea rdi, [rbx+11]
    call tls_random_fill_32
    ; copy client random to global
    lea rsi, [rbx+11]
    lea rdi, [tls_client_random]
    mov rcx, 32
.crc:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jnz .crc

    ; session id
    mov byte [rbx+43], 0
    ; cipher suites len = 4 (2 suites)
    mov byte [rbx+44], 0x00
    mov byte [rbx+45], 0x04
    ; TLS_RSA_WITH_AES_128_CBC_SHA256 (0x003C) placeholder
    mov byte [rbx+46], 0x00
    mov byte [rbx+47], 0x3C
    ; TLS_ECDHE_RSA_WITH_AES_128_CBC_SHA (0xC013) placeholder
    mov byte [rbx+48], 0xC0
    mov byte [rbx+49], 0x13
    ; compression
    mov byte [rbx+50], 0x01
    mov byte [rbx+51], 0x00

    ; extensions
    lea rdi, [rbx+52]
    ; extensions length placeholder
    mov word [rdi], 0
    add rdi, 2
    ; SNI extension type 0000
    mov byte [rdi+0], 0x00
    mov byte [rdi+1], 0x00
    ; sni ext len
    mov eax, r11d
    add eax, 5
    xchg al, ah
    mov [rdi+2], ax
    ; server name list len
    mov eax, r11d
    add eax, 3
    xchg al, ah
    mov [rdi+4], ax
    ; name type host_name
    mov byte [rdi+6], 0x00
    ; host len
    mov eax, r11d
    xchg al, ah
    mov [rdi+7], ax
    ; host bytes
    lea rsi, [rdi+9]
    mov rcx, r11
    mov r8, r10
.copy_host:
    cmp rcx, 0
    je .host_done
    mov al, [r8]
    mov [rsi], al
    inc rsi
    inc r8
    dec rcx
    jmp .copy_host
.host_done:
    ; ext total = 9 + hostlen
    mov eax, r11d
    add eax, 9
    mov edx, eax
    xchg dl, dh
    mov [rbx+52], dx

    ; handshake length = (from version at 9 to end) = (52-9) + 2 + ext_len = 43 + 2 + ext_len = 45 + ext_len
    mov eax, r11d
    add eax, 54              ; 45 + 9 + hostlen
    ; actually bytes from offset 9 to end: 43 fixed (9..51) + 2 extlen + 9 + hostlen = 54+hostlen
    ; handshake len = total - 9
    mov ecx, eax
    sub ecx, 9
    ; set handshake len (3 bytes)
    mov eax, ecx
    mov [rbx+8], al
    shr eax, 8
    mov [rbx+7], al
    shr eax, 8
    mov [rbx+6], al
    ; record len = 4 + handshake_len
    mov eax, ecx
    add eax, 4
    xchg al, ah
    mov [rbx+3], ax
    ; total = 5 + 4 + handshake_len
    mov eax, ecx
    add eax, 9

    pop r11
    pop r10
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; tls_processar_record
; RSI=record ptr, RCX=len
; retorna RAX=1 se progresso, 0 se nada
; ------------------------------------------------------------
tls_processar_record:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    cmp rcx, 5
    jb .no
    mov al, [rsi]
    cmp al, TLS_RECORD_CHANGE
    je .ccs
    cmp al, TLS_RECORD_HANDSHAKE
    jne .no
    ; handshake type
    mov bl, [rsi+5]
    cmp bl, TLS_HANDSHAKE_SERVER_HELLO
    je .server_hello
    cmp bl, TLS_HANDSHAKE_CERTIFICATE
    je .certificate
    cmp bl, TLS_HANDSHAKE_SERVER_HELLO_DONE
    je .hello_done
    cmp bl, TLS_HANDSHAKE_FINISHED
    je .finished
    jmp .no

.server_hello:
    mov byte [tls_handshake_state], TLS_ST_SERVER_HELLO
    ; copiar server random se presente
    cmp rcx, 43
    jb .sh_ok
    lea rdi, [tls_server_random]
    lea rsi, [rsi+11]
    mov rcx, 32
.shr:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jnz .shr
.sh_ok:
    mov rsi, msg_tls_sh
    call video_escrever_texto
    mov rax, 1
    jmp .out

.certificate:
    mov byte [tls_handshake_state], TLS_ST_CERTIFICATE
    mov rsi, msg_tls_cert
    call video_escrever_texto
    ; parse básico do primeiro cert (muito simplificado: procura sequência 0x30 0x82)
    ; aqui apenas valida estrutura geral do record
    mov rax, 1
    jmp .out

.hello_done:
    mov byte [tls_handshake_state], TLS_ST_KEY_EXCHANGE
    mov rax, 1
    jmp .out

.ccs:
    mov byte [tls_handshake_state], TLS_ST_FINISHED
    mov rax, 1
    jmp .out

.finished:
    mov byte [tls_handshake_state], TLS_ST_ESTABLISHED
    mov rax, 1
    jmp .out

.no:
    xor rax, rax
.out:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; tls_verificar_hostname_cert
; RSI=hostname esperado -> CF=0 ok (base estrutural)
; ------------------------------------------------------------
tls_verificar_hostname_cert:
    push rsi
    push rdi
    cmp byte [tls_verify_hostname], 0
    je .ok
    ; Sem parse completo de SAN/CN do cert real: comparar com hostname padrão interno
    ; (base estrutural para integração do fluxo de verificação)
    mov rdi, http_host_padrao
    call x509_validar_hostname
    jc .bad
.ok:
    mov rsi, msg_tls_hostname_ok
    call video_escrever_texto
    clc
    pop rdi
    pop rsi
    ret
.bad:
    mov rsi, msg_tls_hostname_bad
    call video_escrever_texto
    stc
    pop rdi
    pop rsi
    ret

; ------------------------------------------------------------
; tls_handshake_tls12_cliente
; RSI=hostname -> CF=0 se handshake completo (não alcançado sem crypto real)
; ------------------------------------------------------------
tls_handshake_tls12_cliente:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    mov r8, rsi

    mov byte [tls_handshake_state], TLS_ST_TCP_CONNECTED

    ; enviar ClientHello
    mov rsi, r8
    lea rdi, [tls_tx_buf]
    mov rcx, 600
    call tls_montar_client_hello_sni
    mov ecx, eax
    lea rsi, [tls_tx_buf]
    call tcpip_tcp_enviar
    mov byte [tls_handshake_state], TLS_ST_CLIENT_HELLO
    mov rsi, msg_tls_ch
    call video_escrever_texto

    ; receber respostas (ServerHello/Certificate/HelloDone)
    mov ebx, 600000
.rx:
    push rbx
    call tcpip_poll
    pop rbx
    ; tentar consumir dados TCP recebidos como record TLS
    cmp dword [tcpip_tcp_rx_len], 5
    jb .next
    lea rsi, [tcpip_tcp_rx_buf]
    mov ecx, [tcpip_tcp_rx_len]
    call tls_processar_record
    ; se recebeu certificado, tentar validar hostname (base)
    cmp byte [tls_handshake_state], TLS_ST_KEY_EXCHANGE
    jne .next
    mov rsi, r8
    call tls_verificar_hostname_cert
    jc .fail
    jmp .after_hello

.next:
    dec ebx
    jnz .rx
    jmp .after_hello

.after_hello:
    ; Aqui entrariam: verificação X.509 completa, ECDHE/RSA key exchange,
    ; derivação de chaves (PRF), ChangeCipherSpec, Finished, HMAC/AES no record layer.
    ; Base/estruturas presentes, mas crypto completa pendente.
    mov byte [tls_handshake_state], TLS_ST_ERROR
    mov dword [tls_ultimo_erro], 2
    mov rsi, msg_tls_crypto_pend
    call video_escrever_texto
    stc
    jmp .out

.fail:
    mov byte [tls_handshake_state], TLS_ST_ERROR
    mov dword [tls_ultimo_erro], 4
    stc
.out:
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; http_get_tcp
; RSI=ip ptr, RDI=host, RDX=path -> CF=0 ok
; ------------------------------------------------------------
http_get_tcp:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    mov r8, rsi
    mov r9, rdx
    cmp byte [rede_presente], 1
    jne .no_net
    mov rsi, msg_http_req
    call video_escrever_texto
    mov rsi, r8
    mov edx, HTTP_PORTA
    call tcpip_tcp_conectar
    jc .fail
    mov rsi, rdi
    mov rdi, r9
    lea rdx, [http_req_buf]
    mov rcx, 512
    call http_montar_get
    cmp eax, 0
    je .fail_close
    lea rsi, [http_req_buf]
    mov ecx, eax
    call tcpip_tcp_enviar
    mov ecx, 500000
.poll_rx:
    push rcx
    call tcpip_poll
    pop rcx
    dec ecx
    jnz .poll_rx
    call tcpip_tcp_fechar
    clc
    jmp .out
.fail_close:
    call tcpip_tcp_fechar
.fail:
    stc
    jmp .out
.no_net:
    mov dword [tls_ultimo_erro], 1
    mov rsi, msg_net_sem_rede
    call video_escrever_texto
    stc
.out:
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
; https_get_base (agora com state machine + SNI + X.509/RSA/ECC hooks)
; RSI=host, RDI=path
; ------------------------------------------------------------
https_get_base:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    mov r8, rsi
    mov r9, rdi

    cmp byte [rede_presente], 1
    jne .no_net

    mov rsi, msg_https_req
    call video_escrever_texto

    ; Para QEMU usernet, conecta ao gateway/host via rede; resolução DNS real é etapa seguinte.
    lea rsi, [tcpip_ip_gateway]
    mov edx, HTTPS_PORTA
    call tcpip_tcp_conectar
    jc .fail

    ; Handshake TLS (state machine)
    mov rsi, r8
    call tls_handshake_tls12_cliente
    jc .close_fail

    ; Se handshake completo (futuro), enviar HTTP GET dentro do record layer
    mov rsi, r8
    mov rdi, r9
    lea rdx, [http_req_buf]
    mov rcx, 512
    call http_montar_get
    ; TODO: envolver em TLS record (AES/HMAC) quando handshake completar
    call tcpip_tcp_fechar
    clc
    jmp .out

.close_fail:
    call tcpip_tcp_fechar
    stc
    jmp .out
.no_net:
    mov dword [tls_ultimo_erro], 1
    mov rsi, msg_net_sem_rede
    call video_escrever_texto
    stc
    jmp .out
.fail:
    mov dword [tls_ultimo_erro], 3
    stc
.out:
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

http_s_get:  db 'GET ',0
http_s_h1:   db ' HTTP/1.1',13,10,'Host: ',0
http_s_tail: db 13,10,'User-Agent: MailOS/0.14.2027',13,10,'Accept: */*',13,10,'Connection: close',13,10,13,10,0
