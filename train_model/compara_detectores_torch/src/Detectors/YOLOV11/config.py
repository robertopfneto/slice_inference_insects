from __future__ import annotations

import os
from pathlib import Path

from ultralytics import YOLO


PROJECT_ROOT = Path(__file__).resolve().parents[3]
SRC_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_DATA = PROJECT_ROOT / "dataset" / "all" / "data.yaml"
DEFAULT_WEIGHTS = os.getenv("YOLOV11_WEIGHTS", "yolo11s.pt")
DEFAULT_PROJECT = SRC_ROOT / "runs" / "detect" / "YOLOV11"


def _env_bool(name: str, default: bool) -> bool:
    value = os.getenv(name)
    if value is None:
        return default
    return value.strip().lower() in {"1", "true", "t", "yes", "y"}


def get_training_params(data_yaml: str | Path | None = None) -> dict:
    data_path = Path(os.getenv("YOLOV11_DATA", data_yaml or DEFAULT_DATA))
    return {
        "weights": DEFAULT_WEIGHTS,
        "data": str(data_path),
        "epochs": int(os.getenv("YOLOV11_EPOCHS", "1000")),
        "imgsz": int(os.getenv("YOLOV11_IMGSZ", "640")),
        "patience": int(os.getenv("YOLOV11_PATIENCE", "100")),
        "batch": int(os.getenv("YOLOV11_BATCH", "16")),
        "project": os.getenv("YOLOV11_PROJECT", str(DEFAULT_PROJECT)),
        "run_name": os.getenv("YOLOV11_RUN_NAME", "train"),
        "optimizer": os.getenv("YOLOV11_OPTIMIZER", "SGD"),
        "single_cls": _env_bool("YOLOV11_SINGLE_CLS", False),
        "rect": _env_bool("YOLOV11_RECT", False),
        "cos_lr": _env_bool("YOLOV11_COS_LR", True),
        "lr0": float(os.getenv("YOLOV8_LR0", "0.001")),
        "lrf": float(os.getenv("YOLOV8_LRF", "0.2")),
        "plots": _env_bool("YOLOV11_PLOTS", True),
        "device": os.getenv("YOLOV11_DEVICE"),
    }


def treino(data_yaml: str | Path | None = None) -> None:
    model = YOLO(DEFAULT_WEIGHTS)

    params = get_training_params(data_yaml)

    train_kwargs = dict(
        data=params["data"],
        epochs=params["epochs"],
        imgsz=params["imgsz"],
        patience=params["patience"],
        batch=params["batch"],
        project=params["project"],
        name=params["run_name"],
        exist_ok=True,
        optimizer=params["optimizer"],
        single_cls=params["single_cls"],
        rect=params["rect"],
        cos_lr=params["cos_lr"],
        lr0=params["lr0"],
        lrf=params["lrf"],
        plots=params["plots"],
    )

    if params["device"]:
        train_kwargs["device"] = params["device"]

    model.train(**train_kwargs)


if __name__ == "__main__":
    import sys

    custom_data = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    treino(custom_data)
