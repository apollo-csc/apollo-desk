# -*- coding: utf-8 -*-
# Piloto "caixa Equipe" no Desk: caixa API sem canal externo + salas (conversas) com participantes.
# Roda no apollo-prod com o token em variavel de ambiente T (nunca impresso). Idempotente: reaproveita caixa/sala pelo nome.
#
# A conta, as salas e os ids de usuario NAO ficam no repositorio: vem de um arquivo JSON, que precisa existir antes do uso.
#   Modelo:  deploy/caixa-equipe.exemplo.json (os zeros sao para trocar; com eles o script recusa o arquivo)
#   Caminho: variavel CAIXA_EQUIPE_ARQUIVO; sem ela, caixa-equipe.json ao lado deste script (ignorado pelo Git)
# Permissao restrita: so quem roda o script precisa ler (chmod 600).
# Arquivo ausente ou incompleto: para com erro antes de qualquer chamada ao Desk.
# O nome da sala e a chave: nome diferente do que ja existe no Desk cria outra sala.
import json, os, sys, urllib.request

ARQUIVO = os.environ.get("CAIXA_EQUIPE_ARQUIVO") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "caixa-equipe.json")

def para(motivo):
    sys.exit("ERRO: %s\nArquivo: %s\nModelo: deploy/caixa-equipe.exemplo.json. Nenhuma chamada foi feita ao Desk." % (motivo, ARQUIVO))

def id_valido(v):
    return type(v) is int and v > 0

def le_config():
    try:
        with open(ARQUIVO, encoding="utf-8") as f:
            cfg = json.load(f)
    except FileNotFoundError:
        para("o arquivo de configuracao nao existe")
    except OSError as e:
        para("nao foi possivel ler o arquivo (%s)" % type(e).__name__)
    except ValueError:
        para("o arquivo nao e um JSON valido em UTF-8")
    if not isinstance(cfg, dict) or not id_valido(cfg.get("conta")):
        para('"conta" precisa ser o numero da conta, maior que zero')
    salas = cfg.get("salas")
    if not isinstance(salas, list) or not salas:
        para('"salas" precisa ter pelo menos uma sala')
    lidas = []
    for n, sala in enumerate(salas, 1):
        nome = sala.get("nome") if isinstance(sala, dict) else None
        if not isinstance(nome, str) or not nome.strip() or nome != nome.strip():
            para('sala %d: "nome" vazio ou com espaco sobrando' % n)
        if nome in [x for x, _ in lidas]:
            para('sala %d: "nome" repetido' % n)
        usuarios = sala.get("usuarios")
        if not isinstance(usuarios, list) or not usuarios or not all(id_valido(u) for u in usuarios):
            para('sala %d: "usuarios" precisa ter ids maiores que zero' % n)
        lidas.append((nome, usuarios))
    return cfg["conta"], lidas

CONTA, SALAS = le_config()
if not os.environ.get("T"):
    para("falta o token na variavel de ambiente T")
B = "https://app.apollodesk.com.br/api/v1/accounts/%d" % CONTA
H = {"Api-Access-Token": os.environ["T"], "Content-Type": "application/json"}

def api(method, path, body=None):
    data = json.dumps(body, ensure_ascii=True).encode("ascii") if body is not None else None
    req = urllib.request.Request(B + path, data=data, method=method, headers=H)
    with urllib.request.urlopen(req) as r:
        raw = r.read().decode("utf-8")
    return json.loads(raw) if raw.strip() else {}

membros = sorted({u for _, us in SALAS for u in us})

caixas = api("GET", "/inboxes")["payload"]
cx = next((c for c in caixas if c["name"] == "Equipe"), None)
if not cx:
    cx = api("POST", "/inboxes", {"name": "Equipe", "enable_auto_assignment": False, "channel": {"type": "api", "webhook_url": ""}})
api("PATCH", "/inboxes/%d" % cx["id"], {"enable_auto_assignment": False})
api("PATCH", "/inbox_members", {"inbox_id": cx["id"], "user_ids": membros})
print("caixa Equipe id", cx["id"], "| membros", len(membros))

for nome, users in SALAS:
    achados = api("GET", "/contacts/search?q=" + urllib.request.quote(nome))["payload"]
    ct = next((c for c in achados if c["name"] == nome), None)
    if not ct:
        ct = api("POST", "/contacts", {"name": nome, "inbox_id": cx["id"]})["payload"]["contact"]
    convs = api("GET", "/contacts/%d/conversations" % ct["id"])["payload"]
    cv = next((c for c in convs if c["inbox_id"] == cx["id"]), None)
    if not cv:
        ci = next(i for i in api("GET", "/contacts/%d" % ct["id"])["payload"]["contact_inboxes"] if i["inbox"]["id"] == cx["id"])
        cv = api("POST", "/conversations", {"inbox_id": cx["id"], "contact_id": ct["id"], "source_id": ci["source_id"], "status": "open"})
    api("PATCH", "/conversations/%d/participants" % cv["id"], {"user_ids": users})
    part = api("GET", "/conversations/%d/participants" % cv["id"])
    print(nome, "| contato", ct["id"], "| conversa", cv["id"], "| participantes", sorted(p["id"] for p in part))
