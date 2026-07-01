"""
ml_inference.py – NumiIT YOLO model inference service.

Loads the two trained segmentation models at startup (singleton pattern)
and exposes two public functions:
  • infer_coin(image_path)       → coin era recognition
  • infer_character(image_path)  → Brahmi character recognition

Both return structured dicts compatible with the API schemas.
"""

from __future__ import annotations

import logging
import math
from pathlib import Path
from typing import Any
import cv2

logger = logging.getLogger(__name__)

# ─────────────────────────────────────────────────────────────────────────────
# Absolute paths to the two trained model weights
# ─────────────────────────────────────────────────────────────────────────────

_REPO_ROOT = Path(__file__).resolve().parents[4]

COIN_MODEL_PATH = (
    _REPO_ROOT
    / "runs_coins_final"
    / "segment"
    / "brahmi_coins_identification"
    / "initial_19_coins"
    / "weights"
    / "best.pt"
)

CHAR_MODEL_PATH = (
    _REPO_ROOT
    / "runs"
    / "segment"
    / "brahmi_character_handwritten_identification"
    / "handwritten_character"
    / "weights"
    / "best.pt"
)

# ─────────────────────────────────────────────────────────────────────────────
# Dynasty / era context lookup for coin classes
#
# Keys are YOLO class names (as stored in the model's .names dict).
# Add / rename entries here when you retrain with new classes.
# ─────────────────────────────────────────────────────────────────────────────

