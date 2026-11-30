---
id: REG-0001
titulo: "Estrutura de docs/ e auditoria inicial"
data: 2026-11-30
responsavel: "robertopfneto"
revisado_por: pendente
plano: nenhum
corrige: nenhum
commit_base: a68115d
agente: "Claude Code 2.1.332"
modelo: "Claude Sonnet 5.5 (claude-sonnet-5-5)"
---

# REG-0001 — Estrutura de `docs/` e auditoria inicial

## Motivação
Registrar alterações, motivações, agente de IA e prompts de forma rastreável, e conferir se a
documentação existente corresponde ao código.

## Prompts

```text
analise o repositorio, verifique a documentação e confira o readme. Depois crie um /docs onde registraremos as alterações, mudanças e motivações no código, bem como o agente de IA utilizado, prompt de agente, deixando tudo registrado e rastreavel. Dentro de /docs separe em implementacoes/ e registros/, separando o que é plano de implementacao de registro para rastreabilidade. Me ajude a melhorar essa logica tambem. O readme é mantido na raiz
```

Instruções persistentes em vigor: nenhum `CLAUDE.md` versionado no repositório. O system prompt é o
padrão do Claude Code e não está transcrito aqui.

## Alterações
| Arquivo | O que mudou | Por quê |
|---|---|---|
| `docs/INDICE.md` | Novo: regras, fluxo e índice | Ponto de entrada. Não se chama `README.md` porque o README fica na raiz |
| `docs/implementacoes/_MODELO.md` | Novo modelo de plano | Padronizar intenção |
| `docs/implementacoes/PLAN-0001-alinhar-readme-e-codigo.md` | Novo plano, status `proposto` | Tratar os achados sem aplicá-los sem aprovação |
| `docs/registros/_MODELO.md` | Novo modelo de registro | Padronizar rastreabilidade |
| `docs/registros/REG-0001-estrutura-docs-e-auditoria.md` | Este registro | Primeiro registro |
| `README.md` | Seção "What Goes In Git" e árvore do repositório | A política excluía "AI notes" do Git, o que contradiz versionar `docs/` |

## Decisões
- Planos são editáveis até o fechamento; registros são imutáveis. (proposta do agente)
- Ligação commit-registro por trailer, sem hash dentro do arquivo. (proposta do agente)
- Prompt transcrito dentro do registro, sem pasta separada. (proposta do agente)
- Documentos em português; README segue em inglês. (escolha do agente)
- Achados de código e README não foram corrigidos nesta sessão. (escolha do agente)

Todas aguardam revisão do responsável.

## Auditoria (estado em `a68115d`)

| ID | Gravidade | Achado | Evidência |
|---|---|---|---|
| A1 | Alta | `src/inference/engine.py` importa `Detectors.Detr...` do submódulo, que não existe: não há `.gitmodules`, gitlink nem `train_model/`. O import está no topo do módulo, então afeta `geraResultados.py`, a API e os testes que importam esses módulos, mesmo para YOLO | `src/inference/engine.py` (início), `git ls-files -s` |
| A2 | Alta | README usa `scripts/dataset`, `scripts/maintenance`, `scripts/evaluation` e `dashboards/`, ausentes. `.gitignore` ignora `scripts`. O código também cita `scripts/dataset/reconstruct_fold_stats.py` | `.gitignore`, `src/dataset/kfold_generator.py` |
| A3 | Alta | README manda manter `.gitmodules` e clonar com `--recurse-submodules`; não há submódulo configurado | README, "Installation" |
| A4 | Média | Exemplo da API envia `image_path`; o modelo aceita `image_name`. Como não há `extra="forbid"`, o campo é ignorado e uma imagem aleatória é escolhida (comportamento padrão do Pydantic, não executado) | `api/routers/inference.py` |
| A5 | Média | `uvicorn api.api:app --reload` não inclui `src` no caminho de import; `run.sh` usa `PYTHONPATH=src` | `api/helpers.py`, `run.sh` |
| A6 | Média | `scipy` é importado e não está em `requirements.txt`; pacotes R não documentados | `src/evaluation/metrics.py`, `geraGraficos.R` |
| A7 | Média | README diz que o treino não é implementado aqui, mas há `src/train/train.py`. Ele grava o manifest em `<models>/<mode>/fold_N/yolo/`; o avaliador procura em `<models>/<setup>/fold_N/<MODELO>/`; o preflight espera `yolo`, `faster_rcnn`, `detr` e usa o modo de slicing no lugar do setup | `src/train/train.py`, `geraResultados.py`, `tests/test_preflight.py` |
| A8 | Média | Marcador `integration` não registrado; `pytest` simples também coleta os testes que exigem dados e pesos | `tests/test_preflight.py` |
| A9 | Média | README afirma que dados, pesos, manifests e resultados estão no `.gitignore`; `pesos/`, `models/`, `results/` e `*.pt` não estão (exceto `src/train/yolo26n.pt`) | `.gitignore` |
| A10 | Média | `all_640_letterbox` não é explicado. Ele e `all_640` têm `mode: none` e diferem nos caminhos e na lista de modelos; o README gera `all_640` por script ausente | `configs/all_640*.yaml` |
| A11 | Baixa | `geraGraficos.R` remove DETR e não inclui `all_640_letterbox`; README não informa | `geraGraficos.R` |
| A12 | Baixa | README usa `cd slice_inference_api` (remoto: `slice_inference_insects`); não informa que a inferência da API usa apenas o engine YOLO; endpoints de `imgshow` são stubs | `api/routers/imgshow.py`, `src/inference/service.py` |

## Verificação
- Feita por leitura de código, configurações e metadados do Git. A leitura não cobriu todas as linhas de
  `src/dataset/`, `geraGraficos.R` e dos testes.
- `python3 -m pytest` não rodou: `No module named pytest` (Python 3.13.12 do Miniconda). Nenhuma
  dependência foi instalada. Pipeline, API e avaliação não foram executados.
- `git check-ignore` confirmou que os caminhos de `docs/` são versionáveis.

## Impacto nos experimentos
Nenhum. Somente documentação.

## Pendências
- Revisão humana deste registro.
- Decisões do [PLAN-0001](../implementacoes/PLAN-0001-alinhar-readme-e-codigo.md).
- Commit com o trailer `Registro: REG-0001`.
