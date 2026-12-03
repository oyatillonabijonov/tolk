"""Build Tolk's desktop and touch keyboards with the same Keyman rules."""
import argparse
from base64 import b64encode
import itertools
import json
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / ".build" / "portable"
RELEASE = ROOT / "release"
LETTERS = {
    "a": "а", "b": "б", "c": "ц", "d": "д", "e": "е", "f": "ф", "g": "г",
    "h": "х", "i": "и", "j": "ж", "k": "к", "l": "л", "m": "м", "n": "н",
    "o": "о", "p": "п", "q": "к", "r": "р", "s": "с", "t": "т", "u": "у",
    "v": "в", "w": "в", "x": "х", "y": "й", "z": "з", "'": "ь",
}
DIGRAPHS = {
    "shch": "щ", "sch": "щ", "sh": "ш", "ch": "ч", "zh": "ж",
    "ya": "я", "yo": "ё", "yu": "ю", "ts": "ц", "tc": "ц",
    "kh": "х", "ye": "е", "e'": "э", "y'": "ы", "''": "ъ",
}
CONSONANTS = "бвгджзклмнпрстфхцчшщ"
STOPS = {"SPACE": " ", "PERIOD": ".", "COMMA": ",", "COLON": ";",
         "SHIFT K_COLON": ":", "SHIFT K_SLASH": "?", "SHIFT K_1": "!",
         "SHIFT K_0": ")", "RBRKT": "]", "SHIFT K_QUOTE": '"', "HYPHEN": "-"}
# Keys here are the phonetic Cyrillic previews before a word is committed.
CORRECTIONS = {
    "женшини": "женщины", "женшина": "женщина", "женскы": "женский", "русскы": "русский",
    "калкулятор": "калькулятор", "компютер": "компьютер", "болшой": "большой",
    "семя": "семья", "семжа": "семя", "обявление": "объявление", "ето": "это",
    "щасте": "счастье", "пажалуста": "пожалуйста", "пришол": "пришёл", "красивий": "красивый",
    "она пришол": "она пришла", "она пришёл": "она пришла", "она работал": "она работала",
    "они пришол": "они пришли", "красивый девушка": "красивая девушка",
}

def vk(char):
    if char == "'":
        return "[K_QUOTE]"
    modifier = "SHIFT " if char.isupper() else ""
    return f"[{modifier}K_{char.upper()}]"

def codepoints(text):
    return " ".join(f"U+{ord(c):04X}" for c in text)

def preview(latin):
    out = ""
    while latin:
        token = next((s for s in sorted(DIGRAPHS, key=len, reverse=True)
                      if latin.lower().startswith(s)), latin[0].lower())
        char = DIGRAPHS.get(token) or LETTERS[token]
        if token == "y" and out and out[-1].lower() in CONSONANTS:
            char = "ы"
        out += char.upper() if latin[0].isupper() else char
        latin = latin[len(token):]
    return out

def marker(prefix):
    return "dk(" + prefix.replace("'", "quote") + ")"

def forms(token):
    return itertools.product(*[(c, c.upper()) if c.isalpha() else (c,) for c in token])

def rules():
    prefixes = {s[:n] for s in DIGRAPHS for n in range(1, len(s))}
    stop_keys = ["[" + (k if " " in k else "K_" + k) + "]" for k in STOPS]
    rows = [
        "store(&NAME) 'Tolk'", "store(&VERSION) '15.0'", "store(&KEYBOARDVERSION) '1.5'",
        "store(&KMW_EMBEDCSS) 'tolk.css'", "store(&TARGETS) 'any'", "store(&LAYOUTFILE) 'latru.keyman-touch-layout'",
        "store(&CASEDKEYS) " + " ".join(vk(c) for c in LETTERS if c.isalpha()),
        "store(pending) " + " ".join(marker(x) for x in sorted(prefixes)),
        "store(stops) " + " ".join(stop_keys), "store(punctuation) " + codepoints("".join(STOPS.values())),
        "store(keys) " + " ".join(vk(c) for c in list(LETTERS) + list("ABCDEFGHIJKLMNOPQRSTUVWXYZ")) + " outs(stops)",
        "store(cons) " + codepoints(CONSONANTS + CONSONANTS.upper()),
        "store(boundary) " + codepoints(' \t\n\r.,!?;:()[]{}«»“”—-/|"'),
        "begin Unicode > use(sequence)", "", "group(sequence) using keys",
    ]
    # A deadkey records only the currently unfinished token, without putting a
    # marker in the document. Distinguish e.g. c+h from ts+h even though c and ts both show ц.
    transitions = set()
    for token in prefixes.union(DIGRAPHS):
        if len(token) < 2:
            continue
        for chars in forms(token):
            word = "".join(chars)
            before = preview(word[:-1])
            after = preview(word)
            for old in {before, before.replace("й", "ы").replace("Й", "Ы")}:
                suffix = " " + marker(token) if token in prefixes else ""
                transitions.add(f"{codepoints(old)} {marker(token[:-1])} + {vk(word[-1])} > {codepoints(after)}{suffix}")
    rows += sorted(transitions)
    rows += [
        "any(pending) + any(keys) > use(letter)",
        "any(pending) + [K_BKSP] > use(erase)",
        "+ any(stops) > use(letter)",
        "+ [RALT SHIFT K_B] > U+042C", "+ [RALT SHIFT K_T] > U+042A",
        "nomatch > use(letter)", "", "group(erase)",
        "notany(pending) > nul",
        "", "group(letter) using keys",
        "any(cons) + [K_Y] > context U+044B dk(y)",
        "any(cons) + [SHIFT K_Y] > context U+042B dk(y)",
    ]
    for char in list(LETTERS) + list("ABCDEFGHIJKLMNOPQRSTUVWXYZ"):
        suffix = " " + marker(char.lower()) if char.lower() in prefixes else ""
        rows.append(f"+ {vk(char)} > {codepoints(preview(char))}{suffix}")
    rows += ["+ any(stops) > use(correct)", "", "group(correct)"]
    for raw, corrected in CORRECTIONS.items():
        for pattern, replacement in dict.fromkeys([
            (raw, corrected), (raw.capitalize(), corrected.capitalize()), (raw.upper(), corrected.upper())
        ]):
            rows += [f"nul '{pattern}' > '{replacement}'",
                     f"any(boundary) '{pattern}' > context(1) '{replacement}'"]
    rows += ["match > use(separator)", "nomatch > use(separator)", "",
             "group(separator) using keys", "+ any(stops) > index(punctuation,1)"]
    return "\n".join(rows) + "\n"

