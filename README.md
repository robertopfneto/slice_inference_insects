# Slice Inference API

Pipeline for preparing high-resolution insect-image datasets, generating SAHI/ASAHI/ASAHI-Rect cross-validation datasets, training detectors, and evaluating sliced inference for small-object detection.

Main workflow:

```text
source images + COCO annotations          dataset/all/
COCO cleanup + fold/tile generation       python main.py
generated cross-fold datasets             dataset/<setup>/fold_N/{train,val,test}/
per-fold detector training                train_model/compara_detectores_torch/src/main.py
raw checkpoints                           pesos/<setup>/model_checkpoints/fold_N/<model>/...
evaluation manifests                      models/<setup>/fold_N/<model>/manifest.json
evaluation and visualizations             python geraResultados.py
```

This README is the canonical run guide for the repository. Change plans, change records, and AI usage (agent, model, prompts) are versioned under [`docs/`](docs/INDICE.md). Datasets, weights, manifests, and generated results are intentionally excluded from version control.

## What Goes In Git

Keep source code (including `train_model/`), configuration, scripts, tests, dependency files, `docs/`, and this README in the repository.

Do not commit local datasets, model weights, generated manifests, experiment results, Zenodo audit material, or loose AI scratch notes. Those paths are covered by `.gitignore`. The training code under `train_model/compara_detectores_torch/` is versioned here.

## Installation

Requires Python 3.10 or newer for the slicing/evaluation pipeline.

```bash
git clone <repo-url>
cd slice_inference_insects

python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

The training code in `train_model/compara_detectores_torch/` has its own dependencies for YOLO, Faster R-CNN, DETR, and other detectors (conda environment in `train_model/compara_detectores_torch/Bibliotecas.yml`).

## Training Code

Detector training lives in this repository at:

```text
train_model/compara_detectores_torch/
```

It was copied from <https://github.com/Inovisao/compara_detectores_torch> (branch `slice_api_moule`, commit `d8d5e36`) and is now maintained here, without a submodule, so changes to slicing, training, and evaluation can be made and versioned together. Origin details: [`train_model/compara_detectores_torch/ORIGEM.md`](train_model/compara_detectores_torch/ORIGEM.md).

Training contract with the rest of the pipeline:

- `DATASET_ROOT` must point to `dataset/<setup>`, not `dataset/all`.
- Training reads `fold_N/{train,val,test}` and `filesJSON/fold_N_<split>.json`.
- Checkpoints are written under `pesos/<setup>/model_checkpoints/fold_N/<MODEL>/`.
- Evaluation manifests are written under `models/<setup>/fold_N/<MODEL>/manifest.json`, the folder `geraResultados.py` reads.

Known gap: `train_model/compara_detectores_torch/src/dataset_contract.py` is imported by the training code but was never versioned upstream (hidden by its `dataset*` ignore rule). Training does not start until that file is added; see [PLAN-0001](docs/implementacoes/PLAN-0001-alinhar-readme-e-codigo.md).

## Source Dataset

Place original images and the raw COCO file under `dataset/all/`:

```text
dataset/all/
├── 1.jpg
├── 2.jpg
├── ...
└── _annotations.coco.json
```

The raw `_annotations.coco.json` must contain `images`, `annotations`, and `categories`. It is not overwritten. The preprocessor writes:

```text
dataset/all/_annotations_clean.coco.json
```

Before generating folds:

- COCO `images[].file_name` entries must point to existing image files.
- Image stems must be unique because YOLO labels are stem-based.
- Bounding boxes must use absolute COCO format: `[x, y, width, height]`.
- Degenerate, malformed, out-of-image, or invalid-category boxes are removed or corrected by the preprocessor.
- Images without surviving annotations are removed from the clean COCO file.

## Slicing Configuration

Configuration has two layers:

```text
config.yaml
└── setups_to_run
    └── setups[].config -> configs/<setup>.yaml
