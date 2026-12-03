"""Stage the static download page and release files in .build/site."""
from argparse import ArgumentParser
import json
import plistlib
import re
from pathlib import Path
import runpy
import shutil
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "site"
TARGET = ROOT / ".build" / "site"

parser = ArgumentParser(description=__doc__)
parser.add_argument("--github-repo", help="Repository for release downloads in owner/name format")
parser.add_argument("--windows-url", help="HTTPS URL for the Windows installer on separate file hosting")
options = parser.parse_args()
if options.github_repo and not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", options.github_repo):
    parser.error("--github-repo requires owner/name")
version = plistlib.loads((ROOT / "AppBundle/Info.plist").read_bytes())["CFBundleShortVersionString"]
mac_archive = f"Tolk-macOS-{version}.zip"
if options.windows_url:
    url = urlsplit(options.windows_url)
    if url.scheme != "https" or not url.hostname or any(c in options.windows_url for c in '"<> \t\n'):
        parser.error("--windows-url requires a valid HTTPS URL")

downloads = TARGET / "downloads"
downloads.mkdir(parents=True, exist_ok=True)
for file in SOURCE.iterdir():
    if file.is_file():
        shutil.copy(file, TARGET / file.name)

rules = runpy.run_path(str(ROOT / "portable" / "build.py"))
web = {name.lower(): rules[name] for name in ("LETTERS", "DIGRAPHS", "CONSONANTS", "CORRECTIONS")}
(TARGET / "rules.js").write_text("window.tolkRules = " + json.dumps(web, ensure_ascii=False) + ";\n", encoding="utf-8")
page = TARGET / "index.html"
html = page.read_text(encoding="utf-8")
android_preview = "Tolk-Android-preview.apk"
for name in ("Tolk.kmp", mac_archive, "Tolk-Windows.exe", android_preview):
    local_target = downloads / name
    url = None
    if name == "Tolk-Windows.exe" and options.windows_url:
        url = options.windows_url
    elif options.github_repo:
        tag = "mobile-v0.1.0" if name == android_preview else f"v{version}"
        url = f"https://github.com/{options.github_repo}/releases/download/{tag}/{name}"
    if url:
        html = html.replace(f'downloads/{name}" download', f'{url}"')
        local_target.unlink(missing_ok=True)
    else:
        shutil.copyfile(ROOT / "release" / name, local_target)
page.write_text(html, encoding="utf-8")
for retired in downloads.glob("Tolk-macOS-*.zip"):
    if retired.name != mac_archive:
        retired.unlink()
print(TARGET)
