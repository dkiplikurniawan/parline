"""Export the OpenAPI schema of the running app to ``docs/openapi.json``.

python -m app.export_openapi           # write docs/openapi.json
python -m app.export_openapi --check   # exit 1 if docs/openapi.json is out of date
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Any

from app.config import Settings
from app.main import create_app
from data.paths import BACKEND_DIR

OPENAPI_PATH = BACKEND_DIR.parent / "docs" / "openapi.json"


def render(schema: dict[str, Any]) -> str:
    return json.dumps(schema, indent=2, ensure_ascii=False) + "\n"


def current_schema() -> dict[str, Any]:
    # The schema does not depend on runtime settings; a fixed secret avoids the warning.
    settings = Settings(JWT_SECRET_KEY="openapi-export-only")
    return create_app(settings).openapi()


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="fail if the file is stale")
    parser.add_argument("--output", type=Path, default=OPENAPI_PATH)
    args = parser.parse_args(argv)
    text = render(current_schema())
    if args.check:
        existing = args.output.read_text(encoding="utf-8") if args.output.exists() else ""
        if existing != text:
            print(
                f"{args.output} is out of date; run python -m app.export_openapi", file=sys.stderr
            )
            return 1
        print(f"{args.output} is up to date")
        return 0
    args.output.write_text(text, encoding="utf-8")
    print(f"Wrote {args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