```

`config.yaml` is the setup index. Each `configs/<setup>.yaml` contains dataset, slicing, folds, inference settings, and the model list to evaluate.

Output contract:

```text
dataset/<setup>/fold_N/train/images
dataset/<setup>/fold_N/train/labels
dataset/<setup>/fold_N/val/images
dataset/<setup>/fold_N/val/labels
dataset/<setup>/fold_N/test/images
dataset/<setup>/fold_N/test/labels
dataset/<setup>/filesJSON/fold_N_<split>.json
dataset/<setup>/filesJSON_infos/fold_N.yaml
```

Available slicing modes:

- `sahi`: fixed `M x N` patch grid with configured overlap.
- `asahi`: adaptive ASAHI grid, selecting `3x2` or `4x3` from the resolution-dependent threshold `T = r * (4 - 3 * mu) + 1`.
- `asahi_rect`: rectangular ASAHI variant; it keeps ASAHI's grid choice and solves tile width/height independently per axis.
- `none`: no slicing, used by the `all_640` baseline.

Cross-fold settings:

- `n_folds`: number of deterministic folds.
- `seed`: deterministic image shuffle seed.
- `split_strategy`: use `kfold_holdout` for the trained-results protocol.
- `val_ratio`: validation fraction removed from the non-test pool.
- `ioa_threshold`: minimum original-box coverage required to keep a tile box.
- `empty_tile_ratio`: maximum retained empty tiles relative to annotated tiles.

Generate all configured datasets:

```bash
python main.py --yes
```

Generate a single setup:

```bash
python main.py --setup asahi_rect --yes
```

Methodological rule for sliced setups (`sahi`, `asahi`, `asahi_rect`): only `train` receives letterboxed full images plus patches. `val` and `test` keep original images with YOLO labels normalized by original resolution.

No-slicing baselines (`mode: none`) resize every split (`train`, `val`, `test`) to `tile_size`, keeping the original file stem. `slicing.resize` is required:

- `all_640` uses `resize: direct` (stretched to 640x640, `cv2.INTER_AREA`);
- `all_640_letterbox` uses `resize: letterbox` (aspect ratio kept, gray 114 padding).

Fold membership comes from the same `seed` and `n_folds`, so baselines share the same train/val/test images as the sliced setups.

Validate the generated dataset contract before training:

```bash
python train_model/compara_detectores_torch/scripts/validate_dataset_contract.py --root dataset/sahi
python train_model/compara_detectores_torch/scripts/validate_dataset_contract.py --root dataset/asahi
python train_model/compara_detectores_torch/scripts/validate_dataset_contract.py --root dataset/asahi_rect
```

Build the no-slicing baselines:

```bash
python main.py --setup all_640 --setup all_640_letterbox --yes
```

## Training

The training entry point is:

```text
train_model/compara_detectores_torch/
```

It must consume generated cross-fold datasets, not `dataset/all` or flattened `dataset/<setup>/{train,val,test}` directories.

Example training command:

```bash
DATASET_ROOT=dataset/asahi_rect \
MODEL_CHECKPOINTS_ROOT=pesos/asahi_rect/model_checkpoints \
EVAL_MODELS_ROOT=models \
MODELS_TO_RUN=YOLOV8,Faster,Detr \
TILING_MODE=basic \
python train_model/compara_detectores_torch/src/main.py
```

`EVAL_MODELS_ROOT` is the root shared by all setups (`paths.models` in `config.yaml`); the setup folder is appended from `DATASET_ROOT`. Relative paths resolve from the repository root.

The training module accepts model names such as `YOLOV8`, `YOLOV11`, `YOLO26`, `YOLOV5_TPH`, `Faster`, `RetinaNet`, `Detr`, `SSDLite`, and `ViT`.

Checkpoint and manifest folders use the name listed in `configs/<setup>.yaml` (`models: [...]`):

| Trained model | Folder | Where the name comes from |
|---|---|---|
| `YOLOV8`, `YOLOV11`, `YOLO26` | `YOLOV8N`, `YOLOV8L`, `YOLO11S`, ... | initial weights (`YOLOV8_WEIGHTS=yolov8l.pt` -> `YOLOV8L`), or `<MODEL>_MODEL_NAME` |
| `Faster` | `Faster` | fixed |
| `Detr` | `Detr` (weights), `detr` (manifest) | fixed |

Other detectors (`RetinaNet`, `SSDLite`, `ViT`, `YOLOV5_TPH`) are trained but get no evaluation manifest, because `geraResultados.py` cannot load them. Train two YOLO variants of the same setup in separate runs with different `YOLOV8_WEIGHTS`:

```bash
YOLOV8_WEIGHTS=yolov8n.pt MODELS_TO_RUN=YOLOV8 DATASET_ROOT=dataset/asahi_rect ... python train_model/compara_detectores_torch/src/main.py
YOLOV8_WEIGHTS=yolov8l.pt MODELS_TO_RUN=YOLOV8 DATASET_ROOT=dataset/asahi_rect ... python train_model/compara_detectores_torch/src/main.py
```

The evaluator resolves checkpoints through:

```text
models/<setup>/fold_N/<MODEL>/manifest.json
```

## Evaluation

After training, run:

```bash
python geraResultados.py
```

The evaluator:

- reads setups from `setups_to_run` and models from each `configs/<setup>.yaml`;
- iterates over `setup x fold x model`;
- resolves checkpoints from `models/<setup>/fold_N/<model>/manifest.json`;
- loads original test images;
- runs full-image and tile inference;
- reprojects predictions into original-image coordinates;
- applies configured suppression;
- computes `mAP50`, `mAP75`, `mAP`, precision, recall, F1, MAE, RMSE, and Pearson correlation;
- appends rows to `results/results.csv` and writes visualizations.

Evaluate one setup/model/fold:

```bash
python geraResultados.py --setup asahi_rect --model YOLOV8N --fold 1
```

Diagnostic run with an alternate CSV:

```bash
python geraResultados.py \
  --setup asahi_rect \
  --model YOLOV8N \
  --fold 1 \
  --results-csv results/diagnostics.csv \
  --allow-partial
