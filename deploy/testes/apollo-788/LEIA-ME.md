# Tema automático do ApolloDesk (APOLLO-788)

O Desk (Chatwoot 4.17) já acompanha o claro ou o escuro do aparelho quando a
escolha é "Sistema", sem recarregar, e guarda a escolha da pessoa (Sistema,
Claro ou Escuro) no navegador, na chave `color_scheme`.

O que este trabalho acrescenta é a **migração única**: na primeira carga depois
da atualização, o `brand/login/login-apollo.js` apaga a escolha antiga daquele
navegador (o Desk volta a "Sistema") e grava a marca `apollo_tema_migrado`.
Com a marca, não mexe em mais nada: a escolha feita depois fica valendo.

Fora deste trabalho: a tela de entrada do Desk tem um visual único (não muda com
o tema). O redesenho dela está em outro PR.

## Teste automático

    node --test deploy/testes/apollo-788/tema-automatico.test.mjs

## Como testar numa instância de teste

1. Antes de atualizar, escolha Escuro no Desk (menu do perfil ou Ctrl+K, "tema").
2. Atualize a imagem e abra o Desk: ele deve seguir o aparelho. Troque o
   aparelho entre claro e escuro: a tela acompanha, sem recarregar.
3. Escolha Escuro de novo, recarregue a página e saia e entre: continua Escuro.
4. No console do navegador, `localStorage.getItem('apollo_tema_migrado')` dá `"1"`.

## Como desfazer

Reverter o PR. A marca que ficou no navegador é inofensiva. Quem quiser a cor de
antes escolhe de novo na tela (a escolha antiga não é guardada em lugar nenhum).
