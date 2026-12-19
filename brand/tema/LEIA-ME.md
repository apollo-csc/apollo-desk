# Tema Apollo do ApolloDesk

Camada de aparência por cima do Chatwoot: cores, fontes, raio, borda e foco do padrão Apollo, no
modelo do shadcn. Não muda tela nem função.

| Arquivo | O que faz |
| --- | --- |
| `apollo-puro.css` | Base comum `apollo-ui` **v0.1.0-provisoria** (APOLLO-683), cópia sem edição. SHA-256 `b5872e4d2ce95f595ad3c821ac83b2a2c7e28baef67d97d81f5d111ad0b9cd4c` |
| `tema-apollo.css` | Ajustes do Desk e a tradução da base para as variáveis do Chatwoot |

## Fonte

Texto em Geist quando a fonte está instalada no aparelho; senão, a fonte do sistema. Nenhum arquivo de
fonte vai neste repositório, que é público. Não trocar por Satoshi.

A base cita Satoshi primeiro; o `tema-apollo.css` troca a lista para Geist.

## Como trocar a versão da base

1. Substitua `apollo-puro.css` pelo arquivo novo, inteiro, e atualize versão e SHA-256 na tabela.
2. Reconstrua a imagem. O build lê as cores na base e para se faltar um nome ou se o Chatwoot usar um nome igual.
3. Se a cor da marca mudar, ajuste à mão o que não lê a base: os degraus da escala e `--primary-hover` em
   `tema-apollo.css`, e as cores dos e-mails em `deploy/mailer-base.liquid` e `deploy/mailer-views/`
   (programa de e-mail não lê variável).

## Como desfazer

Reverta o commit do tema e reconstrua a imagem, ou volte o serviço para a imagem anterior.
O tema não altera banco, variável de ambiente nem configuração de conta.
