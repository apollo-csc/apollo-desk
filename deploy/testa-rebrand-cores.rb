# ApolloDesk — prova do deploy/rebrand-cores.rb nas cores que o painel grava e o
# cliente final vê (APOLLO-689).
#
#   ruby deploy/testa-rebrand-cores.rb
#
# Não precisa de Docker, de Rails nem da imagem: monta uma pasta pública FICTÍCIA
# num diretório temporário (manifesto do Vite, desk.css do repositório e um .js de
# painel com os quatro trechos protegidos) e roda o script contra ela com
# REBRAND_RAIZ. Nada fora do diretório temporário é tocado.
# Sai com código 1 se alguma conferência falhar.
require 'json'
require 'open3'
require 'tmpdir'
require 'fileutils'

AQUI   = File.expand_path(__dir__)
SCRIPT = File.join(AQUI, 'rebrand-cores.rb')
DESK   = File.join(AQUI, '..', 'brand', 'tema', 'desk.css')

AZUL_CHATWOOT = '#2781F6'.freeze
VERDE_MASTER  = '#058346'.freeze # o que a central de ajuda nova tem hoje em produção
COR_DO_DESK   = File.read(DESK)[/--destaque:\s*(#\h{6})/, 1].downcase

PALETA    = '["#4D4D4D","#999999","#FFFFFF","#F44E3B","#FE9200","#FCDC00","#DBDF00","#A4DD00","#68CCCA","#73D8FF","#AEA1FF"]'.freeze
WIDGET    = 'channelWidgetColor:"#009CE0"'.freeze
CATEGORIA = '[{name:"SLATE",value:"#64748B"},{name:"RED",value:"#EF4444"},{name:"ORANGE",value:"#F97316"},' \
            '{name:"AMBER",value:"#F59E0B"},{name:"GREEN",value:"#22C55E"},{name:"BLUE",value:"#3B82F6"}],iNt="#3B82F6"'.freeze
central = ->(cor) { "slug:a,avatarBlobId:b.avatarBlobId||null,color:\"#{cor}\"" }

falhas = []
confere = lambda do |nome, ok, detalhe = nil|
  puts "  #{ok ? 'ok   ' : 'FALHA'} #{nome}#{ok || detalhe.nil? ? '' : " | #{detalhe}"}"
  falhas << nome unless ok
end

# Monta a pasta pública fictícia e roda o script. Devolve [saída, status, js do painel].
roda = lambda do |js_painel|
  Dir.mktmpdir('rebrand-teste') do |raiz|
    assets = File.join(raiz, 'vite', 'assets')
    FileUtils.mkdir_p([assets, File.join(raiz, 'vite', '.vite'), File.join(raiz, 'apollo-tema')])
    FileUtils.cp(DESK, File.join(raiz, 'apollo-tema', 'desk.css'))
    manifesto = %w[widget sdk survey portal].to_h do |e|
      File.write(File.join(assets, "#{e}-x.js"), 'var a=1;')
      ["entrypoints/#{e}.js", { 'file' => "assets/#{e}-x.js" }]
    end
    manifesto['entrypoints/dashboard.js'] = { 'file' => 'assets/dashboard-x.js' }
    File.write(File.join(raiz, 'vite', '.vite', 'manifest.json'), JSON.generate(manifesto))
    # O script exige ao menos 300 trocas: azul do Chatwoot repetido no CSS do painel.
    File.write(File.join(assets, 'dashboard-x.css'), ".b{color:#{AZUL_CHATWOOT}}" * 320)
    File.write(File.join(assets, 'dashboard-x.js'), js_painel)
    saida, status = Open3.capture2e({ 'REBRAND_RAIZ' => raiz }, RbConfig.ruby, SCRIPT)
    [saida, status, File.read(File.join(assets, 'dashboard-x.js'))]
  end
end

painel = ->(cor_central) { "x=#{PALETA};y={#{WIDGET}};z={#{central.(cor_central)}};w=#{CATEGORIA};b=\"#{AZUL_CHATWOOT}\";" }

puts "Cor do Desk lida de brand/tema/desk.css: #{COR_DO_DESK}"

puts '1) Montagem normal: central de ajuda nova com o azul do Chatwoot'
saida, status, js = roda.(painel.(AZUL_CHATWOOT))
confere.('o script termina sem erro', status.success?, saida.lines.last(3).join.strip)
cor = js[/avatarBlobId\|\|null,color:"(#\h{6})"/, 1].to_s.downcase
confere.("central de ajuda nova nasce com #{VERDE_MASTER} (igual à master)", cor == VERDE_MASTER.downcase, "veio #{cor}")
confere.("central de ajuda nova não nasce com a cor do Desk (#{COR_DO_DESK})", cor != COR_DO_DESK, "veio #{cor}")
confere.('o restante do painel recebe a cor do tema', js.include?("b=\"#{COR_DO_DESK}\""), js[/b="#\h{6}"/])

puts '2) Trecho da central de ajuda chega já com a cor do Desk (versão nova do Chatwoot)'
saida, status, = roda.(painel.(COR_DO_DESK))
confere.('a montagem para', !status.success?)
confere.('com a mensagem certa', saida.include?('cor inicial da central de ajuda saiu com a cor do tema'), saida.lines.last.to_s.strip)

puts '3) Trecho da central de ajuda some do painel'
saida, status, = roda.(painel.(AZUL_CHATWOOT).sub('avatarBlobId||null,', ''))
confere.('a montagem para', !status.success?)
confere.('com a mensagem certa', saida.include?('cor inicial da central de ajuda achada 0 vezes'), saida.lines.last.to_s.strip)

puts
if falhas.empty?
  puts 'OK: todas as conferências passaram.'
else
  puts "FALHOU: #{falhas.size} conferência(s): #{falhas.join(' · ')}"
  exit 1
end
