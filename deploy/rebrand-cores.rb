# ApolloDesk: troca a paleta AZUL do Chatwoot pela cor do tema Apollo no painel,
# e mantém as páginas que o cliente final vê exatamente como estão em produção.
#
# Roda no BUILD da imagem derivada (ver Dockerfile), nunca no container em
# execução: mudança feita no container some no primeiro `pull` e não fica em
# lugar nenhum do git.
#
# POR QUE EXISTE, SE HÁ O brand/tema/tema-apollo.css
# --------------------------------------------------
# O tema troca as VARIÁVEIS. Mas a paleta do Chatwoot também vive em valores
# literais, centenas deles, nos .css e .js compilados (#2781f6, #2781f61a,
# #086de0, #9bc3fc...). Este script cuida desses, regra a regra: identifica azul
# por MATIZ, não por lista fixa, e escolhe a cor do tema claro ou do escuro
# conforme o seletor.
#
# DUAS REGRAS, UMA POR PÚBLICO (APOLLO-689)
# -----------------------------------------
# 1. PAINEL (dashboard, superadmin): o azul vira a COR DO DESK, lida de
#    brand/tema/desk.css. Fundo de botão e marca usam --destaque; texto, borda e
#    contorno usam --destaque-link, porque o turquesa do botão não tem contraste
#    de leitura sobre branco. Nenhuma cor fica escrita aqui: trocar a cor é trocar
#    o desk.css.
# 2. PÚBLICO (widget e sdk no site dos clientes, pesquisa de satisfação e central
#    de ajuda): continua a regra ANTERIOR, azul -> verde da Apollo, idêntica à do
#    master (função `verde`). O cliente final não vê mudança nenhuma.
#    Os arquivos públicos saem do manifesto do Vite (entradas e tudo o que elas
#    importam), não de uma lista de nomes com hash.
#    Também ficam na regra anterior, dentro do painel, as cores que o painel grava
#    e o cliente final vê: no widget, a paleta do seletor de cor e a cor padrão de
#    caixa nova de site (`channelWidgetColor`); na central de ajuda, a cor inicial
#    de central nova e as cores do ícone de categoria.
#
# O GUARDA CONTINUA: no fim, qualquer azul do Chatwoot que sobrar em css/js
# reprova a montagem. A única cor de matiz azul aceita é a que este script gerou
# a partir da cor do tema, se a cor própria do sistema cair na faixa de "azul".
#
# Desfazer: voltar este arquivo à versão anterior e reconstruir a imagem.
#
# ⚠️ ATRELADO À TAG DA IMAGEM: o compose fixa chatwoot/chatwoot:v4.17.1.

require 'set'
require 'json'

# REBRAND_RAIZ só existe para o teste (deploy/testa-rebrand-cores.rb) rodar fora da
# imagem; na montagem fica o padrão.
RAIZ     = ENV.fetch('REBRAND_RAIZ', '/app/public').freeze
ASSETS   = "#{RAIZ}/vite/assets".freeze
MANIFEST = "#{RAIZ}/vite/.vite/manifest.json".freeze
DESK     = "#{RAIZ}/apollo-tema/desk.css".freeze
# Registro do que foi gerado. O modo de conferência (abaixo) lê daqui.
REGISTRO = "#{RAIZ}/apollo-tema/rebrand-cores.json".freeze

# REBRAND_SO_CONFERIR=1 não troca nada: só roda o guarda sobre o que já está lá.
# Serve para testar que o guarda ainda reprova um azul antigo plantado.
SO_CONFERIR = ENV['REBRAND_SO_CONFERIR'] == '1'

ENTRADAS_PUBLICAS = %w[
  entrypoints/widget.js entrypoints/sdk.js entrypoints/survey.js entrypoints/portal.js
].freeze

def rgb_para_hsl(r, g, b)
  r /= 255.0; g /= 255.0; b /= 255.0
  max = [r, g, b].max; min = [r, g, b].min
  l = (max + min) / 2
  return [0.0, 0.0, l] if (max - min).abs < 1e-9

  d = max - min
  s = l > 0.5 ? d / (2 - max - min) : d / (max + min)
  h = case max
      when r then ((g - b) / d) % 6
      when g then (b - r) / d + 2
      else        (r - g) / d + 4
      end
  [h * 60, s, l]
end

