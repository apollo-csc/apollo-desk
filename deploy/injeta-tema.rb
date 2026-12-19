# ApolloDesk: liga o tema do padrão Apollo (brand/tema/) no layout da SPA.
# Roda no BUILD da imagem derivada, ANTES do injeta-login.rb: o CSS do login usa
# as variáveis declaradas aqui e vem depois no <head>.
#
# São quatro arquivos, nesta ordem, depois do CSS do Chatwoot:
#   apollo-fontes.css  regras da Geist, cópia sem edição
#   apollo-puro.css    base comum (apollo-ui), cópia sem edição
#   desk.css           cor própria do ApolloDesk (turquesa), cópia sem edição
#   tema-apollo.css    ajustes do Desk; os canais(--x) são resolvidos aqui
#
# Os três primeiros entram numa @layer porque a base traz um :focus-visible global.
# Solto, ele venceria o outline-none do Chatwoot e poria um segundo anel dentro dos
# campos e do editor. Na camada, vale só onde o Chatwoot não decide nada. As variáveis
# não perdem com isso: nenhum nome delas existe no Chatwoot, e o build confere.
#
# O endereço leva o hash do conteúdo (?v=...). O Rails serve public/ com cache de
# um ano, e /apollo-tema/ não está na lista no-cache do Caddy: sem o hash, o
# navegador ficaria com o tema antigo depois de uma atualização.
#
# A FONTE NÃO ESTÁ NO REPOSITÓRIO. Quem monta a imagem põe os dois arquivos da Geist em
# brand/fontes/ antes do build; sem eles, ou com arquivo diferente, o build para aqui.

require 'digest'

ARQ = 'app/views/layouts/vueapp.html.erb'.freeze
PASTA = 'public/apollo-tema'.freeze
CAMADA = %w[apollo-fontes.css apollo-puro.css desk.css].map { |f| "#{PASTA}/#{f}" }.freeze
CSS = "#{PASTA}/tema-apollo.css".freeze
FONTES = {
  'geist.woff2' => '19f9c92546aa300c312235e3125af1b81394d8db9a4bc4a425cd5b641d2d54e1',
  'geist-mono.woff2' => '684ad5b531f81d43c1e8c7038262d5db7cdc1f68006e04d6c7769efa8d33c8cc'
}.freeze

html = File.read(ARQ)
abort "ERRO: </head> nao encontrado em #{ARQ}: a estrutura do layout mudou." unless html.include?('</head>')
[*CAMADA, CSS].each { |f| abort "ERRO: #{f} nao existe." unless File.exist?(f) }

if html.include?('/apollo-tema/tema-apollo.css')
  puts 'tema Apollo ja estava injetado'
  exit
end

FONTES.each do |nome, soma|
  arq = "public/fontes/#{nome}"
  abort "ERRO: falta brand/fontes/#{nome}. Ver brand/tema/LEIA-ME.md, parte Fonte." unless File.exist?(arq)
  abort "ERRO: brand/fontes/#{nome} nao e o arquivo conferido (SHA-256 diferente)." unless Digest::SHA256.file(arq).hexdigest == soma
end
%w[OFL-geist.txt OFL-geist-mono.txt].each do |f|
  abort "ERRO: falta a licenca brand/fontes/#{f}." unless File.exist?("public/fontes/#{f}")
end

# Cores por tema, com a do Desk por cima da base: { 'claro' => { '--primary' => '17b5b5', ... }, ... }
base = CAMADA.map { |f| File.read(f) }.join("\n")
cores = { 'claro' => ':root', 'escuro' => '.dark' }.transform_values do |seletor|
  blocos = base.scan(/^#{Regexp.escape(seletor)} \{(.*?)^\}/m).flatten
  abort "ERRO: esperava 2 blocos #{seletor} no tema, achei #{blocos.size}: o formato da base mudou." unless blocos.size == 2
  vars = blocos.join.scan(/(--[\w-]+):\s*(#\h{6}|var\(--[\w-]+\));/).to_h
  vars.transform_values do |v|
    v = vars[v[/--[\w-]+/]] while v&.start_with?('var(')
    v&.delete('#')
  end
end

# Nome da base que o Chatwoot também declare perderia para ele, por causa da @layer.
nomes = base.scan(/^\s+(--[\w-]+):/).flatten.uniq
Dir['public/vite/assets/*.css'].each do |arq|
  repetidos = File.read(arq).scan(/[{;](--[\w-]+):/).flatten.uniq & nomes
  abort "ERRO: #{arq} tambem declara #{repetidos.join(', ')}." if repetidos.any?
end

css = File.read(CSS).gsub(%r{/\*.*?\*/}m, '').gsub(/canais\((--[\w-]+)((?: \w+)*)\)/) do
  nome = Regexp.last_match(1)
  opcoes = Regexp.last_match(2).split
  cor = cores[opcoes.include?('escuro') ? 'escuro' : 'claro'][nome]
  abort "ERRO: #{nome} (#{opcoes.join(' ')}) nao existe na base." unless cor
  cor.scan(/../).map(&:hex).join(opcoes.include?('virgula') ? ', ' : ' ')
end
abort 'ERRO: sobrou canais( sem resolver no tema.' if css.include?('canais(')
File.write(CSS, css)

versao = ->(f) { "/#{f.delete_prefix('public/')}?v=#{Digest::SHA256.file(f).hexdigest[0, 12]}" }
importa = CAMADA.map { |f| %(@import url("#{versao.(f)}") layer(apollo-base);) }.join(' ')
tags = <<~HTML
    <style>#{importa}</style>
    <link rel="stylesheet" href="#{versao.(CSS)}">
  </head>
HTML
File.write(ARQ, html.sub('</head>', tags))

# Conferir o EFEITO, não o exit code: regra da casa.
final = File.read(ARQ)
faltou = [*CAMADA, CSS].map(&versao).reject { |u| final.include?(u) }
abort "ERRO: a injecao do tema nao gravou no layout: #{faltou.join(', ')}." if faltou.any?
puts "tema Apollo injetado no layout, com a Geist conferida: #{[*CAMADA, CSS].map(&versao).join(' ')}"
