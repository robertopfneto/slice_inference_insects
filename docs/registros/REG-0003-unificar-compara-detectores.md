---
id: REG-0003
titulo: "Unificar compara_detectores_torch no repositório"
data: 2026-11-30
responsavel: "robertopfneto"
revisado_por: pendente
plano: PLAN-0001
corrige: nenhum
commit_base: a68115d
agente: "Claude Code 2.1.332"
modelo: "Claude Opus 5.5 (claude-opus-5-5)"
---

# REG-0003 — Unificar `compara_detectores_torch` no repositório

## Motivação
As alterações no compara só funcionam junto com este código. Manter o compara como submódulo
separava em dois repositórios mudanças que dependem uma da outra. O responsável decidiu trazer o
código para cá e registrar a origem.

## Prompts

```text
antes eu tratava como submodulo, mas estou pensando em unificar tudo para ficar mais tranquilo de trabalhar no codigo, uma vez que as mudanças do compara nao funcionam sem esse codigo. A gente so deixa registrado que o compara foi clonado de gihub.com/inovisao/compara_detectores_torch
```

O agente perguntou qual versão trazer e onde colocá-la. Respostas do responsável:
- Fonte: branch `slice_api_moule` (opção recomendada).
- Destino: manter `train_model/compara_detectores_torch/` (opção recomendada).

Instruções persistentes em vigor: nenhuma.

## Origem
- Repositório: https://github.com/Inovisao/compara_detectores_torch
- Branch `slice_api_moule`, commit `d8d5e3638f1df3d0d69daf1d722f70651620d417` (2026-08-08), clonado do
  GitHub em 2026-11-30.
- Por que esse branch: é o único que tem `scripts/validate_dataset_contract.py` e as variáveis
  `DATASET_ROOT`, `MODEL_CHECKPOINTS_ROOT` e `EVAL_MODELS_ROOT` que o README usa. Também tem o módulo
  `Detectors/Detr/detection/detr/model.py` importado por `src/inference/engine.py`.
- Descartados:
  - o clone local `~/development/sementes/compara_detectores_torch`: está no branch `yolov5_tph`, tem
    alterações não commitadas do projeto de sementes e não tem o contrato de folds;
  - `master` (`0f9440a`): também não tem o contrato de folds.

## Alterações
| Arquivo | O que mudou | Por quê |
|---|---|---|
| `train_model/compara_detectores_torch/**` | 182 arquivos, cópia idêntica do commit acima, via `git archive` | Unificação |
| `train_model/compara_detectores_torch/ORIGEM.md` | Novo: URL, branch, commit e data | Rastrear a origem junto do código |
| `.gitignore` | `scripts` → `/scripts` | O padrão sem barra ignoraria `train_model/.../scripts/` |
| `README.md` | Instalação sem submódulo; seção "Training Code" com origem e contrato; política do que vai para o Git | O submódulo deixou de existir |
| `src/inference/engine.py` | A mensagem de erro do import do DETR aponta para as dependências, não para o submódulo | Coerência com a unificação |

Três arquivos versionados no upstream são ignorados pelo `.gitignore` do próprio compara e foram
adicionados com `git add -f`:
`src/Detectors/Detr/detection/rtdetr/readme.txt`, `src/Detectors/Detr/utils/detection/datasets.py` e
`src/utils/detection/datasets.py`.

## Achado A14: manifests do treino e do avaliador não se encontram
- O compara (`src/main.py`, `_write_checkpoint_manifest`) grava em
  `models/<setup>/fold_N/{yolo,faster_rcnn,detr}/manifest.json`, um diretório por arquitetura.
- O `geraResultados.py` lê `models/<setup>/fold_N/<MODELO>/manifest.json`, com `MODELO` igual a
  `YOLOV8N`, `Faster` ou `detr`.
- Só o DETR coincide. A ponte era o `scripts/maintenance/link_pesos_checkpoints.py`, ausente.
- O `tests/test_preflight.py` original verificava o layout do compara; desde o REG-0002 verifica o do
  avaliador. Até a ponte existir, `pytest -m integration` falha para YOLO e Faster.

## Verificação
- Antes do `git add`, conferi que nenhum arquivo do compara tem credenciais (o token do Telegram vem
  de variável de ambiente) nem binários.
- `git diff --cached --name-only -- train_model/compara_detectores_torch` lista 182 arquivos, igual ao
  número de arquivos versionados no commit de origem (`ORIGEM.md` foi adicionado depois).
- `python3 -m py_compile src/inference/engine.py`: OK.
- **Não executados:** treino, avaliação e testes do compara. Os testes do compara (`train_model/.../tests`)
  ficam fora do `pytest` da raiz (`testpaths = tests`).

## Impacto nos experimentos
Nenhum por ora. O código de treino é o mesmo do commit de origem. Se os pesos já treinados vieram de
uma versão local diferente desse commit, os resultados antigos não são reproduzíveis exatamente com
esta cópia.

## Pendências
- Confirmar que os experimentos já feitos usaram `slice_api_moule` @ `d8d5e36` ou registrar a diferença.
- Resolver A14 (PLAN-0001, passo 6).
