# ApolloDesk: liga o tema do padrão Apollo (brand/tema/) no layout da SPA.
# Roda no BUILD da imagem derivada, ANTES do injeta-login.rb: o CSS do login usa
# as variáveis declaradas aqui e vem depois no <head>.
#
# São dois arquivos, nesta ordem, depois do CSS do Chatwoot:
#   apollo-puro.css  base comum (apollo-ui), cópia sem edição
#   tema-apollo.css  ajustes do Desk; os canais(--x) são resolvidos aqui
#
# A base entra numa @layer porque traz um :focus-visible global. Solto, ele
# venceria o outline-none do Chatwoot e poria um segundo anel dentro dos campos e
# do editor. Na camada, vale só onde o Chatwoot não decide nada. As variáveis não
# perdem com isso: nenhum nome da base existe no Chatwoot, e o build confere.
#
# O endereço leva o hash do conteúdo (?v=...). O Rails serve public/ com cache de
# um ano, e /apollo-tema/ não está na lista no-cache do Caddy: sem o hash, o
# navegador ficaria com o tema antigo depois de uma atualização.

require 'digest'

ARQ = 'app/views/layouts/vueapp.html.erb'.freeze
BASE = 'public/apollo-tema/apollo-puro.css'.freeze
CSS = 'public/apollo-tema/tema-apollo.css'.freeze

html = File.read(ARQ)
abort "ERRO: </head> nao encontrado em #{ARQ}: a estrutura do layout mudou." unless html.include?('</head>')
[BASE, CSS].each { |f| abort "ERRO: #{f} nao existe." unless File.exist?(f) }

if html.include?('/apollo-tema/tema-apollo.css')
  puts 'tema Apollo ja estava injetado'
  exit
end

# Cores da base, por tema: { 'claro' => { '--primary' => '1638d6', ... }, 'escuro' => ... }
base = File.read(BASE)
cores = { 'claro' => ':root', 'escuro' => '.dark' }.transform_values do |seletor|
  bloco = base[/^#{Regexp.escape(seletor)} \{(.*?)^\}/m, 1]
  abort "ERRO: bloco #{seletor} nao encontrado em #{BASE}: o formato da base mudou." unless bloco
  bloco.scan(/(--[\w-]+):\s*#(\h{6});/).to_h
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

v_base, v_css = [BASE, CSS].map { |f| Digest::SHA256.file(f).hexdigest[0, 12] }
tags = <<~HTML
    <style>@import url("/apollo-tema/apollo-puro.css?v=#{v_base}") layer(apollo-base);</style>
    <link rel="stylesheet" href="/apollo-tema/tema-apollo.css?v=#{v_css}">
  </head>
HTML
File.write(ARQ, html.sub('</head>', tags))

# Conferir o EFEITO, não o exit code: regra da casa.
final = File.read(ARQ)
gravou = final.include?("apollo-puro.css?v=#{v_base}") && final.include?("tema-apollo.css?v=#{v_css}")
abort 'ERRO: a injecao do tema nao gravou no layout.' unless gravou
puts "tema Apollo injetado no layout (base v=#{v_base}, Desk v=#{v_css})"
