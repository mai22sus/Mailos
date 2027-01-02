# MailOS

![alt text](logo.jpg)

**MailOS** é um projeto de sistema operacional próprio, feito do zero, em Assembly (NASM) para x86_64.

## Versão atual

**MailOS Beta v0.4 (compilação 0.16.2027)**

## Sobre o projeto

O MailOS é um projeto em desenvolvimento com foco em aprender, experimentar e construir um sistema operacional simples e original.

Atualmente, o sistema inicializa por BIOS tradicional (Legacy/El Torito), entra em modo longo (x86_64) e usa um **núcleo híbrido**: serviços centrais no kernel (memória, interrupções, drivers, syscalls, UltraSA) e aplicações em **espaço de usuário** (ring 3), como terminal, interface gráfica e instalador.

![alt text](image.png)

## O que já existe

- Inicialização por BIOS tradicional (El Torito), sem emulação
- Carregador, núcleo e terminal como componentes separados
- Terminal em modo usuário com entrada por teclado
- Comandos do terminal: `ajuda`, `mailos`, `instalar`, `desligar`, `reiniciar`
- Comando `mailos` para abrir a interface gráfica (binário separado) e voltar ao terminal com `ESC`
- Mouse PS/2 na interface gráfica (cursor clássico), com driver no núcleo e acesso por chamadas de sistema
- Decodificador JPEG baseline nativo (Assembly) e exibição do `logo.jpg` ao iniciar a interface
- Barra de tarefas estilo Windows 95, com botão/menu Iniciar
- Menu Iniciar com submenu **Programas** (Terminal e Instalador)
- Terminal gráfico em janela (reutilizando a lógica do terminal original)
- Instalador em janela gráfica na interface
- Sistema de janelas gráficas (estilo Windows 95) em Assembly, com foco e arrasto por contorno
- Botões dinâmicos de programas/janelas abertos na barra de tarefas (minimizar/restaurar/focar)
- Botão maximizar/restaurar e duplo clique na barra de título para maximizar/restaurar
- Janela de confirmação de saída ao pressionar `ESC` (Sim/Não/X)
- Fonte 8x16 própria (bitmap, estilo MS Sans Serif) para textos da interface gráfica
- Relógio digital real (`HH:MM`) na barra de tarefas (RTC CMOS), com tooltip de data ao passar o mouse
- **UltraSA (Ultra Sistema de Arquivos)**: sistema de arquivos próprio do MailOS (inspirado em conceitos do ISO 9660), com backend em RAM (volátil), camada de abstração para disco ATA (persistente) e compatibilidade de leitura com ISO 9660
- **Instalador em modo texto** (programa separado, comando `instalar`): formata volume UltraSA e copia arquivos do MailOS da ISO para o `disco.img`
- **Base moderna de hardware (100% Assembly)**: mapa de memória E820, varredura PCI, registro modular de dispositivos/drivers e timer PIT
- **Storage modular**: abstração de backends de disco (ATA PIO funcional + fallback AHCI mínimo, com detecção de NVMe/VirtIO/USB)
- **Rede + pilha TCP/IP/TLS/HTTPS (base)**: driver e1000 (MMIO/MAC/RX-TX polling), TCP/IP (ARP/IPv4/ICMP/UDP/TCP), HTTP sobre TCP e base TLS/HTTPS (SNI, handshake, SHA-256/HMAC/AES-128, RSA big-int/modexp e ECDHE P-256)
- **MailOS Gerenciador PAC (etapa 1, infraestrutura interna/inativa)**: formato próprio `.pac` (MPAC), manifesto centralizado, verificação de integridade/compatibilidade/dependências, base para assinatura, preparação de staging/rollback e origem oficial em GitHub Releases (sem download/instalação/atualização automática nesta etapa)

## interface (Inspirado no Windows 95 - para mais informaçoes acessar LICENSE)

![alt text](image-1.png)

## Status

Projeto em fase inicial (beta), em evolução contínua.
