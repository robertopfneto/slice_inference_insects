import json

import cv2
import numpy as np
import pytest
import yaml

from config.settings import SlicingConfig
from dataset.kfold_generator import AsahiKFoldValidator


def _write_coco_dataset(root, image_count=4):
    images, annotations = [], []
    for index in range(1, image_count + 1):
        name = f"image_{index}.jpg"
        cv2.imwrite(str(root / name), np.zeros((32, 32, 3), dtype=np.uint8))
        images.append({"id": index, "file_name": name, "width": 32, "height": 32})
        annotations.append({
            "id": index,
            "image_id": index,
            "category_id": 1,
            "bbox": [8, 8, 8, 8],
            "area": 64,
        })
    coco = {
        "images": images,
        "annotations": annotations,
        "categories": [{"id": 1, "name": "insect"}],
    }
    (root / "_annotations.coco.json").write_text(json.dumps(coco))


def test_generator_writes_trainable_deterministic_folds(tmp_path):
    source = tmp_path / "source"
    output = tmp_path / "output"
    source.mkdir()
    _write_coco_dataset(source)

    generator = AsahiKFoldValidator(
        dataset_path=str(source),
        slicing_config=SlicingConfig("sahi", (16, 16), 0.25),
        n_splits=2,
        output_root=str(output),
        seed=7,
        val_ratio=0.5,
        ioa_threshold=0.2,
        empty_tile_ratio=0.1,
    )
    folds = generator.run()

    assert len(folds) == 2
    manifest = json.loads((output / "dataset_manifest.json").read_text())
    assert manifest["layout"]["image_dir_pattern"] == "{fold}/{split}/images"
    assert manifest["tiling"]["mode"] == "sahi"
    assert manifest["tiling"]["overlap_ratio"] == 0.25
    for fold in (1, 2):
        data = yaml.safe_load(
            (output / "filesJSON_infos" / f"fold_{fold}.yaml").read_text()
        )
        assert data["names"] == {0: "insect"}
        assert list((output / f"fold_{fold}/train/images").glob("*.jpg"))
        assert list((output / f"fold_{fold}/train/labels").glob("*.txt"))
        assert list((output / f"fold_{fold}/test/images").glob("*.jpg"))
        assert not list((output / f"fold_{fold}/train").glob(".empty_tiles_*"))
        assert (output / "filesJSON" / f"fold_{fold}_train.json").is_file()
        assert (output / "filesJSON" / f"fold_{fold}_val.json").is_file()
        assert (output / "filesJSON" / f"fold_{fold}_test.json").is_file()
        assert (output / "filesJSON_infos" / f"fold_{fold}_stats.json").is_file()


def test_modes_use_the_same_source_image_splits(tmp_path):
    source = tmp_path / "source"
    source.mkdir()
    _write_coco_dataset(source, image_count=6)

    def split_names(mode):
        generator = AsahiKFoldValidator(
            dataset_path=str(source),
            slicing_config=SlicingConfig(mode, (16, 16), 0.15),
            n_splits=3,
            output_root=str(tmp_path / mode),
            seed=42,
            val_ratio=0.25,
        )
        return [
            tuple(tuple(img["file_name"] for img in split) for split in fold)
            for fold in generator._make_splits(generator._valid_images())
        ]

    assert split_names("sahi") == split_names("asahi")
    assert split_names("sahi") == split_names("asahi_rect")


def test_rectangular_tiles_are_letterboxed_with_valid_labels(tmp_path):
    source = tmp_path / "source"
    source.mkdir()
    image = np.zeros((32, 64, 3), dtype=np.uint8)
    cv2.imwrite(str(source / "wide.jpg"), image)
    coco = {
        "images": [{"id": 1, "file_name": "wide.jpg", "width": 64, "height": 32}],
        "annotations": [{
            "id": 1, "image_id": 1, "category_id": 1,
            "bbox": [16, 8, 8, 8], "area": 64,
        }],
        "categories": [{"id": 1, "name": "insect"}],
    }
    (source / "_annotations.coco.json").write_text(json.dumps(coco))
    generator = AsahiKFoldValidator(
        dataset_path=str(source),
        slicing_config=SlicingConfig("asahi_rect", (640, 640), 0.15),
        n_splits=2,
        output_root=str(tmp_path / "output"),
        ioa_threshold=0.2,
    )

    annotated, _, _ = generator._collect_tiles(coco["images"][0])
    rectangular_tiles = [item for item in annotated if "_tile_" in item[1]]
    assert rectangular_tiles
    for tile, _, lines in rectangular_tiles:
        assert tile.shape[:2] == (640, 640)
        for line in lines:
            _, cx, cy, width, height = map(float, line.split())
            assert 0 <= cx <= 1 and 0 <= cy <= 1
            assert 0 < width <= 1 and 0 < height <= 1


def _write_wide_dataset(root, image_count=4):
    """64x32 images with one 16x8 box at (8, 8) so direct and letterbox differ."""
    images, annotations = [], []
    for index in range(1, image_count + 1):
        name = f"wide_{index}.jpg"
        cv2.imwrite(str(root / name), np.full((32, 64, 3), 200, dtype=np.uint8))
        images.append({"id": index, "file_name": name, "width": 64, "height": 32})
        annotations.append({
            "id": index, "image_id": index, "category_id": 1,
            "bbox": [8, 8, 16, 8], "area": 128,
        })
    coco = {"images": images, "annotations": annotations,
            "categories": [{"id": 1, "name": "insect"}]}
    (root / "_annotations.coco.json").write_text(json.dumps(coco))


def _no_slice_generator(tmp_path, resize):
    source = tmp_path / "source"
    source.mkdir()
    _write_wide_dataset(source)
    return AsahiKFoldValidator(
        dataset_path=str(source),
        slicing_config=SlicingConfig("none", (32, 32), 0.0, resize=resize),
        n_splits=2,
        output_root=str(tmp_path / f"out_{resize}"),
        seed=7,
        val_ratio=0.5,
    )



@pytest.mark.parametrize("resize,expected", [
    # direct: normalized coordinates are unchanged by a stretch
    ("direct", "0 0.250000 0.375000 0.250000 0.250000"),
    # letterbox: scale 0.5, pad_y 8 -> cy = (12*0.5 + 8) / 32
    ("letterbox", "0 0.250000 0.437500 0.250000 0.125000"),
])
def test_no_slice_baseline_resizes_every_split(tmp_path, resize, expected):
    generator = _no_slice_generator(tmp_path, resize)
    generator.run()
    out = tmp_path / f"out_{resize}"

    for fold in (1, 2):
        for split in ("train", "val", "test"):
            images = sorted((out / f"fold_{fold}/{split}/images").glob("*.jpg"))
            assert images, f"fold_{fold}/{split} is empty"
            for image_path in images:
                assert image_path.stem.startswith("wide_")  # original stem, no _fi/_tile
                assert cv2.imread(str(image_path)).shape[:2] == (32, 32)
                label = out / f"fold_{fold}/{split}/labels/{image_path.stem}.txt"
                assert label.read_text() == expected
    manifest = json.loads((out / "dataset_manifest.json").read_text())
    assert manifest["tiling"]["resize"] == resize


def test_no_slice_requires_resize(tmp_path):
    with pytest.raises(ValueError, match="resize"):
        _no_slice_generator(tmp_path, None)
