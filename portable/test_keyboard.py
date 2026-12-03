"""Exercise the keyboard extracted from the release using the official KeymanWeb engine."""
import argparse
import json
from pathlib import Path
from urllib.parse import urlparse
from zipfile import ZipFile

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[1]
PAGE = """<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<textarea aria-label="Test"></textarea><script src="/keymanweb.js"></script><script>
window.ready = (async () => {
  await keyman.init({attachType:'auto', ui:'none', root:'https://latru.test/'});
  await keyman.addKeyboards({id:'latru',name:'Tolk',languages:[{id:'ru',name:'Russian'}],
                             filename:'https://latru.test/latru.js'});
  await keyman.setActiveKeyboard('Keyboard_latru','ru');
  return keyman.getActiveKeyboard();
})();
</script>"""
ALPHABET = "абвгдеёжзийклмнопрстуфхцчшщъыьэюя"
TOKENS = "a b v g d e yo j z i y k l m n o p r s t u f x ts ch sh shch '' y' ' e' yu ya".split()
WORDS = [
    ("j", "ж"), ("jenshini ", "женщины "), ("Jenshini.", "Женщины."), ("JENSKY!", "ЖЕНСКИЙ!"),
    ("jensky ", "женский "), ("ona prishol ", "она пришла "), ("krasiviy devushka ", "красивая девушка "),
    ("bratan!", "братан!"), ("kalkulyator ", "калькулятор "), ("kompyuter ", "компьютер "),
    ("semya ", "семья "), ("eto ", "это "), ("esli ", "если "), ("schastye ", "счастье "),
    ("bolshoy ", "большой "), ("obyavlenie ", "объявление "), ("rabotaet ", "работает "),
    ("ajenshini ", "аженшини "), ("tsh tshch", "цх цхч"),
]
def run(assets_dir):
    with ZipFile(ROOT / "release/Tolk.kmp") as package:
        assert package.testzip() is None
        metadata = json.loads(package.read("kmp.json"))
        assert metadata["info"]["name"]["description"] == "Tolk"
        assert metadata["keyboards"][0]["languages"][0]["id"] == "ru"
        assert metadata["keyboards"][0]["version"] == "1.5"
        assert package.read("google-sans-latin.woff2")[:4] == b"wOF2"
        assert package.read("google-sans-cyrillic.woff2")[:4] == b"wOF2"
        assert package.read("latru.kmx")[:4] == b"KXTS"
        keyboard = package.read("latru.js")
    files = {name: (mime, (assets_dir / name).read_bytes()) for name, mime in [
        ("keymanweb.js", "text/javascript"), ("kmwosk.css", "text/css"),
        ("globe-hint.css", "text/css"), ("keymanweb-osk.ttf", "font/ttf")
    ]}
    files["latru.js"] = ("text/javascript", keyboard)
    def serve(route):
        path = urlparse(route.request.url).path
        if path == "/":
            route.fulfill(content_type="text/html", body=PAGE)
        elif Path(path).name in files:
            mime, body = files[Path(path).name]
            route.fulfill(content_type=mime, body=body)
        else:
            route.fulfill(status=404, body="")
    def check(label, actual, expected):
        assert actual == expected, f"{label}: got {actual!r}, expected {expected!r}"
    with sync_playwright() as pw:
        browser = pw.chromium.launch(channel="chrome")
        for device in ("Desktop", "Pixel 7", "iPhone 13"):
            options = {} if device == "Desktop" else dict(pw.devices[device])
            page = browser.new_page(**options)
            page.set_default_timeout(5000)
            page.route("**/*", serve)
            page.goto("https://latru.test/")
            check(device, page.evaluate("ready"), "Keyboard_latru")
            field = page.locator("textarea")
            if device == "Desktop":
                def type_keys(text):
                    for c in text:
                        key = {"!": "Shift+1", " ": "Space"}.get(c, c)
                        page.keyboard.press("Shift+" + c if c.isupper() else key)
                for source, expected in WORDS + [(" ".join(TOKENS), " ".join(ALPHABET))]:
                    field.fill("")
                    field.click()
                    type_keys(source)
                    check(source, field.input_value(), expected)
                field.fill("")
                type_keys("s")
                page.keyboard.press("Backspace")
                type_keys("j")
                check("backspace", field.input_value(), "ж")
            else:
                field.tap()
                key = page.locator('[id="default-K_J"]')
                key.wait_for(state="visible")
                check("Tolk key surface", key.evaluate("key => getComputedStyle(key).backgroundColor"),
                      "rgb(32, 32, 41)")
                label = key.locator(".kmw-key-text")
                check("Key typeface", label.evaluate("label => getComputedStyle(label).fontFamily.split(',')[0]"),
                      '"Google Sans"')
                check("Key font weight", label.evaluate("label => getComputedStyle(label).fontWeight"), "400")
                check("Embedded Cyrillic font", page.evaluate("""async () => {
                    const faces = await document.fonts.load('400 18px "Google Sans"', 'Ж');
                    return faces.some(face => face.status === "loaded");
                }"""), True)
                mode = page.locator('[id="default-T_LANGUAGE"]')
                check("Mode switch accent", mode.evaluate("key => getComputedStyle(key).backgroundColor"),
                      "rgb(199, 186, 250)")
                def tap(key, layer="default"):
                    page.locator(f'[id="{layer}-{key}"]').tap()
                for c in "jenshini jensky.":
                    key = {" ": "K_SPACE", ".": "K_PERIOD"}.get(c, "K_" + c.upper())
                    tap(key)
                check(device, field.input_value(), "женщины женский.")
                tap("K_SHIFT")
                tap("K_J", "shift")
                check("shift", field.input_value(), "женщины женский.Ж")
                tap("K_BKSP")
                tap("K_NUMLOCK")
                tap("K_7+default", "numeric")
                tap("K_LOWER", "numeric")
                tap("K_J")
                check("layers", field.input_value(), "женщины женский.7ж")
                tap("T_LANGUAGE")
                for char in "hello":
                    tap(f"U_{ord(char):04X}", "latin")
                tap("K_SPACE", "latin")
                tap("K_SHIFT", "latin")
                tap("U_0041", "latinshift")
                tap("K_NUMLOCK", "latin")
                tap("K_7+default", "latinnumeric")
                tap("K_LOWER", "latinnumeric")
                tap("T_LANGUAGE", "latin")
                for char in "bratan":
                    tap("K_" + char.upper())
                check("Latin and Cyrillic in one message", field.input_value(), "женщины женский.7жhello A7братан")
            print("PASS", device, flush=True)
            page.close()
        browser.close()

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine-dir", type=Path, required=True)
    run(parser.parse_args().engine_dir)