ERA_CONTEXT: dict[str, dict[str, str]] = {
    # Rudrasena variants
    "rudrasena_i": {
        "era": "Rudrasena I",
        "dynasty": "Western Kshatrapas (c. 200–222 CE)",
        "script": "Brahmi",
        "transliteration": "Rājadhirāja Rudrasena",
        "translation": "Great King Rudrasena",
        "description": "Silver dramma of Rudrasena I, featuring royal bust obverse and Brahmi legend reverse.",
    },
    "rudrasena_ii": {
        "era": "Rudrasena II",
        "dynasty": "Western Kshatrapas (c. 255–278 CE)",
        "script": "Brahmi",
        "transliteration": "Mahākṣatrapa Rudrasena",
        "translation": "Great Satrap Rudrasena II",
        "description": "Silver dramma of Rudrasena II with Kshatrapa titles in Brahmi script.",
    },
    "rudrasena_iii": {
        "era": "Rudrasena III",
        "dynasty": "Western Kshatrapas (c. 348–380 CE)",
        "script": "Brahmi",
        "transliteration": "Svāmi Mahākṣatrapa Rudrasena",
        "translation": "Lord Great Satrap Rudrasena III",
        "description": "Late Western Kshatrapa coinage with elaborate Brahmi inscriptions.",
    },
    "rudrasena_iv": {
        "era": "Rudrasena IV",
        "dynasty": "Western Kshatrapas (c. 382–388 CE)",
        "script": "Brahmi",
        "transliteration": "Mahākṣatrapa Rudrasena",
        "translation": "Great Satrap Rudrasena IV",
        "description": "Last phase Western Kshatrapa coin before Gupta conquest.",
    },
    # Chastana lineage
    "chastana": {
        "era": "Chastana",
        "dynasty": "Western Kshatrapas (c. 78–130 CE)",
        "script": "Brahmi & Kharoshthi",
        "transliteration": "Mahākṣatrapa Chaṣṭana",
        "translation": "Great Satrap Chastana",
        "description": "Founder of the Kardamaka dynasty; bilingual silver coinage.",
    },
    "jayadaman": {
        "era": "Jayadaman",
        "dynasty": "Western Kshatrapas (c. 170–178 CE)",
        "script": "Brahmi",
        "transliteration": "Kṣatrapa Jayadāman",
        "translation": "Satrap Jayadaman",
        "description": "Short-reign Kshatrapa whose coins are comparatively rare.",
    },
    "damajadasri_i": {
        "era": "Damajadasri I",
        "dynasty": "Western Kshatrapas (c. 178–197 CE)",
        "script": "Brahmi",
        "transliteration": "Mahākṣatrapa Dāmājadasri",
        "translation": "Great Satrap Damajadasri I",
        "description": "Prolific reign; standardised the dramma coinage format.",
    },
    "damajadasri_ii": {
        "era": "Damajadasri II",
        "dynasty": "Western Kshatrapas (c. 232–235 CE)",
        "script": "Brahmi",
        "transliteration": "Mahākṣatrapa Dāmājadasri",
        "translation": "Great Satrap Damajadasri II",
        "description": "Brief interlude ruler between Rudrasena lines.",
    },
    "viradaman": {
        "era": "Viradaman",
        "dynasty": "Western Kshatrapas (c. 234–238 CE)",
        "script": "Brahmi",
        "transliteration": "Mahākṣatrapa Vīradāman",
        "translation": "Great Satrap Viradaman",
        "description": "Coins show degraded portrait style typical of mid-3rd century.",
    },
    "visvavarman": {
        "era": "Visvavarman",
        "dynasty": "Western Kshatrapas (c. 238–250 CE)",
        "script": "Brahmi",
        "transliteration": "Mahākṣatrapa Viśvavarman",
        "translation": "Great Satrap Visvavarman",
        "description": "Transitional ruler; coins bridge two Rudrasena lines.",
    },
    "yasodaman_i": {
        "era": "Yasodaman I",
        "dynasty": "Western Kshatrapas (c. 222–225 CE)",
        "script": "Brahmi",
        "transliteration": "Mahākṣatrapa Yaśodāman",
        "translation": "Great Satrap Yasodaman I",
        "description": "Short-reign; notable for high silver purity coinage.",
    },
    "yasodaman_ii": {
        "era": "Yasodaman II",
        "dynasty": "Western Kshatrapas (c. 278–295 CE)",
        "script": "Brahmi",
        "transliteration": "Svāmi Yaśodāman",
        "translation": "Lord Yasodaman II",
        "description": "Coins show Brahmi legend with royal epithets.",
    },
    "abhyadaman": {
        "era": "Abhyadaman",
        "dynasty": "Western Kshatrapas (c. 295–300 CE)",
        "script": "Brahmi",
        "transliteration": "Mahākṣatrapa Abhyadāman",
        "translation": "Great Satrap Abhyadaman",
        "description": "Rare coins from a transitional period.",
    },
    "isvaradatta": {
        "era": "Isvaradatta",
        "dynasty": "Abhira / anti-Kshatrapa (c. 235 CE)",
        "script": "Brahmi",
        "transliteration": "Mahākṣatrapa Īśvaradatta",
        "translation": "Great Satrap Isvaradatta",
        "description": "Usurper who briefly controlled western India; very rare coins.",
    },
    "nahapana": {
        "era": "Nahapana",
        "dynasty": "Western Kshatrapas (c. 105–125 CE)",
        "script": "Brahmi & Kharoshthi",
        "transliteration": "Kṣaharāta Nahapāna",
        "translation": "Kshaharata Nahapana",
        "description": "Early bilingual silver coinage; predecessor dynasty to Kardamakas.",
    },
    "rudradaman_i": {
        "era": "Rudradaman I",
        "dynasty": "Western Kshatrapas (c. 130–150 CE)",
        "script": "Brahmi",
        "transliteration": "Mahākṣatrapa Rudradāman",
        "translation": "Great Satrap Rudradaman I",
        "description": "Most celebrated Kshatrapa ruler; issued famous Junagadh inscription.",
    },
    "brahmi_kshatrap": {
        "era": "Brahmi Kshatrap",
        "dynasty": "Western Kshatrapas (generic)",
        "script": "Brahmi",
        "transliteration": "Mahākṣatrapa",
        "translation": "Great Satrap",
        "description": "Western Kshatrapa silver dramma with standard Brahmi legend.",
    },
    "unknown": {
        "era": "Unknown / Other Era",
        "dynasty": "Unidentified",
        "script": "Unknown",
        "transliteration": "—",
        "translation": "Could not identify era",
        "description": "This coin does not match any era in the current training set.",
    },
}

