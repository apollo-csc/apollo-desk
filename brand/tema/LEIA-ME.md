# Tema Apollo do ApolloDesk

Camada de aparência por cima do Chatwoot: cores, fontes, raio, borda e foco do padrão Apollo, no
modelo do shadcn. Não muda tela nem função, e não alcança o widget, a pesquisa de satisfação nem a
central de ajuda, que continuam como estavam.

Base comum `apollo-ui` **v0.7.1-provisoria** (APOLLO-683). Os quatro primeiros arquivos são cópia sem edição.

| Arquivo | O que faz | SHA-256 |
| --- | --- | --- |
| `apollo-fontes.css` | Regras da Geist | `dd8021a110715a61159fc78e85fdffd09938423cb0a150682bb3db7569a24d1f` |
| `apollo-puro.css` | Cores, raio, sombra e foco | `6d1e4a00c14827009650986d03bf6298b2982ddea8b34a6bb8e909e1939a21ec` |
| `desk.css` | Cor própria do ApolloDesk, turquesa | `994db9c5549e927010fb9243a0ea7d62ea4c54836ff514a93be702af8e954f55` |
| `apollo-botao-apolloauth.css` | Botão "Continuar com ApolloAuth" (o ícone está em `brand/marca/`) | `a30b78237bdabb2ac7116e417fb6c0aca67d459e85868ae1abd159f3c43bfc2d` |
| `tema-apollo.css` | Ajustes do Desk e a tradução da base para as variáveis do Chatwoot | |

## Fonte

Texto em Geist, servida pelo próprio Desk em `/fontes/`. **Os arquivos da fonte não vão no repositório.**
Antes de montar a imagem, ponha em `brand/fontes/`, ao lado das licenças que já estão lá:

| Arquivo | SHA-256 |
| --- | --- |
| `geist.woff2` | `19f9c92546aa300c312235e3125af1b81394d8db9a4bc4a425cd5b641d2d54e1` |
| `geist-mono.woff2` | `684ad5b531f81d43c1e8c7038262d5db7cdc1f68006e04d6c7769efa8d33c8cc` |

Sem eles, ou com arquivo diferente, a montagem para com aviso. As licenças (`OFL-*.txt`) seguem junto
com a fonte, na mesma pasta. A Geist entra só no painel e no login; o widget mantém a fonte dele.

## Como trocar a versão da base

1. Substitua os arquivos copiados, inteiros, e atualize versão e SHA-256 na tabela.
2. Reconstrua a imagem. O build lê as cores na base e para se faltar um nome ou se o Chatwoot usar um nome igual.
3. Se a cor do Desk mudar, ajuste à mão os degraus da escala (`--blue-1` a `--blue-8` e `--blue-12`) em
   `tema-apollo.css`. O resto acompanha o `desk.css`.

Os e-mails não fazem parte deste tema: continuam com a identidade anterior (`VERDE_ANTERIOR` em
`deploy/rebrand-fora-do-css.rb`) até a entrega própria deles.

## Como desfazer

Reverta o commit do tema e reconstrua a imagem, ou volte o serviço para a imagem anterior.
O tema não altera banco, variável de ambiente nem configuração de conta.
