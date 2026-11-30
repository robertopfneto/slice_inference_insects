"""Checks requiring datasets and checkpoints produced outside the unit tests."""

import json
import os

import pytest

from config.config_loader import ConfigLoader

pytestmark = pytest.mark.integration

_IMAGE_EXTENSIONS = (".jpg", ".jpeg", ".png")


def _configured_folds():
    loader = ConfigLoader("config.yaml")
    return [
        (process.output_name, fold, process.dataset.output_path, loader.paths.models)
        for process in loader.processes
        for fold in range(1, process.crossfolds.n_folds + 1)
    ]


def _configured_models():
    loader = ConfigLoader("config.yaml")
    return [
        (process.output_name, fold, loader.paths.models, model)
        for process in loader.processes
        for fold in range(1, process.crossfolds.n_folds + 1)
        for model in process.models
    ]


_FOLDS = _configured_folds()
_MODELS = _configured_models()


@pytest.mark.parametrize("setup,fold,models_root,model", _MODELS)
def test_checkpoint_manifest_and_file_exist(setup, fold, models_root, model):
    """Same lookup geraResultados.py uses: models/<setup>/fold_N/<MODEL>/manifest.json."""
    from geraResultados import canonical_result_model_name, resolve_checkpoint

    resolve_checkpoint(models_root, setup, fold, canonical_result_model_name(model))


@pytest.mark.parametrize("setup,fold,output_root,models_root", _FOLDS)
def test_generated_test_split_is_consistent(setup, fold, output_root, models_root):
    test_dir = os.path.join(output_root, f"fold_{fold}", "test")
    images_dir = os.path.join(test_dir, "images")
    labels_dir = os.path.join(test_dir, "labels")
    assert os.path.isdir(images_dir)
    assert os.path.isdir(labels_dir)

    images = {
        os.path.splitext(name)[0]
        for name in os.listdir(images_dir)
        if name.lower().endswith(_IMAGE_EXTENSIONS)
    }
    labels = {
        os.path.splitext(name)[0]
        for name in os.listdir(labels_dir)
        if name.endswith(".txt")
    }
    assert images, f"No test images in {images_dir}"
    assert images == labels

    stats_path = os.path.join(
        output_root, "filesJSON_infos", f"fold_{fold}_stats.json"
    )
    assert os.path.isfile(stats_path)
    with open(stats_path, encoding="utf-8") as f:
        stats_names = {item["image_name"] for item in json.load(f)["test_metrics"]}
    disk_names = {
        name for name in os.listdir(images_dir)
        if name.lower().endswith(_IMAGE_EXTENSIONS)
    }
    assert stats_names == disk_names