# ─────────────────────────────────────────────────────────────────────────────
# Brahmi character transliteration table
# ─────────────────────────────────────────────────────────────────────────────

BRAHMI_CHAR_MAP: dict[str, dict[str, str]] = {
    "a": {"unicode": "𑀅", "iast": "a", "meaning": "Vowel 'a'"},
    "aa": {"unicode": "𑀆", "iast": "ā", "meaning": "Long vowel 'ā'"},
    "i": {"unicode": "𑀇", "iast": "i", "meaning": "Vowel 'i'"},
    "ii": {"unicode": "𑀈", "iast": "ī", "meaning": "Long vowel 'ī'"},
    "u": {"unicode": "𑀉", "iast": "u", "meaning": "Vowel 'u'"},
    "uu": {"unicode": "𑀊", "iast": "ū", "meaning": "Long vowel 'ū'"},
    "ka": {"unicode": "𑀓", "iast": "ka", "meaning": "Consonant 'ka'"},
    "kha": {"unicode": "𑀔", "iast": "kha", "meaning": "Consonant 'kha'"},
    "ga": {"unicode": "𑀕", "iast": "ga", "meaning": "Consonant 'ga'"},
    "gha": {"unicode": "𑀖", "iast": "gha", "meaning": "Consonant 'gha'"},
    "ca": {"unicode": "𑀘", "iast": "ca", "meaning": "Consonant 'ca'"},
    "ja": {"unicode": "𑀚", "iast": "ja", "meaning": "Consonant 'ja'"},
    "ta": {"unicode": "𑀢", "iast": "ta", "meaning": "Consonant 'ta'"},
    "tha": {"unicode": "𑀣", "iast": "tha", "meaning": "Consonant 'tha'"},
    "da": {"unicode": "𑀤", "iast": "da", "meaning": "Consonant 'da'"},
    "dha": {"unicode": "𑀥", "iast": "dha", "meaning": "Consonant 'dha'"},
    "na": {"unicode": "𑀦", "iast": "na", "meaning": "Consonant 'na'"},
    "pa": {"unicode": "𑀧", "iast": "pa", "meaning": "Consonant 'pa'"},
    "ba": {"unicode": "𑀩", "iast": "ba", "meaning": "Consonant 'ba'"},
    "ma": {"unicode": "𑀫", "iast": "ma", "meaning": "Consonant 'ma'"},
    "ya": {"unicode": "𑀬", "iast": "ya", "meaning": "Consonant 'ya'"},
    "ra": {"unicode": "𑀭", "iast": "ra", "meaning": "Consonant 'ra'"},
    "la": {"unicode": "𑀮", "iast": "la", "meaning": "Consonant 'la'"},
    "va": {"unicode": "𑀯", "iast": "va", "meaning": "Consonant 'va'"},
    "sa": {"unicode": "𑀲", "iast": "sa", "meaning": "Consonant 'sa'"},
    "ha": {"unicode": "𑀳", "iast": "ha", "meaning": "Consonant 'ha'"},
}


# ─────────────────────────────────────────────────────────────────────────────
# Singleton model holder
# ─────────────────────────────────────────────────────────────────────────────

