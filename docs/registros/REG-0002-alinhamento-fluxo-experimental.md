---
id: REG-0002
titulo: "Alinhamento inicial ao fluxo experimental (recorte + submódulo)"
data: 2026-11-30
responsavel: "robertopfneto"
revisado_por: pendente
plano: PLAN-0001
corrige: nenhum
commit_base: a68115d
agente: "Claude Code 2.1.332"
modelo: "Claude Opus 5.5 (claude-opus-5-5)"
---

# REG-0002 — Alinhamento inicial ao fluxo experimental

## Motivação
O responsável definiu o fluxo principal: recorte (`main.py`) → treino no submódulo
`compara_detectores_torch` → avaliação (`geraResultados.py`). A API passa a ser auxiliar.
Objetivo: organizar o repositório e alinhar o código aos experimentos.

## Prompts
Continuação da sessão do REG-0001 (o modelo da sessão mudou de Sonnet 5.5 para Opus 5.5).

```text
acredito que o que o readme cita e o rep nao tem o codigo gera. A api ja nao eh mais utilizada no fluxo principal de recorte + treinamento (compara_detectores - submodulo). O intuito é organizar o repositorio e alinhar o código para realização dos experimentos.
```

Instruções persistentes em vigor: nenhuma.

## Verificação da hipótese "o que falta é gerado pelo código"
| Caminho citado | Gerado por | Status |
|---|---|---|
| `dataset/<setup>/fold_N/...`, `filesJSON*/` | `main.py` | gerado ✔ |
| `results/`, `results/plots/` | `geraResultados.py`, `geraGraficos.R` | gerado ✔ |
| `pesos/<setup>/model_checkpoints/...` | submódulo (segundo o README) | gerado fora deste repositório |
| `models/<setup>/fold_N/<MODEL>/manifest.json` | `scripts/maintenance/link_pesos_checkpoints.py` | **script ausente** |
| `dataset/all_640` (resize direto) | `scripts/dataset/build_baseline_all_640.py` | **script ausente** |
| `scripts/evaluation/*`, `dashboards/` | nenhum código do repositório | **ausente** (`scripts` está no `.gitignore`) |
| `train_model/compara_detectores_torch` | `git submodule` | **sem `.gitmodules`/gitlink** |

Achado novo **A13**: `python main.py --setup all_640` não gera o baseline de resize direto descrito no
README. Com `mode: none`, o `AsahiKFoldValidator` grava no treino só a imagem inteira em letterbox,
ou seja, o mesmo conteúdo que `all_640_letterbox`. O resize direto depende do script ausente.

## Alterações
| Arquivo | O que mudou | Por quê |
|---|---|---|
| `src/inference/engine.py` | Import do DETR passou a ser tardio, com mensagem que indica o submódulo | A1: avaliar YOLO e Faster não deve depender do submódulo; o DETR continua exigindo o submódulo |
| `tests/test_preflight.py` | Usa o nome do setup, os modelos de `configs/<setup>.yaml` e o próprio `resolve_checkpoint` do avaliador | A7: o teste procurava `models/<modo>/fold_N/{yolo,faster_rcnn,detr}`, layout que o avaliador não usa |
| `pytest.ini` | Novo: `testpaths`, marcador `integration` registrado e excluído por padrão | A8 |
| `requirements.txt` | `+ scipy` | A6: importado em `src/evaluation/metrics.py` |
| `.gitignore` | `+ /pesos/ /models/ /results/ *.pt .pytest_cache/ .venv/` | A9: o README já declarava esses caminhos como não versionados |
| `README.md` | Nome do diretório no `cd`; API marcada como auxiliar, iniciada com `./run.sh`, usa só YOLO, `imgshow` sem implementação; `curl` com `image_name`; pacotes R e filtro do `geraGraficos.R`; seção de testes | A4, A5, A6, A11, A12 |

## Decisões
- Responsável: o fluxo principal é recorte + treino no submódulo; a API é auxiliar.
- Agente: manter a API no lugar, só documentada como auxiliar (mover a pasta muda caminhos de import).
- Agente: não tocar em `.gitignore: scripts`, no submódulo nem em `src/train/train.py` até a decisão do responsável.

## Verificação
- `python3 -m py_compile src/inference/engine.py tests/test_preflight.py`: OK.
- `pytest` **não executado**: o ambiente não tem pytest nem as dependências do projeto.
- `pytest.ini` não foi testado. O comportamento esperado (o `-m` da linha de comando vence o do
  `addopts`) é o padrão do pytest, mas não foi confirmado aqui.

## Impacto nos experimentos
Nenhum nos dados ou nas métricas. Avaliar DETR sem o submódulo continua falhando, agora com uma
mensagem explicativa.

## Pendências
Ver as decisões abertas no [PLAN-0001](../implementacoes/PLAN-0001-alinhar-readme-e-codigo.md).