def key(key_id, text, **options):
    return dict(id=key_id, text=text, **options)

def layer(name, lines):
    return dict(id=name, row=[dict(id=i, key=row) for i, row in enumerate(lines, 1)])

def touch():
    layers = []
    menu = key("K_LOPT", "*Menu*", sp="1")
    delete = key("K_BKSP", "*BkSp*", sp="1", width="130")
    enter = key("K_ENTER", "*Enter*", sp="1", width="135")
    space = key("K_SPACE", "", width="375")
    alternatives = {"e": "ёэ", "s": "шщ", "c": "ч", "y": "йыяю", "b": "ьъ"}
    for latin, upper in itertools.product((False, True), repeat=2):
        base = "latin" if latin else "default"
        shifted = "latinshift" if latin else "shift"
        name = shifted if upper else base
        lines = []
        for letters in ("qwertyuiop", "asdfghjkl", "zxcvbnm"):
            row = []
            for char in letters:
                label = char.upper() if upper else char
                button = key(f"U_{ord(label):04X}" if latin else "K_" + char.upper(), label)
                if upper:
                    button.update(nextlayer=base)
                if not latin and char in alternatives:
                    chars = alternatives[char].upper() if upper else alternatives[char]
                    button["sk"] = [key(f"U_{ord(c):04X}", c) for c in chars]
                row.append(button)
            lines.append(row)
        lines[1].append(key("U_0027", "'") if latin else key("K_QUOTE", "ь", layer="default"))
        lines[2].insert(0, key("K_SHIFT", "*Shift*", sp="1", width="130", nextlayer=base if upper else shifted))
        lines[2].append(delete)
        switch = key("T_LANGUAGE", "РУ" if latin else "ABC", width="105", sp="1",
                     nextlayer="default" if latin else "latin")
        lines.append([key("K_NUMLOCK", "123", sp="1", nextlayer="latinnumeric" if latin else "numeric"),
                      menu, switch, key("K_COMMA", ",", layer="default"), space,
                      key("K_PERIOD", ".", layer="default"), enter])
        layers.append(layer(name, lines))
    # Use real Keyman keycodes on the symbol layer, so punctuation also commits corrections.
    digits = [key("K_" + c, c, layer="default") for c in "1234567890"]
    symbols = [key("K_" + k.split()[-1].removeprefix("K_"), c,
                   layer="shift" if k.startswith("SHIFT ") else "default")
               for k, c in STOPS.items() if c != " "]
    extra = [key(f"U_{ord(c):04X}", c) for c in "@#%&*+=/("]
    layers.append(layer("numeric", [digits, symbols, extra + [delete],
                        [key("K_LOWER", "ABC", sp="1", nextlayer="default"), menu, space, enter]]))
    layers.append(layer("latinnumeric", [digits, symbols, extra + [delete],
                        [key("K_LOWER", "ABC", sp="1", nextlayer="latin"), menu, space, enter]]))
    return {"phone": {"layer": layers}, "tablet": {"layer": layers}}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--kmc", default="kmc")
    compiler = parser.parse_args().kmc
    BUILD.mkdir(parents=True, exist_ok=True)
    RELEASE.mkdir(exist_ok=True)
    (BUILD / "latru.kmn").write_text(rules(), encoding="utf-8")
    (BUILD / "latru.keyman-touch-layout").write_text(json.dumps(touch(), ensure_ascii=False), encoding="utf-8")
    for name in ("latru.kps", "welcome.htm"):
        shutil.copy(Path(__file__).with_name(name), BUILD / name)
    font_css = (ROOT / "site/fonts.css").read_text(encoding="utf-8")
    embedded_css = font_css
    for name in ("google-sans-latin.woff2", "google-sans-cyrillic.woff2"):
        font = ROOT / "site" / name
        shutil.copy(font, BUILD / name)
        data_url = "data:font/woff2;base64," + b64encode(font.read_bytes()).decode("ascii")
        embedded_css = embedded_css.replace(f"url({name})", f"url({data_url})")
    (BUILD / "fonts.css").write_text(font_css, encoding="utf-8")
    shutil.copy(ROOT / "site/google-sans-OFL.txt", BUILD / "google-sans-OFL.txt")
    keyboard_css = Path(__file__).with_name("tolk.css").read_text(encoding="utf-8")
    (BUILD / "tolk.css").write_text(embedded_css + "\n" + keyboard_css, encoding="utf-8")
    for source in ("latru.kmn", "latru.kps"):
        subprocess.run([compiler, "build", "--no-error-reporting", source], cwd=BUILD, check=True)
    shutil.copyfile(BUILD / "latru.kmp", RELEASE / "Tolk.kmp")

if __name__ == "__main__":
    main()
