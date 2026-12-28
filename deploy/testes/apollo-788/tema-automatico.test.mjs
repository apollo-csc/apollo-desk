// Testes da migração única do tema automático do ApolloDesk (APOLLO-788).
// Uso: node --test deploy/testes/apollo-788/tema-automatico.test.mjs
// Roda o trecho marcado do brand/login/login-apollo.js com um armazenamento de
// mentira e imita como o Chatwoot 4.17 lê a escolha (themeHelper.js).
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import vm from "node:vm";

const fonte = readFileSync(new URL("../../../brand/login/login-apollo.js", import.meta.url), "utf8");
const INICIO = "/* TEMA-AUTOMATICO:INICIO */";
const FIM = "/* TEMA-AUTOMATICO:FIM */";
const trecho = fonte.slice(fonte.indexOf(INICIO), fonte.indexOf(FIM));

function armazenamento(inicial = {}) {
  const dados = new Map(Object.entries(inicial));
  return {
    getItem: (k) => (dados.has(k) ? dados.get(k) : null),
    setItem: (k, v) => void dados.set(k, String(v)),
    removeItem: (k) => void dados.delete(k),
    dados,
  };
}
function carregar(guarda) {
  vm.runInNewContext(trecho, { window: { localStorage: guarda } });
}
// Igual ao setColorTheme do Chatwoot 4.17.1: devolve true quando a tela fica escura.
function telaEscura(guarda, aparelhoEscuro) {
  let escolha = guarda.getItem("color_scheme");
  try {
    escolha = typeof escolha === "string" ? JSON.parse(escolha) : escolha;
  } catch {
    /* fica o texto */
  }
  escolha = escolha || "auto";
  return (escolha === "auto" && aparelhoEscuro) || escolha === "dark";
}

test("o trecho marcado existe, uma vez, e vem antes do código do login", () => {
  assert.equal(fonte.split(INICIO).length, 2);
  assert.equal(fonte.split(FIM).length, 2);
  assert.ok(fonte.indexOf(INICIO) < fonte.indexOf(FIM));
  assert.ok(fonte.indexOf(FIM) < fonte.indexOf("var ROTAS ="));
  assert.ok(fonte.indexOf("__apolloGuardaIdb") < fonte.indexOf(INICIO), "a guarda do banco local continua primeiro");
});

for (const antiga of ["light", "dark"]) {
  test(`quem tinha "${antiga}" gravado passa a seguir o aparelho, nos dois sentidos`, () => {
    const g = armazenamento({ color_scheme: antiga, "color_scheme:ts": "1" });
    carregar(g);
    assert.equal(g.getItem("color_scheme"), null);
    assert.equal(g.getItem("color_scheme:ts"), null);
    assert.equal(g.getItem("apollo_tema_migrado"), "1");
    assert.equal(telaEscura(g, true), true);
    assert.equal(telaEscura(g, false), false);
  });
}

test("navegador novo: abre em Sistema e fica marcado", () => {
  const g = armazenamento();
  carregar(g);
  assert.equal(g.getItem("apollo_tema_migrado"), "1");
  assert.equal(telaEscura(g, true), true);
  assert.equal(telaEscura(g, false), false);
});

test("depois da migração, a escolha da pessoa fica (migração não repete)", () => {
  const g = armazenamento({ color_scheme: "light" });
  carregar(g);
  for (const [escolha, noEscuro, noClaro] of [
    ["dark", true, true],
    ["light", false, false],
    ["auto", true, false],
  ]) {
    g.setItem("color_scheme", escolha); // a pessoa escolhe na tela
    carregar(g); // recarrega a página
    carregar(g);
    assert.equal(g.getItem("color_scheme"), escolha);
    assert.equal(telaEscura(g, true), noEscuro);
    assert.equal(telaEscura(g, false), noClaro);
  }
});

test("não toca em nenhuma outra chave do navegador", () => {
  const g = armazenamento({ color_scheme: "dark", draftMessages: "{}", recentSearches: "[]", outra: "x" });
  carregar(g);
  assert.deepEqual([...g.dados.keys()].sort(), ["apollo_tema_migrado", "draftMessages", "outra", "recentSearches"]);
});

test("armazenamento bloqueado não quebra a página", () => {
  const erro = () => {
    throw new Error("bloqueado");
  };
  assert.doesNotThrow(() => carregar({ getItem: erro, setItem: erro, removeItem: erro }));
  assert.doesNotThrow(() => vm.runInNewContext(trecho, { window: {} }));
  assert.doesNotThrow(() =>
    vm.runInNewContext(trecho, {
      window: Object.defineProperty({}, "localStorage", { get: erro }),
    }),
  );
});

test("armazenamento cheio não trava a página", () => {
  // Armazenamento cheio: removeItem funciona, setItem falha. A página segue e a escolha antiga saiu.
  const g = armazenamento({ color_scheme: "dark" });
  g.setItem = () => {
    throw new Error("cheio");
  };
  assert.doesNotThrow(() => carregar(g));
  assert.equal(g.getItem("color_scheme"), null);
});
