# ApolloDesk — garante que os administradores gerais da Apollo estejam em
# TODAS as empresas.
#
# Rodar:  docker cp deploy/admins-gerais.rb apollo-desk-rails:/tmp/
#         docker cp <lista>.json apollo-desk-rails:/tmp/admins-gerais.json
#         docker exec apollo-desk-rails bundle exec rails runner /tmp/admins-gerais.rb
#
# A LISTA NÃO FICA NO REPOSITÓRIO: vem de um arquivo JSON, que precisa existir
# antes do uso. Modelo: deploy/admins-gerais.exemplo.json. Caminho: variável
# ADMINS_GERAIS_ARQUIVO; sem ela, admins-gerais.json ao lado deste script.
# Permissão restrita: só quem roda o script precisa ler (chmod 600).
# Arquivo ausente ou incompleto: para com erro antes de mexer no banco. Só
# aceita e-mail @apollosolution.com.br, porque quem está na lista vira
# administrador de todas as empresas (e o modelo sem editar é recusado).
#
# É idempotente e re-executável: rodar de novo não duplica nada. O
# cria-empresa.rb chama a mesma lista, então empresa nova já nasce com eles —
# senão a próxima seria criada sem, e ninguém notaria até precisar entrar.
#
# ⚠️ ISTO DÁ ACESSO A CONVERSA DE CLIENTE, e é uma decisão, não um detalhe.
# Administrador de uma empresa aqui lê TODO o atendimento dela — inclusive as
# conversas com os clientes DELA (o "cliente do cliente"). É coerente com o
# modelo de MSP que a casa já pratica: no ApolloAuth as mesmas pessoas estão em
# `co-<empresa>-admin` de cada cliente. Mas precisa estar no contrato e no DPA,
# porque é acesso a dado pessoal de terceiro.

require 'json'

arquivo_admins = ENV['ADMINS_GERAIS_ARQUIVO'].presence || File.expand_path('admins-gerais.json', __dir__)
recusa = lambda do |motivo|
  abort "ERRO: #{motivo}\nArquivo: #{arquivo_admins}\n" \
        'Modelo: deploy/admins-gerais.exemplo.json. Nada foi alterado no banco.'
end

lista = begin
  JSON.parse(File.read(arquivo_admins, encoding: 'UTF-8'))
rescue Errno::ENOENT
  recusa.call('a lista de administradores gerais não existe')
rescue SystemCallError => e
  recusa.call("não foi possível ler a lista (#{e.class})")
rescue JSON::ParserError, EncodingError
  recusa.call('a lista não é um JSON válido em UTF-8')
end
recusa.call('a lista precisa ter pelo menos uma pessoa') unless lista.is_a?(Array) && lista.any?

admins = {}
lista.each.with_index(1) do |pessoa, n|
  nome, email = pessoa.is_a?(Hash) ? pessoa.values_at('nome', 'email').map { |v| v.to_s.strip } : ['', '']
  email = email.downcase
  recusa.call("pessoa #{n}: falta o nome") if nome.empty?
  recusa.call("pessoa #{n}: o e-mail precisa ser @apollosolution.com.br") unless email.match?(/\A[a-z0-9._+-]+@apollosolution\.com\.br\z/)
  recusa.call("pessoa #{n}: e-mail repetido") if admins.key?(email)
  admins[email] = nome
end

# O cria-empresa.rb carrega este arquivo duas vezes: a primeira só para conferir
# a lista ANTES de criar a empresa, a segunda para valer.
return if $admins_gerais_so_confere

puts '── administradores gerais em todas as empresas ──'

usuarios = admins.map do |email, nome|
  u = User.find_by(email: email)
  if u.nil?
    # Senha aleatória e descartada: a entrada é pelo ApolloAuth (SSO). Estas
    # pessoas já existem no IdP, então o casamento por e-mail funciona.
    u = User.create!(name: nome, email: email,
                     password: "Ap#{SecureRandom.hex(20)}!9", confirmed_at: Time.current)
    puts "  + usuário criado: #{nome}"
  end
  u
end

Account.find_each do |conta|
  usuarios.each do |u|
    vinculo = AccountUser.find_by(account: conta, user: u)
    if vinculo.nil?
      AccountUser.create!(account: conta, user: u, role: :administrator)
      puts format('  + %-24s -> %s', u.name, conta.name)
    elsif vinculo.role != 'administrator'
      # Não silenciar: se alguém rebaixou o admin geral a agente, isso é
      # informação, não algo para corrigir sem avisar.
      vinculo.update!(role: :administrator)
      puts format('  ~ %-24s -> %s (era %s, promovido)', u.name, conta.name, vinculo.role_previously_was)
    end
  end
end

# ── Conferir o EFEITO, não o exit code ─────────────────────────────────────
puts
puts '── conferindo ─────────────────────────────'
falhas = []
Account.find_each do |conta|
  nomes = AccountUser.where(account: conta, role: :administrator)
                     .joins(:user).pluck('users.email')
  faltando = admins.keys - nomes
  falhas << "#{conta.name}: falta #{faltando.join(', ')}" if faltando.any?
  puts format('  %-24s %d administrador(es)', conta.name, nomes.size)
end

if falhas.any?
  puts
  falhas.each { |f| puts "  ERRO: #{f}" }
  exit 1
end
puts
puts "OK: os #{admins.size} administradores gerais estão nas #{Account.count} empresas."