```

Generate plots and statistical analysis (R packages: `ggplot2`, `gridExtra`, `dplyr`, `tidyr`, `Metrics`):

```bash
Rscript geraGraficos.R
```

`geraGraficos.R` reads `results/results.csv` and `results/counting.csv`, drops DETR rows, and only plots the labels listed in its `model_levels` (currently `ALL_640`, `SAHI`, `ASAHI`, `ASAHI_RECT` with `YOLOV8N` and `Faster`). Edit that list when adding setups or models.

## Operational API

The FastAPI app is an auxiliary interface for single-image slicing, inference, reconstruction, and dataset helpers. It is not the main experiment flow: use `python main.py --yes` to generate the cross-fold sliced datasets and `python geraResultados.py` to evaluate trained models.

The API only uses the Ultralytics YOLO engine, always picks images from `paths.source_dataset`, and the `imgshow` endpoints are placeholders.

Start the API (`src/` must be on the import path):

```bash
./run.sh
# equivalent to: PYTHONPATH=src uvicorn api.api:app --reload
```

Example request:

```bash
curl -X POST http://localhost:8000/inference/single_image \
  -H "Content-Type: application/json" \
  -d '{
    "image_name": "1.jpg",
    "model_path": "./pesos/sahi/model_checkpoints/fold_1/YOLOV8N/train/weights/best.pt",
    "slicing_mode": "sahi",
    "overlap_ratio": 0.15,
    "suppression": "nms",
    "conf": 0.5,
    "iou_thr": 0.5,
    "batch_size": 32,
    "include_full_image": false,
    "device": "cpu"
  }'
```

## Repository Layout

```text
.
├── main.py
├── config.yaml
├── configs/
├── src/
│   ├── dataset/
│   ├── slicing/
│   ├── suppression/
│   ├── inference/
│   ├── evaluation/
│   └── config/
├── api/
├── docs/         # change plans and traceability records
├── train_model/compara_detectores_torch/   # training code (copied from upstream, see ORIGEM.md)
├── geraResultados.py   # evaluation
├── geraGraficos.R      # plots and statistics
├── dataset/      # local/Zenodo; do not version in Git
├── pesos/        # local/external; heavy checkpoints
├── models/       # local/external; generated manifests/checkpoints
└── results/      # local/external; generated metrics and figures
```

## Tests

```bash
pytest                  # unit tests; no dataset or checkpoint needed
pytest -m integration   # checks generated folds and the manifests/checkpoints geraResultados.py will read
```

`pytest.ini` excludes the `integration` marker by default.

## References

- ASAHI: <https://www.mdpi.com/2072-4292/15/5/1249>
- SAHI: <https://ieeexplore.ieee.org/document/9897990>