class _ModelHolder:
    """Lazy-loaded singleton holding both YOLO models."""

    def __init__(self) -> None:
        self._coin_model: Any | None = None
        self._char_model: Any | None = None
        self._coin_names: dict[int, str] = {}
        self._char_names: dict[int, str] = {}

    def _load_coin_model(self) -> Any:
        if self._coin_model is None:
            try:
                from ultralytics import YOLO  # type: ignore[import-untyped]
                logger.info("Loading coin recognition model from %s", COIN_MODEL_PATH)
                self._coin_model = YOLO(str(COIN_MODEL_PATH))
                self._coin_names = self._coin_model.names  # {0: 'class_name', ...}
                logger.info("Coin model loaded. Classes: %s", self._coin_names)
            except Exception as exc:
                logger.error("Failed to load coin model: %s", exc)
                raise
        return self._coin_model

    def _load_char_model(self) -> Any:
        if self._char_model is None:
            try:
                from ultralytics import YOLO  # type: ignore[import-untyped]
                logger.info("Loading character recognition model from %s", CHAR_MODEL_PATH)
                self._char_model = YOLO(str(CHAR_MODEL_PATH))
                self._char_names = self._char_model.names
                logger.info("Character model loaded. Classes: %s", self._char_names)
            except Exception as exc:
                logger.error("Failed to load character model: %s", exc)
                raise
        return self._char_model

    @property
    def coin_model(self) -> Any:
        return self._load_coin_model()

    @property
    def char_model(self) -> Any:
        return self._load_char_model()

    @property
    def coin_names(self) -> dict[int, str]:
        self._load_coin_model()
        return self._coin_names

    @property
    def char_names(self) -> dict[int, str]:
        self._load_char_model()
        return self._char_names


_holder = _ModelHolder()


# ─────────────────────────────────────────────────────────────────────────────
# Helper utilities
# ─────────────────────────────────────────────────────────────────────────────

def _normalize_class_name(raw: str) -> str:
    """Lowercase, strip spaces, replace spaces/dashes with underscores."""
    return raw.strip().lower().replace(" ", "_").replace("-", "_")


def _get_era_context(class_name: str) -> dict[str, str]:
    """Return era context dict; falls back to unknown if key not found."""
    key = _normalize_class_name(class_name)
    return ERA_CONTEXT.get(key, ERA_CONTEXT["unknown"])


def _build_era_scores_from_predictions(
    raw_class_confs: dict[int, float],
    all_class_names: dict[int, str],
) -> list[dict]:
    """
    Build the full era_scores list including classes with 0% confidence.

    raw_class_confs: {class_id: max_confidence_seen}  (only detected classes)
    all_class_names: {class_id: class_name}  (all model classes)

    Returns list sorted by confidence descending.
    """
    scores: list[dict] = []
    for class_id, class_name in all_class_names.items():
        conf = raw_class_confs.get(class_id, 0.0)
        ctx = _get_era_context(class_name)
        scores.append({
            "era": ctx["era"],
            "class_name": class_name,
            "confidence": round(conf, 4),
            "is_primary": False,  # set after sorting
        })

    # Sort descending by confidence
    scores.sort(key=lambda x: x["confidence"], reverse=True)

    # Mark highest-confidence as primary (only if > 0)
    if scores and scores[0]["confidence"] > 0:
        scores[0]["is_primary"] = True

    return scores


# ─────────────────────────────────────────────────────────────────────────────
# Public API
# ─────────────────────────────────────────────────────────────────────────────

