---
id: PLAN-0001
titulo: "Alinhar README, dependências e código"
status: em-andamento
criado_em: 2026-11-30
autor: "Claude Code (a pedido de robertopfneto)"
aprovado_por: ""
aprovado_em: ""
registros: [REG-0002, REG-0003, REG-0004, REG-0005]
substituido_por: ""
---

# PLAN-0001 — Alinhar README, dependências e código

## Motivação
A auditoria do [REG-0001](../registros/REG-0001-estrutura-docs-e-auditoria.md) (itens A1 a A12)
mostrou que um clone novo não consegue seguir o README até o fim.

## Objetivo e fora de escopo
Fazer o README descrever o que o repositório realmente executa e corrigir as referências quebradas.
Fora de escopo: alterar o método de slicing, as métricas ou rodar novos experimentos.

## Decisões
Tomadas pelo responsável em 2026-11-30 (REG-0002):
- O fluxo principal é recorte (`main.py`) → treino no submódulo `compara_detectores_torch` → avaliação (`geraResultados.py`).
- A API é auxiliar e fica fora do fluxo experimental.
- O compara deixa de ser submódulo e é incorporado em `train_model/compara_detectores_torch/`,
  copiado de `slice_api_moule` @ `d8d5e36` (REG-0003).

- `all_640` = resize direto e `all_640_letterbox` = letterbox, ambos gerados pelo `main.py` (REG-0004).
- `scripts/`, `dashboards/` e `src/train/train.py` removidos ou descitados (REG-0004).

- A14 corrigido no treino: nome da variante a partir do peso, mesma pasta para pesos e manifest (REG-0005).

Em aberto:
1. A15: `src/dataset_contract.py` do compara nunca foi versionado; trazer o original da máquina de treino.

## Alternativas consideradas
| Alternativa | Prós | Contras | Decisão |
|---|---|---|---|
| Corrigir só o README | Rápido, sem risco no código | Avaliação e API seguem dependendo de código ausente | em aberto |
| Corrigir README e código | Clone novo funciona | Exige as decisões acima | recomendada |

## Passos
- [x] 1. (A1, A3) Compara incorporado ao repositório (REG-0003); import tardio do DETR (REG-0002).
- [x] 2. (A2) Citações a `scripts/` e `dashboards/` removidas (REG-0004).
- [x] 3. (A4) Trocar `image_path` por `image_name` no exemplo da API.
- [x] 4. (A5) Documentar `PYTHONPATH=src` ou `./run.sh`.
- [x] 5. (A6) Declarar `scipy` em `requirements.txt` e documentar os pacotes R.
- [x] 6. (A7, A14) Layout dos manifests unificado: preflight (REG-0002), `src/train/train.py` removido (REG-0004), compara grava em `<MODELO>/` (REG-0005).
- [ ] 10. (A15) Versionar `train_model/compara_detectores_torch/src/dataset_contract.py`.
- [x] 7. (A8) Registrar o marcador `integration` e excluí-lo da execução padrão.
- [x] 8. (A9) Ignorar `pesos/`, `models/`, `results/` e `*.pt`.
- [x] 9. (A10, A11, A12, A13) Filtro do R, escopo da API, nome do diretório (REG-0002) e baselines (REG-0004).

## Arquivos afetados
`README.md`, `.gitignore`, `requirements.txt`, `src/inference/engine.py`, `src/train/train.py`,
`geraResultados.py`, `tests/test_preflight.py`, configuração do pytest.

## Impacto nos experimentos
Os passos 6 e 9 podem mudar onde os checkpoints são procurados ou como os baselines são gerados.
Confirmar a origem dos resultados já publicados antes de alterar.

## Critérios de aceite
- [ ] Em um clone limpo, `pip install -r requirements.txt` seguido de `pytest` passa sem dados locais.
- [ ] `python -c "import sys; sys.path.insert(0, 'src'); import inference.engine"` não falha.
- [ ] Todo caminho citado no README existe no repositório ou está marcado como local/externo.
- [ ] O exemplo `curl` do README seleciona a imagem informada.

## Riscos e reversão
Cada passo em commit separado, reversível com `git revert`.

## Agente usado no planejamento
Mesma sessão e prompt do REG-0001.