def hsl_para_rgb(h, s, l)
  h = h % 360
  c = (1 - (2 * l - 1).abs) * s
  x = c * (1 - ((h / 60.0) % 2 - 1).abs)
  m = l - c / 2
  r, g, b = case (h / 60).floor
            when 0 then [c, x, 0] when 1 then [x, c, 0] when 2 then [0, c, x]
            when 3 then [0, x, c] when 4 then [x, 0, c] else [c, 0, x]
            end
  [(r + m), (g + m), (b + m)].map { |v| (v * 255).round.clamp(0, 255) }
end

# ── Cor do tema ─────────────────────────────────────────────────────────────
def le_par(arq, nome)
  File.read(arq).scan(/#{nome}:\s*#(\h{6})\s*[;}]/).flatten.map { |c| c.scan(/../).map(&:hex).freeze }
end

ORIGEM = "#{DESK} (--destaque)".freeze
CORES = %w[--destaque --destaque-link --destaque-texto].to_h do |nome|
  par = le_par(DESK, nome)
  abort "ERRO: esperava #{nome} do tema claro e do escuro em #{DESK}, achei #{par.size}." unless par.size == 2
  [nome, par]
end
ALVO_CLARO, ALVO_ESCURO = CORES['--destaque']
LINK_CLARO, LINK_ESCURO = CORES['--destaque-link']
# O painel de superadmin não carrega o tema: lá vale o valor depois da vírgula.
LINK_VAR = format('var(--destaque-link, #%02x%02x%02x)', *LINK_CLARO).freeze
TEXTO_BOTAO = format('#%02x%02x%02x', *CORES['--destaque-texto'].first).freeze
MATIZ_ALVO, SAT_ALVO, LUM_ALVO = rgb_para_hsl(*ALVO_CLARO)

# Os azuis principais do Chatwoot. Estes viram a cor do tema EXATA.
PRINCIPAIS = [[0x27, 0x81, 0xf6], [0x1f, 0x93, 0xff]].freeze

# ⚠️ Uma cor de sistema pode cair dentro da própria faixa de "azul" que procuramos
# (o royal, 229°, cai). Sem guardar o que já foi gerado, a segunda passada trocaria a
# cor de novo e o guarda do fim acusaria como sobra o que é resultado.
GERADAS = Set.new([ALVO_CLARO, ALVO_ESCURO, LINK_CLARO, LINK_ESCURO])
if SO_CONFERIR
  abort "ERRO: #{REGISTRO} não existe; rode a troca antes de conferir." unless File.exist?(REGISTRO)
  JSON.parse(File.read(REGISTRO))['geradas'].each { |h| GERADAS << h.delete('#').scan(/../).map(&:hex) }
end

# Azul do Chatwoot = matiz 195°–230° com saturação real.
#
# O intervalo é fechado de propósito. Acima de 230° começam as marcas de
# TERCEIRO que aparecem dentro do produto (Linear #5e6ad2 em 234°, Instagram
# #833ab4, #6958ad): repintar essas seria erro, não rebrand. O corte de
# saturação em 0.30 protege os CINZAS AZULADOS da interface (#374151, #73879c).
#
# ⚠️ A saturação HSL sozinha NÃO basta: o cinza-quase-preto #111827 (fundo do
# tema escuro) tem matiz 221° e saturação 0.39. O que o separa de um azul de
# verdade é a CROMA ABSOLUTA (0.086 contra 0.81 do azul principal).
def azul_do_chatwoot?(r, g, b)
  h, s, = rgb_para_hsl(r, g, b)
  croma = ([r, g, b].max - [r, g, b].min) / 255.0
  h >= 195 && h <= 230 && s >= 0.30 && croma >= 0.12
end

# Para o guarda e para o painel: a cor gerada pelo tema não conta como sobra.
def azul?(r, g, b) = !GERADAS.include?([r, g, b]) && azul_do_chatwoot?(r, g, b)

# PAINEL. A LUMINOSIDADE é preservada: a escala do tema escuro é invertida
# (--blue-3 é fundo quase preto, --blue-11 é texto claro) e, no claro, tom acima
# de 0.80 é fundo. Trocando só matiz e saturação, cada tom continua no seu papel.
# O tom forte do tema claro desce até a luminosidade da cor do tema.
def cor_do_tema(r, g, b, escuro:)
  _, s, l = rgb_para_hsl(r, g, b)
  nova =
    if PRINCIPAIS.include?([r, g, b]) then escuro ? ALVO_ESCURO : ALVO_CLARO
    elsif escuro || l > 0.62 then hsl_para_rgb(MATIZ_ALVO, [s, 0.90].min, l)
    else hsl_para_rgb(MATIZ_ALVO, SAT_ALVO, [l, LUM_ALVO].min)
    end
  GERADAS << nova
  nova
end

# Propriedades em que a cor é lida ou marca o foco: usam --destaque-link.
TRACO = /\A(?:color|fill|stroke|border(?:-\w+)*|outline(?:-color)?|--tw-ring-color|text-decoration-color)\z/
VALOR = /(?:url\("[^"]*"\)|url\([^)"]*\)|[^;])*/
COR = /\#(?<hex>\h{6})(?<alfa>\h{2})?\b|rgb\((?<r>\d{1,3}) (?<g>\d{1,3}) (?<b>\d{1,3})(?: \/ (?<op>var\([^)]*\)|[\d.]+))?\)/

