import threading
import time

from sqlalchemy.orm import Session

from app.models.app_setting import AppSetting

COIN_THRESHOLD_KEY = "coin_confidence_threshold"
PAIRED_THRESHOLD_KEY = "paired_confidence_threshold"

DEFAULT_COIN_THRESHOLD = 0.40
DEFAULT_PAIRED_THRESHOLD = 0.40

MIN_THRESHOLD = 0.05
MAX_THRESHOLD = 0.95

_CACHE_TTL_SECONDS = 15.0
_cache_lock = threading.Lock()
_threshold_cache: dict[str, tuple[float, float]] = {}


def _clamp_threshold(value: float) -> float:
    return round(max(MIN_THRESHOLD, min(MAX_THRESHOLD, float(value))), 4)


def get_threshold(db: Session, key: str, default: float) -> float:
    row = db.query(AppSetting).filter(AppSetting.key == key).first()
    if row is None:
        return default
    try:
        return _clamp_threshold(float(row.value))
    except (ValueError, TypeError):
        return default


def get_confidence_thresholds(db: Session) -> dict[str, float]:
    coin = get_threshold(db, COIN_THRESHOLD_KEY, DEFAULT_COIN_THRESHOLD)
    paired = get_threshold(db, PAIRED_THRESHOLD_KEY, DEFAULT_PAIRED_THRESHOLD)
    now = time.monotonic()
    with _cache_lock:
        _threshold_cache[COIN_THRESHOLD_KEY] = (coin, now)
        _threshold_cache[PAIRED_THRESHOLD_KEY] = (paired, now)
    return {
        "coin_threshold": coin,
        "paired_threshold": paired,
    }


def set_confidence_thresholds(
    db: Session,
    coin_threshold: float | None = None,
    paired_threshold: float | None = None,
) -> dict[str, float]:
    if coin_threshold is not None:
        val = _clamp_threshold(coin_threshold)
        row = db.query(AppSetting).filter(AppSetting.key == COIN_THRESHOLD_KEY).first()
        if row is None:
            db.add(AppSetting(key=COIN_THRESHOLD_KEY, value=f"{val:.4f}"))
        else:
            row.value = f"{val:.4f}"

    if paired_threshold is not None:
        val = _clamp_threshold(paired_threshold)
        row = db.query(AppSetting).filter(AppSetting.key == PAIRED_THRESHOLD_KEY).first()
        if row is None:
            db.add(AppSetting(key=PAIRED_THRESHOLD_KEY, value=f"{val:.4f}"))
        else:
            row.value = f"{val:.4f}"

    db.commit()
    return get_confidence_thresholds(db)


def get_threshold_live(key: str, default: float = 0.40) -> float:
    """Return TTL-cached threshold so multi-worker deployments converge quickly."""
    now = time.monotonic()
    with _cache_lock:
        cached = _threshold_cache.get(key)
        if cached is not None and (now - cached[1]) < _CACHE_TTL_SECONDS:
            return cached[0]

    from app.db.session import SessionLocal

    db = SessionLocal()
    try:
        val = get_threshold(db, key, default)
    except Exception:
        # Do not cache fallback defaults permanently on transient DB errors.
        return default
    finally:
        db.close()

    with _cache_lock:
        _threshold_cache[key] = (val, time.monotonic())
    return val