def infer_coin(image_path: str) -> dict:
    """
    Run coin-era recognition on the given image.

    Returns:
    {
      "scan_mode": "coin",
      "era_scores": [{"era": str, "confidence": float, "is_primary": bool}, ...],
      "primary_era": str,
      "primary_confidence": float,
      "dynasty_context": str,
      "script": str,
      "transliteration": str,
      "translation": str,
      "regions": [DetectedRegion-compatible dict, ...]
    }
    """
    try:
        model = _holder.coin_model
        all_names = _holder.coin_names

        results = model.predict(
            source=image_path,
            conf=0.40,   # very low threshold — we want ALL classes for negative display
            iou=0.42,
            verbose=False,
            save=False,
        )

        # Overwrite the original image with YOLO's plotted image
        for result in results:
            if result.boxes is not None:
                im_bgr = result.plot()
                cv2.imwrite(image_path, im_bgr)

        # Collect per-class max confidence across all detections
        raw_class_confs: dict[int, float] = {}
        raw_boxes: list[dict] = []

        for result in results:
            if result.boxes is None:
                continue
            boxes = result.boxes
            for i in range(len(boxes)):
                cls_id = int(boxes.cls[i].item())
                conf = float(boxes.conf[i].item())
                raw_class_confs[cls_id] = max(raw_class_confs.get(cls_id, 0.0), conf)

                # Bounding box in xyxyn (normalised)
                xyxyn = boxes.xyxyn[i].tolist()
                x1, y1, x2, y2 = xyxyn
                raw_boxes.append({
                    "class_id": cls_id,
                    "conf": conf,
                    "left": round(x1, 4),
                    "top": round(y1, 4),
                    "width": round(x2 - x1, 4),
                    "height": round(y2 - y1, 4),
                })

        era_scores = _build_era_scores_from_predictions(raw_class_confs, all_names)

        # Primary prediction
        primary = era_scores[0] if era_scores else None
        primary_class = primary["class_name"] if primary else "unknown"
        primary_conf = primary["confidence"] if primary else 0.0
        ctx = _get_era_context(primary_class)

        # Build region list — use best bounding box for primary class, else full frame
        primary_box = next(
            (b for b in sorted(raw_boxes, key=lambda x: -x["conf"])
             if b["class_id"] == next(
                 (k for k, v in all_names.items()
                  if _normalize_class_name(v) == _normalize_class_name(primary_class)),
                 -1
             )),
            None,
        )

        if primary_box:
            bbox = {
                "left": primary_box["left"],
                "top": primary_box["top"],
                "width": primary_box["width"],
                "height": primary_box["height"],
            }
        else:
            bbox = {"left": 0.05, "top": 0.05, "width": 0.9, "height": 0.9}

        regions = [
            {
                "regionIndex": 0,
                "boundingBox": bbox,
                "scriptName": ctx["script"],
                "originalText": ctx.get("unicode_sample", ""),
                "transliteration": ctx["transliteration"],
                "translation": ctx["translation"],
                "dynastyContext": f"{ctx['era']} – {ctx['dynasty']} | {ctx['description']}",
                "confidence": primary_conf,
                "glyphCount": 0,
            }
        ]

        return {
            "scan_mode": "coin",
            "era_scores": era_scores,
            "primary_era": ctx["era"],
            "primary_confidence": primary_conf,
            "dynasty_context": ctx["dynasty"],
            "script": ctx["script"],
            "transliteration": ctx["transliteration"],
            "translation": ctx["translation"],
            "regions": regions,
        }

    except Exception as exc:
        logger.exception("Coin inference failed: %s", exc)
        # Return graceful fallback so the API doesn't 500
        return {
            "scan_mode": "coin",
            "era_scores": [
                {"era": "Unknown / Other Era", "class_name": "unknown",
                 "confidence": 0.0, "is_primary": True}
            ],
            "primary_era": "Unknown / Other Era",
            "primary_confidence": 0.0,
            "dynasty_context": "Unidentified",
            "script": "Unknown",
            "transliteration": "—",
            "translation": "Model inference failed",
            "regions": [
                {
                    "regionIndex": 0,
                    "boundingBox": {"left": 0.05, "top": 0.05, "width": 0.9, "height": 0.9},
                    "scriptName": "Unknown",
                    "originalText": "",
                    "transliteration": "—",
                    "translation": "Model inference failed",
                    "dynastyContext": str(exc),
                    "confidence": 0.0,
                    "glyphCount": 0,
                }
            ],
        }