# Azul principal, ou tom forte o bastante para ser texto: no claro, até 0,62 de
# luminosidade; no escuro, entre 0,40 e 0,62 (abaixo disso é borda discreta).
def traco_forte?(r, g, b, escuro)
  l = rgb_para_hsl(r, g, b).last
  azul?(r, g, b) && (PRINCIPAIS.include?([r, g, b]) || (l <= 0.62 && (!escuro || l >= 0.40)))
end

# Uma regra do painel. Devolve o texto novo e quantas cores trocou; o que não for
# traço segue para o converte().
def traco_do_painel(decls, escuro:, trocas:)
  n = 0
  fundo_cheio = decls.match?(/background(?:-color)?:\s*(?:#(?:2781f6|1f93ff)(?!\h)|rgb\((?:39 129 246|31 147 255) \/ var)/i)
  novo = decls.gsub(/(?<=\A|;)(\s*)([\w-]+)(\s*:\s*)(#{VALOR.source})/) do
    esp, prop, sep, valor = Regexp.last_match.captures
    if fundo_cheio
      # Botão cheio: a borda acompanha o fundo e a letra branca vira a letra do botão.
      if prop == 'color' && valor.match?(/\A(?:#fff(?:fff)?|rgb\(255 255 255\b.*\)|white)\z/i)
        n += 1
        valor = TEXTO_BOTAO
      end
    elsif prop.match?(TRACO)
      valor = valor.gsub(COR) do |achado|
        m = Regexp.last_match
        rgb = m[:hex] ? m[:hex].scan(/../).map(&:hex) : [m[:r], m[:g], m[:b]].map(&:to_i)
        next achado unless traco_forte?(*rgb, escuro)

        n += 1
        parte = m[:alfa] ? "#{(m[:alfa].hex / 2.55).round}%" : m[:op] && "calc(#{m[:op]} * 100%)"
        cor = parte ? "color-mix(in srgb, #{LINK_VAR} #{parte}, transparent)" : LINK_VAR
        trocas["traço #{achado.downcase[0, 22]} -> --destaque-link"] += 1
        cor
      end
    end
    "#{esp}#{prop}#{sep}#{valor}"
  end
  [novo, n]
end

# PÚBLICO. Cópia fiel da regra do master (verde da Apollo, matiz 151°): é ela
# que produziu o widget que está hoje no site dos clientes. Não mexer aqui sem
# decidir mudar o widget.
MATIZ_VERDE = 151.0
SAT_MARCA = 0.785

def verde(r, g, b, escuro:)
  _, s, l = rgb_para_hsl(r, g, b)
  return hsl_para_rgb(MATIZ_VERDE, SAT_MARCA, l) if escuro
  return hsl_para_rgb(MATIZ_VERDE, [s, 0.75].min, l) if l > 0.80
  return hsl_para_rgb(MATIZ_VERDE, [s, 0.70].max, l * 0.80) if l > 0.62

  hsl_para_rgb(MATIZ_VERDE, [s, 0.85].max, l * 0.48)
end

def converte(texto, escuro:, trocas:, publico:)
  n = 0
  # No público vale o teste do master, sem exceção para a cor do tema.
  e_azul = ->(r, g, b) { publico ? azul_do_chatwoot?(r, g, b) : azul?(r, g, b) }
  nova   = ->(r, g, b) { publico ? verde(r, g, b, escuro: escuro) : cor_do_tema(r, g, b, escuro: escuro) }
  marca  = "#{escuro ? ' (escuro)' : ''}#{publico ? ' [público]' : ''}"

  # ⚠️ TOKENS DE COR: a paleta do Chatwoot também é declarada como custom
  # property com os canais SOLTOS (--blue-9: 39 129 246;), consumida com
  # `rgb(var(--blue-9) / …)`. Sem esta troca, uma cor fica no botão e outra no texto.
  texto = texto.gsub(/(--[a-z0-9-]+\s*:\s*)(\d{1,3})([,\s]\s*)(\d{1,3})([,\s]\s*)(\d{1,3})/i) do
    pre, r, sep1, g, sep2, b = Regexp.last_match.captures
    ri, gi, bi = r.to_i, g.to_i, b.to_i
    if e_azul.(ri, gi, bi)
      # Degraus 11 e 12 da escala são texto: no painel, recebem a cor de link.
      texto_claro = !publico && !escuro && pre.match?(/-1[12]\s*:/) && rgb_para_hsl(ri, gi, bi).last <= 0.62
      nr, ng, nb = texto_claro ? LINK_CLARO : nova.(ri, gi, bi)
      trocas["token #{r} #{g} #{b} -> #{nr} #{ng} #{nb}#{marca}"] += 1
      n += 1
      "#{pre}#{nr}#{sep1}#{ng}#{sep2}#{nb}"
    else
      "#{pre}#{r}#{sep1}#{g}#{sep2}#{b}"
    end
  end

  # #rrggbbaa: o padrão de 6 dígitos NÃO pega estes (#2781f61a, #2781f680).
  texto = texto.gsub(/#([0-9a-fA-F]{6})([0-9a-fA-F]{2})\b/) do |m|
    c = Regexp.last_match(1)
    alfa = Regexp.last_match(2)
    r, g, b = [c[0, 2], c[2, 2], c[4, 2]].map { |x| x.to_i(16) }
    if e_azul.(r, g, b)
      novo = format('#%02x%02x%02x%s', *nova.(r, g, b), alfa)
      trocas["#{m.downcase} -> #{novo}#{marca}"] += 1
      n += 1
      novo
    else
      m
    end
  end

  # #rrggbb
  texto = texto.gsub(/#([0-9a-fA-F]{6})\b/) do |m|
    c = Regexp.last_match(1)
    r, g, b = [c[0, 2], c[2, 2], c[4, 2]].map { |x| x.to_i(16) }
    if e_azul.(r, g, b)
      novo = format('#%02x%02x%02x', *nova.(r, g, b))
      trocas["#{m.downcase} -> #{novo}#{marca}"] += 1
      n += 1
      novo
    else
      m
    end
  end

  # rgb(r g b): forma que o Tailwind usa com opacidade
  texto = texto.gsub(/rgb\((\d{1,3}) (\d{1,3}) (\d{1,3})/) do |m|
    r, g, b = Regexp.last_match(1).to_i, Regexp.last_match(2).to_i, Regexp.last_match(3).to_i
    if e_azul.(r, g, b)
      nr, ng, nb = nova.(r, g, b)
      trocas["rgb(#{r} #{g} #{b}) -> rgb(#{nr} #{ng} #{nb})#{marca}"] += 1
      n += 1
      "rgb(#{nr} #{ng} #{nb}"
    else
      m
    end
  end
  [texto, n]
end

# ── Quais arquivos são públicos ─────────────────────────────────────────────
abort "ERRO: #{MANIFEST} não existe; sem ele não dá para separar o widget do painel." unless File.exist?(MANIFEST)
MAN = JSON.parse(File.read(MANIFEST))
faltam = ENTRADAS_PUBLICAS - MAN.keys
abort "ERRO: entradas públicas ausentes no manifesto: #{faltam.join(', ')}." unless faltam.empty?

def fecho(chave, visto)
  return visto if visto.include?(chave)

  visto << chave
  (MAN.dig(chave, 'imports').to_a + MAN.dig(chave, 'dynamicImports').to_a).each { |i| fecho(i, visto) }
  visto
end
PUBLICOS = ENTRADAS_PUBLICAS.each_with_object(Set.new) { |e, s| fecho(e, s) }
                            .flat_map { |k| [MAN[k]['file'], *MAN[k]['css'].to_a] }
                            .map { |f| File.basename(f) }.to_set.freeze
publico = ->(arq) { PUBLICOS.include?(File.basename(arq)) }

# Dentro do painel, a cor que é gravada e aparece para o cliente final fica na regra
# pública. Cada trecho tem de ser achado na montagem; se sumir, ela para (ver abaixo).
PROTEGIDOS = [
  # paleta do seletor de cor (lista de 11 ou mais "#rrggbb")
  /\[(?:"#\h{6}",){10,}"#\h{6}"\]/,
  # cor padrão de caixa nova de site
  /channelWidgetColor:"#\h{6}"/,
  # cor inicial de central de ajuda nova (CreatePortalDialog)
  /avatarBlobId\|\|null,color:"#\h{6}"/,
  # paleta do ícone de categoria e, logo depois, a cor inicial dele (emoji-icon-picker)
  /\[(?:\{name:"[A-Z]+",value:"#\h{6}"\},){5,}\{name:"[A-Z]+",value:"#\h{6}"\}\],[\w$]+="#\h{6}"/
].freeze

NOMES_PROTEGIDOS = [
  'paleta do seletor de cor', 'cor padrão do widget',
  'cor inicial da central de ajuda', 'cores do ícone de categoria'
].freeze

trocas = Hash.new(0)
total = 0
achados_protegidos = Hash.new(0)
# Como cada trecho protegido ficou depois da troca, para o guarda do fim.
saida_protegidos = Hash.new { |h, k| h[k] = [] }

unless SO_CONFERIR
  Dir["#{ASSETS}/*.css"].sort.each do |arq|
    css = File.read(arq)
    pub = publico.(arq)
    n_arq = 0
    # Varre REGRA A REGRA para distinguir o tema escuro (seletor com .dark).
    novo = css.gsub(/([^{}]+)\{([^{}]*)\}/) do
      seletor = Regexp.last_match(1)
      decls   = Regexp.last_match(2)
      escuro = seletor.include?('.dark')
      unless pub
        decls, n = traco_do_painel(decls, escuro: escuro, trocas: trocas)
        n_arq += n
      end
      conv, n = converte(decls, escuro: escuro, trocas: trocas, publico: pub)
      n_arq += n
      "#{seletor}{#{conv}}"
    end
    # Segunda passada no arquivo inteiro, para cor fora de corpo de regra.
    novo, n_resto = converte(novo, escuro: false, trocas: trocas, publico: pub)
    n_arq += n_resto
    next if n_arq.zero?

    # O superadmin não carrega o tema: a letra escura do botão turquesa vai aqui.
    if File.basename(arq).start_with?('superadmin')
      novo += ":is(.bg-woot-400,.bg-woot-500,.bg-n-brand).text-white{color:#{TEXTO_BOTAO}}"
    end
    File.write(arq, novo)
    puts format('  %-34s %4d cores%s', File.basename(arq), n_arq, pub ? '  [público, regra anterior]' : '')
    total += n_arq
  end

  # Nos .js não há seletor; são cores de ícone e de estado, tratadas como tema claro.
  Dir["#{ASSETS}/*.js"].sort.each do |arq|
    js = File.read(arq)
    pub = publico.(arq)
    guardados = []
    unless pub
      PROTEGIDOS.each_with_index do |padrao, i|
        js = js.gsub(padrao) do |trecho|
          achados_protegidos[i] += 1
          conv, n = converte(trecho, escuro: false, trocas: trocas, publico: true)
          total += n
          guardados << conv
          saida_protegidos[i] << conv
          "@@APOLLO_PROTEGIDO_#{guardados.size - 1}@@"
        end
      end
    end
    novo, n = converte(js, escuro: false, trocas: trocas, publico: pub)
    novo = novo.gsub(/@@APOLLO_PROTEGIDO_(\d+)@@/) { guardados[Regexp.last_match(1).to_i] }
    next if n.zero? && guardados.empty?

    File.write(arq, novo)
    puts format('  %-34s %4d cores%s', File.basename(arq), n, pub ? '  [público, regra anterior]' : '')
    total += n
  end

  puts
  puts "Cor do tema (#{ORIGEM}): claro #{format('#%02x%02x%02x', *ALVO_CLARO)}, escuro #{format('#%02x%02x%02x', *ALVO_ESCURO)}"
  puts "Arquivos públicos na regra anterior: #{PUBLICOS.size}"
  puts "TOTAL de cores trocadas: #{total}"
  puts
  puts 'Mapa aplicado (as 18 mais frequentes):'
  trocas.sort_by { |_, v| -v }.first(18).each { |k, v| puts format('  %-56s x%d', k, v) }

  abort "ERRO: so #{total} trocas. A paleta do Chatwoot provavelmente mudou nesta versao." if total < 300
  abort 'ERRO: paleta do seletor de cor não encontrada no painel.' if achados_protegidos[0].zero?
  abort "ERRO: cor padrão do widget achada #{achados_protegidos[1]} vezes (esperava 1)." unless achados_protegidos[1] == 1
  abort "ERRO: cor inicial da central de ajuda achada #{achados_protegidos[2]} vezes (esperava 1)." unless achados_protegidos[2] == 1
  abort "ERRO: cores do ícone de categoria achadas #{achados_protegidos[3]} vezes (esperava 1)." unless achados_protegidos[3] == 1

  # Guarda dos trechos protegidos: nenhum pode sair com a cor do tema (ex.: a central
  # de ajuda nova nascendo com o turquesa do Desk, que tem pouco contraste na página
  # pública). Vale mesmo que a cor de origem já venha igual à do tema numa versão nova.
  cores_do_tema = GERADAS.map { |c| format('#%02x%02x%02x', *c) }
  saida_protegidos.each do |i, trechos|
    achou = cores_do_tema.select { |c| trechos.any? { |t| t.downcase.include?(c) } }
    abort "ERRO: #{NOMES_PROTEGIDOS[i]} saiu com a cor do tema (#{achou.join(' ')})." unless achou.empty?
  end

  File.write(REGISTRO, JSON.pretty_generate(
    'origem' => ORIGEM,
    'geradas' => GERADAS.map { |c| format('#%02x%02x%02x', *c) }.sort,
    'publicos' => PUBLICOS.to_a.sort
  ))
end

# ── Guarda: conferir o EFEITO, não o exit code ──────────────────────────────
# Olha as TRÊS formas (hex, hex com alfa e token). Um guarda que aprova o que
# não inspeciona é pior que nenhum.
def conta_azuis(txt)
  n = txt.scan(/#([0-9a-fA-F]{6})(?![0-9a-fA-F])/).count do |(c)|
    r, g, b = [c[0, 2], c[2, 2], c[4, 2]].map { |x| x.to_i(16) }
    azul?(r, g, b)
  end
  n += txt.scan(/#([0-9a-fA-F]{6})[0-9a-fA-F]{2}\b/).count do |(c)|
    r, g, b = [c[0, 2], c[2, 2], c[4, 2]].map { |x| x.to_i(16) }
    azul?(r, g, b)
  end
  n + txt.scan(/--[a-z0-9-]+\s*:\s*(\d{1,3})[,\s]\s*(\d{1,3})[,\s]\s*(\d{1,3})/i)
         .count { |(r, g, b)| azul?(r.to_i, g.to_i, b.to_i) }
end

restos = Dir["#{ASSETS}/*.css", "#{ASSETS}/*.js"].filter_map do |arq|
  n = conta_azuis(File.read(arq))
  "#{File.basename(arq)}: #{n}" if n.positive?
end
abort "ERRO: ainda restam azuis em css/js: #{restos.join(' · ')}" unless restos.empty?

# A cor do tema não pode vazar para o que o cliente final vê.
cores_tema = GERADAS.map { |c| format('%02x%02x%02x', *c) }
vazou = Dir["#{ASSETS}/*.css", "#{ASSETS}/*.js"].select { |a| publico.(a) }.filter_map do |arq|
  t = File.read(arq).downcase
  achou = cores_tema.select { |c| t.include?("##{c}") }
  "#{File.basename(arq)}: #{achou.map { |c| "##{c}" }.join(' ')}" unless achou.empty?
end
abort "ERRO: cor do tema em arquivo público: #{vazou.join(' · ')}" unless vazou.empty?

puts
puts 'OK: nenhum azul de interface restante em css/js e nenhuma cor do tema nas páginas públicas.'
