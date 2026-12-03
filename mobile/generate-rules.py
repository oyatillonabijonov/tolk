"""Export Tolk's existing portable rules for the native mobile keyboards."""
import json
from pathlib import Path
import runpy

root = Path(__file__).resolve().parents[1]
rules = runpy.run_path(str(root / "portable" / "build.py"))
fields = ("LETTERS", "DIGRAPHS", "CONSONANTS", "CORRECTIONS")
mobile = {field.lower(): rules[field] for field in fields}
(root / "mobile/shared/rules.json").write_text(
    json.dumps(mobile, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
)
