# ApolloDesk — imagem derivada do Chatwoot com a marca Apollo assada dentro.
#
# Por que uma imagem derivada, e não `docker exec` no container: mudança feita
# no container em execução some no primeiro `docker compose pull` e não está
# em lugar nenhum do git. Aqui o rebrand é um artefato versionado e o build é
# reproduzível — a regra da casa ("mudou algo no container, atualize o
# artefato do deploy no mesmo commit") passa a ser automática.
#
# ⚠️ A TAG É FIXA DE PROPÓSITO. O script de cores depende dos bundles
# compilados desta versão. Ao subir de versão, o build FALHA em vez de
# entregar um app meio azul — ver rebrand-cores.rb.
FROM chatwoot/chatwoot:v4.17.1

# ── Logos ────────────────────────────────────────────────────────────────────
# logo.svg          → lockup VERDE (emerald inteiro)
# logo_dark.svg     → lockup verde-bicolor (Apollo branco + Desk emerald)
# logo_thumbnail.svg→ ícone colorido (pequeno / e-mail / avatar)
#
# ⚠️ POR QUE O `logo.svg` É O VERDE, E NÃO O GRAFITE.
# Verificado na tela: a página de LOGIN usa `LOGO` nos DOIS temas — ela nunca
# troca para `LOGO_DARK`. Com o lockup grafite (#202020) ali, o resultado no
# tema escuro era um wordmark invisível sobre fundo #1C1D20.
# Das quatro variantes, só a VERDE é legível nos dois fundos: o grafite some no
# escuro, e o branco e o bicolor somem no claro (o "Apollo" é quase branco).
# O `LOGO_DARK` segue apontando para o bicolor, que é o certo nos pontos do
# app que de fato honram o tema.
#
# Os caminhos são os que o Chatwoot serve em /brand-assets/ e que as linhas
# LOGO, LOGO_DARK e LOGO_THUMBNAIL da tabela installation_configs apontam.
# ⚠️ OS ATIVOS VÃO COM NOME VERSIONADO, e este é o motivo — custou duas
# rodadas de "a logo continua a do Chatwoot":
#
# O Rails serve /brand-assets/ com Cache-Control de UM ANO. Enquanto os nossos
# arquivos usavam os nomes originais (logo.svg, logo_thumbnail.svg), o
# navegador de quem já tinha aberto o app continuava exibindo o balão azul do
# Chatwoot — o arquivo no servidor estava certo, a cópia no cliente não. E
# baixar o cabeçalho para `no-cache` no Caddy só vale para buscas NOVAS: a
# entrada já gravada foi salva com o max-age antigo e não revalida sozinha.
#
# Nome novo = URL nova = nenhum cache antigo para atrapalhar. É o que o
# Chatwoot faz com os próprios bundles, e o que faltava aqui. Ao trocar a
# marca de novo, subir o sufixo e ajustar o set-marca.rb junto — foi o que
# aconteceu em 28/ago quando o produto passou de ApolloTeam para ApolloDesk
# (v2 -> v3).
COPY brand/logo.svg            /app/public/brand-assets/apollodesk-logo-v4.svg
COPY brand/logo_dark.svg       /app/public/brand-assets/apollodesk-logo-dark-v4.svg
COPY brand/logo_thumbnail.svg  /app/public/brand-assets/apollodesk-icone-v4.svg

# Os nomes originais também são substituídos, para qualquer ponto do código
# que os referencie direto sem passar por InstallationConfig.
COPY brand/logo.svg            /app/public/brand-assets/logo.svg
COPY brand/logo_dark.svg       /app/public/brand-assets/logo_dark.svg
COPY brand/logo_thumbnail.svg  /app/public/brand-assets/logo_thumbnail.svg

# ── Favicons ─────────────────────────────────────────────────────────────────
# Os ícones de aba/PWA NÃO ficam em brand-assets e NÃO são cobertos por
# InstallationConfig: são ~30 PNGs soltos em public/, referenciados direto no
# layout. Sem trocá-los, a aba do navegador continua exibindo o logo do
# Chatwoot com o nome do produto ao lado — foi exatamente o que apareceu na
# primeira verificação visual. Gerados do ícone canônico por brand/icons.
COPY brand/icons/ /app/public/

