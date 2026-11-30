# Documentação de rastreabilidade

Este diretório registra o que se pretende fazer no código, o que foi feito, por quê e com qual ajuda de IA.
O guia de execução continua sendo o [README da raiz](../README.md).

## Duas pastas, duas perguntas

| Pasta | Responde | Tempo verbal | Pode ser editado? |
|---|---|---|---|
| [`implementacoes/`](implementacoes/) | O que **vamos** fazer e por quê | Intenção | Sim, até ser concluído ou cancelado |
| [`registros/`](registros/) | O que **foi** feito e como | Fato | Não. Correções entram em um registro novo |

## Fluxo

1. **Planejar.** Mudança não trivial começa com um `PLAN-NNNN` (modelo: [`implementacoes/_MODELO.md`](implementacoes/_MODELO.md)).
2. **Aprovar.** Uma pessoa muda o status de `proposto` para `aprovado`.
3. **Executar e registrar.** Cada sessão de trabalho gera um `REG-NNNN` (modelo: [`registros/_MODELO.md`](registros/_MODELO.md)), no mesmo commit da mudança.
4. **Ligar ao commit.** A mensagem do commit leva o trailer `Registro: REG-NNNN`.
5. **Fechar.** O plano recebe o ID do registro e, quando todos os critérios de aceite forem atendidos, status `concluido`.

## Quando cada documento é obrigatório

| Mudança | Plano | Registro |
|---|---|---|
| Funcionalidade nova, refatoração, mudança de método experimental, métrica, split, slicing, supressão ou contrato de dados | Sim | Sim |
| Correção localizada de bug | Não | Sim |
| Alteração em `config.yaml` ou `configs/` que afete resultados | Não | Sim |
| Erro de digitação, formatação | Não | Não |

Registro sem plano usa `plano: nenhum`.

## Regras

- **IDs** são sequenciais por pasta e nunca reutilizados. Arquivo: `PLAN-0001-resumo-curto.md`, `REG-0001-resumo-curto.md`.
- **Status de plano:** `proposto` → `aprovado` → `em-andamento` → `concluido`. Saídas alternativas: `cancelado`, `substituido` (indicar por qual).
- **Registro é imutável** depois de commitado. Para corrigir, crie outro com `corrige: REG-NNNN`.
- **Prompts são transcritos literalmente**, todos e em ordem, inclusive os de correção de rumo.
- **Nunca registrar** senhas, tokens, chaves ou dados pessoais. Substitua por `[removido: motivo]`.
- **Verificação é declarada com honestidade:** o que foi executado, o resultado, e o que não foi testado.
- **Trabalho sem IA** também é registrado, com `agente: nenhum`.

## Rastreando

```bash
git log --grep "Registro: REG-0001"          # commit de um registro
git log --format='%h %s' -- src/slicing/     # commits que tocaram um caminho
grep -rl "src/slicing" docs/registros/       # registros que citam um caminho
grep -rl "PLAN-0001" docs/registros/         # execuções de um plano
```

O hash do commit não é escrito dentro do registro, porque o registro faz parte do próprio commit.
A ligação é feita pelo trailer. Em *squash merge*, preserve os trailers na mensagem final.

## Índice

### Planos

| ID | Título | Status | Registros |
|---|---|---|---|
| [PLAN-0001](implementacoes/PLAN-0001-alinhar-readme-e-codigo.md) | Alinhar README, dependências e código | em-andamento | REG-0002 a REG-0005 |

### Registros

| ID | Data | Título | Plano |
|---|---|---|---|
| [REG-0001](registros/REG-0001-estrutura-docs-e-auditoria.md) | 2026-11-30 | Estrutura de `docs/` e auditoria inicial | nenhum |
| [REG-0002](registros/REG-0002-alinhamento-fluxo-experimental.md) | 2026-11-30 | Alinhamento inicial ao fluxo experimental | PLAN-0001 |
| [REG-0003](registros/REG-0003-unificar-compara-detectores.md) | 2026-11-30 | Unificar compara_detectores_torch no repositório | PLAN-0001 |
| [REG-0004](registros/REG-0004-baselines-e-limpeza.md) | 2026-11-30 | Baselines all_640 no main.py e remoção de código e citações órfãs | PLAN-0001 |
| [REG-0005](registros/REG-0005-manifests-treino-avaliacao.md) | 2026-11-30 | Treino grava pesos e manifests no layout do avaliador | PLAN-0001 |
