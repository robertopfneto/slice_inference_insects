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

This README is the canonical run guide for the repository. Local audits, AI notes, datasets, weights, manifests, and generated results are intentionally excluded from version control.

## What Goes In Git

Keep source code, configuration, scripts, tests, `.gitmodules`, dependency files, and this README in the repository.

Do not commit local datasets, model weights, generated manifests, experiment results, Zenodo audit material, AI notes, or the checked-out training submodule contents. Those paths are covered by `.gitignore`.

## Installation

Requires Python 3.10 or newer for the slicing/API pipeline.

```bash
git clone --recurse-submodules <repo-url>
cd slice_inference_api

# If the repository was cloned without submodules:
git submodule update --init --recursive

python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

The `train_model/compara_detectores_torch` submodule has its own dependencies for YOLO, Faster R-CNN, DETR, and other detectors. See that module before running training.

## Training Repository Dependency

Detector training is not implemented directly in this repository. It depends on the external `compara_detectores_torch` project, included here as a Git submodule at:

```text
train_model/compara_detectores_torch/
```

Clone it together with this repository:

```bash
git clone --recurse-submodules <repo-url>
```

Or initialize it after cloning:

```bash
git submodule update --init --recursive
```

The expected upstream URL is:

```text
https://github.com/Inovisao/compara_detectores_torch.git
```

Before full training, adapt and validate that submodule for this repository's generated cross-fold contract:

- `DATASET_ROOT` must point to `dataset/<setup>`, not `dataset/all`.
- Training must read `fold_N/{train,val,test}` and `filesJSON/fold_N_<split>.json`.
- Checkpoints must be written under `pesos/<setup>/model_checkpoints/fold_N/<MODEL>/`.
- Evaluation manifests must be generated under `models/<setup>/fold_N/<MODEL>/`.
- Any detector-specific dependencies, environment variables, and hyperparameter overrides must be configured inside the submodule environment.

In short: this repository prepares folds and evaluates inference; the external training repository trains the detector backbones and may need local adaptation before training runs cleanly.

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

Methodological rule: only `train` receives letterboxed full images plus patches. `val` and `test` keep original images with YOLO labels normalized by original resolution.

Validate the generated dataset contract before training:

```bash
python train_model/compara_detectores_torch/scripts/validate_dataset_contract.py --root dataset/sahi
python train_model/compara_detectores_torch/scripts/validate_dataset_contract.py --root dataset/asahi
python train_model/compara_detectores_torch/scripts/validate_dataset_contract.py --root dataset/asahi_rect
```

Build the no-slicing baseline from existing fold membership:

```bash
python scripts/dataset/build_baseline_all_640.py \
  --source dataset/all \
  --fold-source dataset/asahi_rect \
  --output dataset/all_640 \
  --mode direct
```

## Training

The integrated training entry point comes from the external submodule:

```text
train_model/compara_detectores_torch/
```

It must consume generated cross-fold datasets, not `dataset/all` or flattened `dataset/<setup>/{train,val,test}` directories.

Example training command:

```bash
DATASET_ROOT=dataset/asahi_rect \
MODEL_CHECKPOINTS_ROOT=pesos/asahi_rect/model_checkpoints \
EVAL_MODELS_ROOT=models/asahi_rect \
MODELS_TO_RUN=YOLOV8,Faster,Detr \
TILING_MODE=basic \
python train_model/compara_detectores_torch/src/main.py
```

The training module accepts model names such as `YOLOV8`, `YOLOV11`, `YOLO26`, `YOLOV5_TPH`, `Faster`, `RetinaNet`, `Detr`, `SSDLite`, and `ViT`.

For multiple YOLO variants in the same setup, rename the raw weights folder after training to the model name used during evaluation, for example:

```text
pesos/asahi_rect/model_checkpoints/fold_N/YOLOV8N/
pesos/asahi_rect/model_checkpoints/fold_N/YOLOV8L/
```

Then generate evaluation manifests:

```bash
python scripts/maintenance/link_pesos_checkpoints.py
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

Generate plots and statistical analysis:

```bash
Rscript geraGraficos.R
```

## Threshold Dashboard

The HTML dashboard uses precomputed threshold metrics. The protocol is leakage-free: thresholds are selected on `val` and reported on `test`.

```bash
python scripts/evaluation/collect_raw_detections.py
python scripts/evaluation/threshold_precompute.py
python -m http.server 8080
# Open http://localhost:8080/dashboards/threshold_dashboard.html
```

## Operational API

The FastAPI app is an auxiliary interface for single-image slicing, inference, reconstruction, and dataset helpers. It is not the main experiment flow: use `python main.py --yes` to generate the cross-fold sliced datasets and `python geraResultados.py` to evaluate trained models.

Start the API:

```bash
uvicorn api.api:app --reload
```

Example request:

```bash
curl -X POST http://localhost:8000/inference/single_image \
  -H "Content-Type: application/json" \
  -d '{
    "image_path": "./dataset/all/1.jpg",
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
│   ├── train/
│   └── config/
├── api/
├── train_model/compara_detectores_torch/
├── scripts/
│   ├── dataset/
│   ├── evaluation/
│   ├── figures/
│   ├── maintenance/
│   └── pipelines/
├── dashboards/
├── dataset/      # local/Zenodo; do not version in Git
├── pesos/        # local/external; heavy checkpoints
├── models/       # local/external; generated manifests/checkpoints
└── results/      # local/external; generated metrics and figures
```

## Tests

```bash
pytest
pytest -m integration
```

## References

- ASAHI: <https://www.mdpi.com/2072-4292/15/5/1249>
- SAHI: <https://ieeexplore.ieee.org/document/9897990>
