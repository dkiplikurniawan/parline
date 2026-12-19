"""Read-only access to ``backend/artifacts`` (written by data/forecasting.py)."""

from __future__ import annotations

import json
import logging
import threading
from pathlib import Path
from typing import Any

LOG = logging.getLogger("parline.artifacts")


class ArtifactStore:
    """Loads metrics.json, re-reading it whenever the file changes on disk."""

    def __init__(self, directory: Path) -> None:
        self.directory = Path(directory)
        self._lock = threading.Lock()
        self._cached: tuple[float, dict[str, Any]] | None = None

    @property
    def metrics_path(self) -> Path:
        return self.directory / "metrics.json"

    def metrics(self) -> dict[str, Any] | None:
        """Parsed metrics.json, or None when it does not exist.

        A file that exists but cannot be parsed is logged as an ERROR and treated as
        unavailable, so the API keeps serving operational data.
        """
        path = self.metrics_path
        try:
            mtime = path.stat().st_mtime
        except FileNotFoundError:
            return None
        with self._lock:
            if self._cached is not None and self._cached[0] == mtime:
                return self._cached[1]
            try:
                payload = json.loads(path.read_text(encoding="utf-8"))
            except (OSError, json.JSONDecodeError):
                LOG.error(
                    "Cannot read %s; model accuracy is reported as unavailable", path, exc_info=True
                )
                return None
            self._cached = (mtime, payload)
            return payload
