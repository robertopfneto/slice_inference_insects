---
id: REG-0004
titulo: "Baselines all_640 no main.py e remoção de código e citações órfãs"
data: 2026-11-30
responsavel: "robertopfneto"
revisado_por: pendente
plano: PLAN-0001
corrige: nenhum
commit_base: a68115d
agente: "Claude Code 2.1.332"
modelo: "Claude Opus 5.5 (claude-opus-5-5)"
---

# REG-0004 — Baselines `all_640` no `main.py` e remoção de código e citações órfãs

## Motivação
Respostas do responsável às decisões abertas do PLAN-0001:
- `all_640` = resize direto para 640×640; `all_640_letterbox` = letterbox.
- Apagar as citações a `scripts/` e `dashboards/`, que não existem.
- Apagar o `src/train/train.py`, que duplicava o treino do compara.

## Prompts

```text
4. sim. 1. quais correcoes, 2 e 3 apague
```

Interpretação do agente: "4. sim" confirma a semântica dos baselines e autoriza o `main.py` a gerá-los;
"1. quais correcoes" pede uma explicação, sem implementar; "2 e 3 apague" manda remover as citações e
o `train.py`.

Instruções persistentes em vigor: nenhuma.

## Evidência usada (backup em `~/development/insetos/backup_insetos/dataset/`)
Os baselines usados nos experimentos não foram gerados pelo `main.py`, e sim pelo script ausente
`build_baseline_all_640.py`:
- `all_640` e `all_640_letterbox`: treino, validação e teste em 640×640, nome original (`1.jpg`), sem `_fi`.
- O `main.py` com `mode: none` gravava `<stem>_fi.jpg` em letterbox só no treino e mantinha validação e
  teste em resolução original. Não reproduzia nenhum dos dois baselines.
- Resize direto do backup bate com `cv2.INTER_AREA` (diferença média de 2,3 níveis de cinza, contra 5,9
  com `INTER_LINEAR`); o letterbox usa preenchimento 114.
- A divisão dos folds é a mesma em `sahi`, `asahi`, `asahi_rect` e `all_640_letterbox` (folds 1, 3 e 5
  conferidos), porque depende só de `seed` e `n_folds`.

## Alterações
| Arquivo | O que mudou | Por quê |
|---|---|---|
| `src/config/settings.py` | `SlicingConfig.resize` (`direct`, `letterbox` ou `None`) | Explicitar o tipo de baseline |
| `src/config/config_loader.py` | Lê `slicing.resize`; obrigatório com `mode: none` e proibido nos outros modos | Evitar baseline ambíguo |
| `configs/all_640.yaml`, `configs/all_640_letterbox.yaml` | `resize: direct` e `resize: letterbox` | Decisão do responsável |
| `src/dataset/kfold_generator.py` | `mode: none` grava as três partições com `_write_resized_split`; `_fi_yolo_lines` aceita escala por eixo; manifest registra `resize`; erro de retomada não cita mais script ausente | Reproduzir os baselines do backup pelo `main.py` |
| `main.py` | Repassa `resize` e o mostra na prévia | Idem |
| `tests/dataset/test_kfold_generator.py` | 3 testes: resize direto, letterbox e `resize` obrigatório | Cobertura |
| `src/train/train.py`, `tests/train/test_train.py` | Removidos | Decisão do responsável: o treino é o do compara |
| `.gitignore` | Removida a linha `src/train/yolo26n.pt` (o padrão `*.pt` já cobre) | Pasta removida |
| `README.md` | Regra metodológica dos baselines; `main.py --setup all_640 ...` no lugar do script; seção do dashboard e pastas `scripts/`/`dashboards/` removidas; aviso de que os manifests ainda precisam de ajuste manual (A14) | Citações órfãs |

## Decisões
- Responsável: semântica dos baselines; remover o `train.py` e as citações.
- Agente: `resize` obrigatório quando `mode: none`, em vez de um valor padrão silencioso.
- Agente: a correção dos manifests (A14) não foi implementada; a pergunta foi respondida com opções.

## Verificação
- `pytest` (ambiente conda `slicing`, Python 3.10): antes 296 aprovados / 8 pulados / 95 de
  integração desmarcados; depois 298 / 8 / 95 (−1 do `train.py`, +3 novos).
- Reprodução: os dois baselines foram regerados pelo `AsahiKFoldValidator` a partir de
  `backup_insetos/dataset/all` (somente leitura; saída no scratchpad) e comparados com o backup nos
  5 folds × 3 partições:

  | Setup | Imagens | Conjunto de arquivos | Labels | Pixels (30 imagens de teste do fold 1) |
  |---|---|---|---|---|
  | `all_640` | 4935 | idêntico | 4875 iguais; 60 diferem em até 0,000001 (arredondamento) | diferença média 0,00 |
  | `all_640_letterbox` | 4935 | idêntico | 4840 iguais; 95 diferem em até 0,000001 | diferença média 0,00 |

  O `main.py` não foi executado por inteiro: o preprocessador regravaria `_annotations_clean.coco.json`
  no backup. O YAML do fold e o `filesJSON` saem no formato padrão do `main.py`, que é diferente do formato do
  script antigo (o backup tinha `nc: 2` com `insect` repetido); esses arquivos não foram comparados.

## Impacto nos experimentos
- `sahi`, `asahi` e `asahi_rect`: nenhum; o caminho de código deles não mudou.
- `all_640` e `all_640_letterbox`: passam a ser gerados pelo `main.py` no mesmo formato do backup.
  Um dataset gerado antes desta mudança com `main.py --setup all_640` não é equivalente e deve ser
  descartado.

## Pendências
- A14: manifests do treino versus avaliador (PLAN-0001, passo 6), aguardando escolha da correção.