# ── Tema do padrão Apollo (shadcn) ───────────────────────────────────────────
# Variáveis de cor, raio, fonte e foco por cima do Chatwoot: ver brand/tema/LEIA-ME.md.
# Vem ANTES do login, que usa as variáveis.
# A Geist não está no repositório: ponha geist.woff2 e geist-mono.woff2 em brand/fontes/
# antes do build. Sem eles, o injeta-tema.rb para a montagem.
# Só os .css: o LEIA-ME.md é documentação e não vai para a pasta pública.
COPY brand/tema/*.css /app/public/apollo-tema/
COPY brand/fontes/ /app/public/fontes/
COPY brand/marca/ /app/public/marca/
COPY deploy/injeta-tema.rb /tmp/injeta-tema.rb
RUN ruby /tmp/injeta-tema.rb && rm /tmp/injeta-tema.rb

# ── Tela de login no padrão Apollo ───────────────────────────────────────────
# É CSS sobre o DOM existente, não um componente novo: reescrever
# a tela de login (que é um componente Vue compilado) exigiria fork do
# frontend e build do Vite a cada release — a dívida que decidimos não pegar.
COPY brand/login/ /app/public/apollo-login/

COPY deploy/injeta-login.rb /tmp/injeta-login.rb
RUN ruby /tmp/injeta-login.rb && rm /tmp/injeta-login.rb

# ── SSO: OIDC contra o ApolloAuth (E2) ───────────────────────────────────────
# O ÚNICO ponto em que tocamos o código do Chatwoot. Ele não tem OIDC em edição
# nenhuma: o core MIT traz só Devise e Google OAuth2, e o SAML mora em
# enterprise/ — a mesma pasta cuja remoção faz a marca Apollo sobreviver.
#
# O patch são três edições (gem, provider, lista do modelo) e FALHA O BUILD se
# qualquer âncora sumir numa versão nova — melhor quebrar aqui do que entregar
# uma imagem em que o botão de SSO não faz nada.
COPY deploy/patch-oidc.rb /tmp/patch-oidc.rb
RUN ruby /tmp/patch-oidc.rb  && bundle install  && rm /tmp/patch-oidc.rb

# ── Paleta: azul do Chatwoot → turquesa do ApolloDesk ───────────────────────────────
COPY deploy/rebrand-cores.rb /tmp/rebrand-cores.rb
RUN ruby /tmp/rebrand-cores.rb && rm /tmp/rebrand-cores.rb

# ── O que o rebrand de CSS não alcança: PWA, meta tags e e-mails ─────────────
# Precisa vir DEPOIS do rebrand-cores.rb: ele também limpa o `%232781f6`
# (hex URL-encoded dentro de SVG embutido) que o outro não vê, porque procurava
# só a forma com `#`. Foi esse resto que deixou o PWA instalado abrindo azul e
# escrito "Chatwoot" — descoberto em 02/set.
COPY deploy/rebrand-fora-do-css.rb /tmp/rebrand-fora-do-css.rb
RUN ruby /tmp/rebrand-fora-do-css.rb && rm /tmp/rebrand-fora-do-css.rb

# ── Embedded Signup na v4 (com coexistência) ─────────────────────────────────
# O Chatwoot 4.17.1 chama o FB.login sem `version` (cai na v2, que a Meta
# aposenta em 15/out/2026). O patch só acrescenta `version: 'v4'`; o pedido de
# coexistência (número no app WhatsApp Business + API) fica como o Chatwoot
# manda. O erro "precisa de uma supported permission" de 15/set NÃO era do
# código: era a configuração de login da Meta criada na variação errada
# ("Geral" em vez de "Cadastro incorporado do WhatsApp"). Ver o cabeçalho do
# script. Derruba o build se a âncora do bundle sumir.
COPY deploy/patch-embedded-signup.rb /tmp/patch-embedded-signup.rb
RUN ruby /tmp/patch-embedded-signup.rb && rm /tmp/patch-embedded-signup.rb

# ── Etiquetas restritas por usuário ──────────────────────────────────────────
# Regra de dado nos custom_attributes da conta (etiquetas_restritas: padrão +
# ids de usuário). Índice de etiquetas filtra; gravação preserva o que o
# usuário não pode ver. Pedido do Leonardo (26/out/2026): na Dagostino, toda
# etiqueta com "corp" só para o Roberto. Derruba o build se as âncoras sumirem.
COPY deploy/patch-etiquetas-restritas.rb /tmp/patch-etiquetas-restritas.rb
RUN ruby /tmp/patch-etiquetas-restritas.rb && rm /tmp/patch-etiquetas-restritas.rb

# ── Padrão de notificações do usuário novo ───────────────────────────────────
# Todos os alertas push ligados, nenhum por e-mail, som para todas as
# conversas (Leonardo, 26/out/2026). Os usuários existentes foram ajustados
# no banco; isto cobre os próximos. Derruba o build se a âncora sumir.
COPY deploy/patch-notificacoes-padrao.rb /tmp/patch-notificacoes-padrao.rb
RUN ruby /tmp/patch-notificacoes-padrao.rb && rm /tmp/patch-notificacoes-padrao.rb

# ── Espelho das respostas na caixa (pasta Enviados) ────────────────────────
# O Chatwoot responde por SMTP e nao grava copia na caixa: Enviados fica vazia e
# quem abre o webmail ve so metade da conversa. Este observer grava cada resposta
# enviada na pasta Enviados do proprio canal (Leonardo, 26/out/2026: "o webmail e
# a fonte da verdade, o Desk deve ser um espelhamento dele").
# E um arquivo NOVO (initializer), nao uma edicao do upstream -- por isso COPY
# direto, sem script de ancora: nao ha o que quebrar na proxima versao.
COPY deploy/apollo-espelho-enviados.rb /app/config/initializers/apollo_espelho_enviados.rb

# ── Variáveis nos modelos do WhatsApp (E14) ──────────────────────────────────
# Seletor de variáveis (JS injetado no layout da SPA) nos campos de variável da
# campanha e da janela de modelos da conversa; e resolução Liquid no envio por
# conversa (o Chatwoot só resolvia na campanha) + hora_atual/data_atual nos dois.
# Derruba o build se as âncoras sumirem.
COPY deploy/variaveis-modelo.js /app/public/apollodesk/variaveis-modelo.js
COPY deploy/patch-variaveis-modelo.rb /tmp/patch-variaveis-modelo.rb
RUN ruby /tmp/patch-variaveis-modelo.rb && rm /tmp/patch-variaveis-modelo.rb

# ── Campanhas de WhatsApp rastreáveis (E16) ──────────────────────────────────
# Cada envio da campanha vira mensagem real na conversa do contato (status da
# Meta casado pelo próprio Chatwoot; resposta cai na mesma conversa) e o relatório
# por campanha (tela que o front já traz) ganha backend nosso, em MIT, sem tocar
# em enterprise/. JS: botão do relatório nos cards, pt-BR, "Responderam", CSV.
COPY deploy/campanhas.js /app/public/apollodesk/campanhas.js
COPY deploy/traducoes-pt.js /app/public/apollodesk/traducoes-pt.js
COPY deploy/patch-campanhas.rb /tmp/patch-campanhas.rb
RUN ruby /tmp/patch-campanhas.rb && rm /tmp/patch-campanhas.rb

# ── Conversas restritas ao responsável (E17) ─────────────────────────────────
# Nas caixas marcadas na conta (custom_attributes conversas_restritas.caixas), o
# agente comum só alcança as conversas atribuídas a ele: lista, abertura, busca,
# eventos em tempo real e notificação de conversa nova. Administradores e robôs
# não mudam. Pedido do Leonardo (11/nov/2026): vendedor não vê conversa que não é
# dele no WhatsApp. Sem a chave na conta nada muda. Derruba o build se as âncoras
# mudarem. Prova: deploy/testa-conversas-restritas.rb (fica na imagem).
COPY deploy/patch-conversas-restritas.rb /tmp/patch-conversas-restritas.rb
RUN ruby /tmp/patch-conversas-restritas.rb && rm /tmp/patch-conversas-restritas.rb
COPY deploy/testa-conversas-restritas.rb /app/deploy/testa-conversas-restritas.rb

# ── Painel do Inspetor de atendimento, em Relatórios (E4 da APOLLO-335) ──────
# O mesmo conteúdo dos PDFs do fechamento do Inspetor, com dois períodos de livre
# escolha para comparar. Só administradores da conta, e só nas contas com o painel
# ligado (custom_attributes inspetor.painel = slug do cliente no Inspetor): quem
# recusa é o controller, antes de buscar qualquer dado. Os dados não moram no Desk:
# o controller busca o painel pronto no n8n, com a senha das variáveis
# APOLLO_INSPETOR_* (1Password, item apollo-infra/n8n-inspetor-painel). Sem a
# chave na conta nada muda. Derruba o build se as âncoras mudarem.
# Prova: deploy/testa-inspetor.rb (fica na imagem).
COPY deploy/inspetor.js /app/public/apollodesk/inspetor.js
COPY deploy/patch-inspetor.rb /tmp/patch-inspetor.rb
RUN ruby /tmp/patch-inspetor.rb && rm /tmp/patch-inspetor.rb
COPY deploy/testa-inspetor.rb /app/deploy/testa-inspetor.rb

# ── Rota estreita do conector: lê o token de API da pessoa (Decisão #21) ───
# O conector único (MCP) age no Desk COMO A PESSOA e precisa do token dela. No
# Desk esse token já existe (1 por usuário, sem expiração): não há o que cunhar,
# há o que LER. A rota devolve Só o token, com UM SEGREDO POR CONTA
# (APOLLO_TOKEN_CONTA_<id> no .env, vindo do 1Password pelo apollo-op-env), recusa
# super administrador e registra cada leitura.
#
# Por que não o Platform App do Chatwoot, que faria isso de fábrica: a mesma
# credencial dele gera LINK DE SSO e cria/apaga usuário, e o porteiro não contém
# quem a tem (o `create` não verifica o permissible e é ele que inscreve). Como
# esta instância atende todas as empresas, seria tomada de conta ENTRE CLIENTES.
# Medido em 12/nov/2026: platform_apps = 0 — nunca criar um.
#
# São dois arquivos NOVOS, nenhuma âncora no upstream: o initializer acrescenta a
# rota com `routes.append` e o controlador mora em namespace nosso. Por isso COPY
# direto, sem script — não há o que quebrar na próxima versão do Chatwoot.
# ⚠️ A rota nasce PÚBLICA: o /apollo/api/* leva 404 no Caddy (ver
# deploy/caddy-vhost.snippet). Prova: deploy/testa-rota-token.rb (fica na imagem).
COPY deploy/apollo-rota-token.rb /app/config/initializers/apollo_rota_token.rb
COPY deploy/apollo-tokens-controller.rb /app/app/controllers/apollo/api/v1/tokens_controller.rb
COPY deploy/testa-rota-token.rb /app/deploy/testa-rota-token.rb

# ── Casca dos e-mails internos ───────────────────────────────────────────────
# Substitui o layout do Chatwoot pela casca da marca (mesma do ApolloAuth e do
# ApolloPlan: fundo #0f1512, card #1a221d, verde #2fe68c, logo do Desk).
#
# ⚠️ Vem DEPOIS do rebrand-fora-do-css.rb de propósito: aquele script EDITA o
# base.liquid original trocando os azuis do Chatwoot por verde. Se o COPY viesse
# antes, o script reescreveria a nossa casca em cima. Depois, a nossa vence —
# e o trabalho dele nesse arquivo simplesmente deixa de importar.
#
# Alcança só os e-mails INTERNOS (senha, conversa atribuída, avisos de admin):
# são os que passam pelo ApplicationMailer. A resposta ao cliente final sai sem
# casca nenhuma, de propósito — ver o comentário no topo do mailer-base.liquid.
COPY deploy/mailer-base.liquid /app/app/views/layouts/mailer/base.liquid

# ── Texto dos e-mails em português ─────────────────────────────────────────────
# Os 35 modelos do Chatwoot reescritos em pt-BR (16/set/2026), no MESMO caminho
# que ocupam na imagem, então o COPY sobrescreve um a um.
#
# ⚠️ Dois deles não eram só tradução: o convite/confirmação (_confirmation_body)
# e as bolhas de mensagem das notificações de conversa cravavam cores CLARAS.
# Na casca escura um virava escuro-sobre-escuro e o outro claro-sobre-claro —
# foram repintados na paleta da marca.
#
# ⚠️ conversation_reply_mailer é o que chega ao CLIENTE FINAL e sai sem casca:
# ali só os rótulos foram traduzidos (Anexos, De, Assunto), sem mexer em cor.
#
# ⚠️ Ao subir de versão do Chatwoot: estes arquivos SUBSTITUEM os originais.
# Modelo novo que a versão trouxer não é coberto; modelo alterado por ela é
# silenciosamente sobrescrito pela nossa cópia antiga. Comparar antes.
COPY deploy/mailer-views/mailers/       /app/app/views/mailers/
COPY deploy/mailer-views/devise/mailer/ /app/app/views/devise/mailer/

# ⚠️ O CONVITE/CONFIRMAÇÃO NÃO USA o arquivo copiado acima. Existe uma cópia em
# enterprise/app/views/devise/mailer/ que tem PRIORIDADE — descoberto pelo
# backtrace em 16/set/2026. Ela acrescenta um ramo de SAML que chama
# `account.saml_enabled?`, método de um módulo enterprise que não está
# carregado aqui: o render levantava NoMethodError e O CONVITE POR E-MAIL NÃO
# SAÍA PARA NINGUÉM, já antes desta tradução. Nosso login é OIDC pelo
# ApolloAuth, não o SAML do Chatwoot, então o ramo não faz falta: a versão
# traduzida (sem SAML) substitui as duas — traduz e conserta de uma vez.
COPY deploy/mailer-views/devise/mailer/confirmation_instructions.html.erb \
     /app/enterprise/app/views/devise/mailer/confirmation_instructions.html.erb

# ⚠️ NÃO acrescentar `USER` aqui. A imagem oficial do Chatwoot roda como ROOT
# (`docker inspect chatwoot/chatwoot:v4.17.1` devolve User vazio) e o
# entrypoint precisa escrever em /app: ele roda `bundle install`, mexe em
# /app/Gemfile.lock e cria /app/tmp/cache. Uma tentativa de "endurecer" isto
# com `USER 1000` + chown pôs o container em restart loop com
# `Permission denied @ dir_s_mkdir - /app/tmp/cache`.
# Se um dia for para rodar sem root, é mudança do entrypoint — não uma linha
# a mais no fim do Dockerfile.
