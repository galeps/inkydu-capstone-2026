"""Shared manifest discovery for content-production tools; no app-code book list."""
import json
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
APP_ROOT = REPO_ROOT / "Inkydu"


def story_packs(available_only=False):
    for path in sorted((APP_ROOT / "StoryPacks").glob("*/manifest.json")):
        manifest = json.loads(path.read_text())
        if manifest.get("schemaVersion") != 1:
            raise ValueError(f"Unsupported story schema: {path}")
        if available_only and not manifest["isAvailable"]:
            continue
        relative = Path(manifest["contentFile"])
        if relative.is_absolute() or ".." in relative.parts:
            raise ValueError(f"Unsafe content path: {path}")
        content = path.parent / relative
        yield manifest, json.loads(content.read_text())
