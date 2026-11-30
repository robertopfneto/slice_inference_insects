---
id: REG-0005
titulo: "Treino grava pesos e manifests no layout do avaliador"
data: 2026-11-30
responsavel: "robertopfneto"
revisado_por: pendente
plano: PLAN-0001
corrige: nenhum
commit_base: b2c4723
agente: "Claude Code 2.1.332"
modelo: "Claude Opus 5.5 (claude-opus-5-5)"
---

# REG-0005 — Treino grava pesos e manifests no layout do avaliador

## Motivação
Achado A14: o compara gravava os manifests em `models/<setup>/fold_N/{yolo,faster_rcnn,detr}/`,
mas o `geraResultados.py` lê `models/<setup>/fold_N/<MODELO>/`, com `<MODELO>` igual a `YOLOV8N`,
`Faster` ou `detr`. A ponte era um script que não está no repositório. Além disso, duas variantes de
YOLO no mesmo setup gravavam na mesma pasta de pesos (`.../fold_N/YOLOV8/`), e o README mandava
renomear à mão.

## Prompts

```text
faça as correções, e faça os commits por favor
```
```text
faça as correções, e faça os commits por favor. Crie uma branch dedicada para isso
```

O segundo prompt foi enviado após o responsável interromper a execução e acrescenta o pedido de branch
dedicado. "As correções" se referem à recomendação apresentada pelo agente na resposta anterior
(nome derivado do peso, mesma pasta para pesos e manifest, YOLOV11/YOLO26 incluídos, layout por
arquitetura removido).

Instruções persistentes em vigor: nenhuma.

## Alterações
| Arquivo | O que mudou | Por quê |
|---|---|---|
| `train_model/compara_detectores_torch/src/main.py` | `checkpoint_name()` e `evaluation_model_name()`; YOLOV8, YOLOV11 e YOLO26 usam a variante do peso (`yolov8n.pt` → `YOLOV8N`) ou `<MODEL>_MODEL_NAME`; `train_model` move `fold_dir/YOLOV8` para `fold_dir/<variante>`; `test_model` e `_training_will_skip` usam o mesmo nome; manifest de avaliação em `models/<setup>/<fold>/<nome>/` com o campo `model_name`; removido `EVALUATION_ARCH_DIR` | A14 |
| `train_model/compara_detectores_torch/tests/test_main.py` | Fixture simula `dataset_contract`; pesos YOLO fixados por variável de ambiente; novos testes de nomes, da mudança de pasta e dos manifests (YOLO, Faster, Detr e RetinaNet) | Cobertura; o módulo ausente impedia a importação |
| `train_model/compara_detectores_torch/.gitignore` | `dataset*` → `/dataset*` | O padrão escondia `src/dataset_contract.py` (A15) |
| `README.md` | Tabela de nomes de pasta; treino de variantes por `YOLOV8_WEIGHTS`; `EVAL_MODELS_ROOT=models` no exemplo; aviso do A15; removido o passo manual | Coerência |

Os runners (`Detectors/*/Run*.py`) não foram alterados: continuam gravando em `fold_dir/<modelo>`.

## Decisões
- Responsável: aplicar a correção recomendada; trabalhar no branch `chore/rastreabilidade-e-alinhamento`.
- Agente: mover a pasta no `main.py` em vez de alterar cada runner, para manter a mudança em um arquivo.
- Agente: nome irreconhecível (ex.: `best.pt`) gera erro pedindo `<MODEL>_MODEL_NAME`, em vez de
  gravar em uma pasta inesperada.
- Agente: `RetinaNet`, `SSDLite`, `ViT` e `YOLOV5_TPH` não recebem manifest de avaliação, porque o
  `geraResultados.py` não os carrega.

## Achado A15: `src/dataset_contract.py` nunca foi versionado
- É importado por `src/main.py`, `ResultsDetections.py`, `ResultsDetectionsbyclass.py`, por runners e
  por testes (16 arquivos) e deve expor `split_image_dir`, `resolve_evaluation_tiling_mode` e
  `validate_dataset_contract`.
- Não existe no commit `d8d5e36` nem em outros branches do upstream conferidos (`master`,
  `TILING_v0.1`, `feat/experiment-automation`) e não foi encontrado em nenhum lugar de `/home/neto`.
- Causa: a regra `dataset*` do `.gitignore` do compara. A regra foi restrita a `/dataset*`.
- Consequência: o treino não inicia com a cópia atual. Cinco arquivos de teste do compara falham na
  coleta pelo mesmo motivo.

## Verificação
- `pytest` da raiz (ambiente `slicing`): 298 aprovados, 8 pulados, 95 desmarcados (sem mudança).
- `tests/test_main.py` do compara com `PYTHONPATH=src`: 33 aprovados. Antes desta mudança, os 20 testes
  existentes davam erro na importação de `dataset_contract`.
- Ponta a ponta (script no scratchpad): o `_write_checkpoint_manifest` do compara gravou manifests para
  YOLOV8, Faster e Detr, e o `resolve_checkpoint` do `geraResultados.py` encontrou os três pelos nomes
  de `configs/asahi_rect.yaml` (`DETR`, `Faster`, `YOLOV8N`).
- **Não executados:** treino real, avaliação real e o restante da suíte do compara (bloqueados por A15
  e por dependências não instaladas: `albumentations`, `pycocotools` e outras).

## Impacto nos experimentos
- Treinos novos de YOLO gravam em `.../fold_N/YOLOV8N/` em vez de `.../fold_N/YOLOV8/`, o mesmo nome que
  o README já mandava usar na renomeação manual. Pesos antigos já renomeados continuam válidos.
- Com `CONTINUE=True`, pesos antigos ainda em `.../fold_N/YOLOV8/` (sem renomear) não são reconhecidos
  e o modelo é retreinado. Renomeie a pasta para a variante antes.
- Manifests antigos em `models/<setup>/fold_N/yolo|faster_rcnn/` deixam de ser escritos e não são lidos
  por ninguém.

## Pendências
- A15: trazer o `src/dataset_contract.py` original da máquina de treino.