def infer_character(image_path: str) -> dict:
    """
    Run Brahmi character recognition on the given image.

    Returns:
    {
      "scan_mode": "character",
      "characters": [{"char": str, "unicode": str, "iast": str, "confidence": float,
                       "boundingBox": {...}}, ...],
      "regions": [DetectedRegion-compatible dict, ...]
    }
    """
    try:
        model = _holder.char_model
        all_names = _holder.char_names

        results = model.predict(
            source=image_path,
            conf=0.40,
            iou=0.42,
            verbose=False,
            save=False,
        )

        # Overwrite the original image with YOLO's plotted image
        for result in results:
            if result.boxes is not None:
                im_bgr = result.plot()
                cv2.imwrite(image_path, im_bgr)

        characters: list[dict] = []
        regions: list[dict] = []
        region_idx = 0

        for result in results:
            if result.boxes is None:
                continue
            boxes = result.boxes
            for i in range(len(boxes)):
                cls_id = int(boxes.cls[i].item())
                conf = float(boxes.conf[i].item())
                cls_name = all_names.get(cls_id, f"char_{cls_id}")
                norm_name = _normalize_class_name(cls_name)
                
                # Drop 'unknown' or dash bounding boxes instead of returning them
                if "unknown" in norm_name or norm_name == "_" or cls_name in ("-", "—"):
                    continue

                char_info = BRAHMI_CHAR_MAP.get(norm_name, {})

                xyxyn = boxes.xyxyn[i].tolist()
                x1, y1, x2, y2 = xyxyn
                bbox = {
                    "left": round(x1, 4),
                    "top": round(y1, 4),
                    "width": round(x2 - x1, 4),
                    "height": round(y2 - y1, 4),
                }

                unicode_char = char_info.get("unicode", cls_name)
                iast = char_info.get("iast", cls_name)
                meaning = char_info.get("meaning", f"Brahmi character '{cls_name}'")

                characters.append({
                    "char": cls_name,
                    "unicode": unicode_char,
                    "iast": iast,
                    "confidence": round(conf, 4),
                    "boundingBox": bbox,
                })

                regions.append({
                    "regionIndex": region_idx,
                    "boundingBox": bbox,
                    "scriptName": "Brahmi",
                    "originalText": unicode_char,
                    "transliteration": iast,
                    "translation": meaning,
                    "dynastyContext": "Brahmi Script – Handwritten / Distorted Character Recognition",
                    "confidence": round(conf, 4),
                    "glyphCount": 1,
                })
                region_idx += 1

        # Sort by left-to-right reading order (left position)
        characters.sort(key=lambda c: c["boundingBox"]["left"])
        regions.sort(key=lambda r: r["boundingBox"]["left"])

        # Re-index regions after sort
        for i, r in enumerate(regions):
            r["regionIndex"] = i

        if not regions:
            # No characters detected
            regions = [
                {
                    "regionIndex": 0,
                    "boundingBox": {"left": 0.05, "top": 0.05, "width": 0.9, "height": 0.9},
                    "scriptName": "Brahmi",
                    "originalText": "",
                    "transliteration": "—",
                    "translation": "No Brahmi characters detected",
                    "dynastyContext": "Brahmi Script – Handwritten / Distorted Character Recognition",
                    "confidence": 0.0,
                    "glyphCount": 0,
                }
            ]

        return {
            "scan_mode": "character",
            "characters": characters,
            "regions": regions,
        }

    except Exception as exc:
        logger.exception("Character inference failed: %s", exc)
        return {
            "scan_mode": "character",
            "characters": [],
            "regions": [
                {
                    "regionIndex": 0,
                    "boundingBox": {"left": 0.05, "top": 0.05, "width": 0.9, "height": 0.9},
                    "scriptName": "Brahmi",
                    "originalText": "",
                    "transliteration": "—",
                    "translation": "Character model inference failed",
                    "dynastyContext": str(exc),
                    "confidence": 0.0,
                    "glyphCount": 0,
                }
            ],
        }
