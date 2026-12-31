# MailOS

**MailOS** é um projeto de sistema operacional próprio, feito do zero.

## Versão

**MailOS Beta v0.2 (compilação 0.6.2026)**

## Sobre o projeto

O MailOS é um projeto em desenvolvimento com foco em aprender, experimentar e construir um sistema operacional simples e original.

Nesta primeira versão, o sistema já inicia e mostra um terminal básico na tela, onde o usuário pode digitar mensagens.

## O que já existe nesta versão

- Inicialização do sistema
- Tela de início do MailOS
- Terminal simples para digitação
- Comando `mailos` para abrir a interface gráfica (binário separado) e voltar ao terminal com `ESC`
- Mouse PS/2 na interface gráfica (cursor clássico), com driver no núcleo e acesso por chamadas de sistema
- Decodificador JPEG baseline nativo (Assembly) e exibição do `logo.jpg` ao iniciar a interface
- Barra de tarefas estilo Windows 95 na parte inferior da interface
- Botão Iniciar e Menu Iniciar (estilo clássico) na barra de tarefas
- Sistema base de janelas gráficas (estilo Windows 95) em Assembly
- Janela de confirmação de saída ao pressionar `ESC` (Sim/Não/X), modal e com escurecimento do fundo
- Fonte 8x16 própria (estilo MS Sans Serif, recriada em bitmap) para textos da interface gráfica
- Relógio digital real (`HH:MM`) no canto inferior direito da barra de tarefas, lido do RTC CMOS

## Objetivo

Criar, passo a passo, um sistema operacional próprio, evoluindo aos poucos a cada versão.

## Status

Projeto em fase inicial (beta).
