"use strict";

const input = document.querySelector("#latin");
const output = document.querySelector("#cyrillic");
const copy = document.querySelector("#copy");
const status = document.querySelector("#copy-state");
const examples = [...document.querySelectorAll("[data-example]")];
const { letters, digraphs, consonants, corrections } = window.tolkRules;
const tokens = Object.keys(digraphs).sort((a, b) => b.length - a.length);
const wordPattern = /[a-zA-Z']+/g;

function transliterate(word) {
  let result = "";
  const lower = word.toLowerCase();
  for (let index = 0; index < word.length;) {
    const token = tokens.find(item => lower.startsWith(item, index)) ?? lower[index];
    let letter = digraphs[token] ?? letters[token];
    const last = result.at(-1)?.toLowerCase();
    if (token === "y" && last && consonants.includes(last)) letter = "ы";
    result += word[index] === word[index].toUpperCase() ? letter.toUpperCase() : letter;
    index += token.length;
  }
  return result;
}

function matchCase(source, target) {
  if (source === source.toUpperCase()) return target.toUpperCase();
  if (source[0] === source[0].toUpperCase()) return target[0].toUpperCase() + target.slice(1);
  return target;
}

function convert(text) {
  let result = text.replace(wordPattern, transliterate);
  for (const [pattern, corrected] of Object.entries(corrections)) {
    const match = new RegExp("(^|[^\\p{L}\\p{N}_])(" + pattern + ")(?=$|[^\\p{L}\\p{N}_])", "giu");
    result = result.replace(match, (_, boundary, word) => boundary + matchCase(word, corrected));
  }
  return result;
}

const consolePanel = document.querySelector(".console");
const clear = document.querySelector("#clear");
const copyText = copy.querySelector("span");
const copyIcon = copy.querySelector("use");
const keyboard = document.querySelector("#keyboard");
const keysToggle = document.querySelector("#keys-toggle");
const reducedMotion = matchMedia("(prefers-reduced-motion: reduce)");
const keyByLetter = new Map();
const keyByAction = new Map();
let pressedKey;
let keyTimer;
let sampleTimer;
let playingSample = "";

function flashKey(key) {
  clearTimeout(keyTimer);
  pressedKey?.removeAttribute("data-pressed");
  pressedKey = key;
  if (key && !reducedMotion.matches) {
    key.setAttribute("data-pressed", "");
    keyTimer = setTimeout(() => key.removeAttribute("data-pressed"), 145);
  }
}

function setCopyState(copied = false, message = "Matn brauzeringizda o‘giriladi.") {
  copy.toggleAttribute("data-copied", copied);
  copyText.textContent = copied ? "Nusxalandi" : "Nusxalash";
  copyIcon.setAttribute("href", copied ? "icons.svg#check" : "icons.svg#copy");
  if (status.textContent !== message) status.textContent = message;
}

function update() {
  output.value = convert(input.value);
  copy.disabled = !output.value;
  clear.disabled = !input.value && !playingSample;
  setCopyState();
  const phrase = playingSample || input.value;
  examples.forEach(button => button.setAttribute("aria-pressed", String(button.dataset.example === phrase)));
}

function writeSample(text) {
  input.value = text;
  input.setSelectionRange(text.length, text.length);
  update();
}

function stopSample({ finish = true } = {}) {
  if (!playingSample) return;
  clearTimeout(sampleTimer);
  const phrase = playingSample;
  playingSample = "";
  consolePanel.removeAttribute("data-playing");
  if (finish) writeSample(phrase);
}

function playSample(phrase) {
  stopSample({ finish: false });
  if (reducedMotion.matches) {
    writeSample(phrase);
    return;
  }

  playingSample = phrase;
  consolePanel.setAttribute("data-playing", "");
  writeSample("");
  let length = 0;
  function typeNext() {
    const letter = phrase[length++];
    flashKey(letter === " " ? keyByAction.get("space") : keyByLetter.get(letter.toLowerCase()));
    if (length === phrase.length) {
      stopSample();
    } else {
      writeSample(phrase.slice(0, length));
      sampleTimer = setTimeout(typeNext, letter === " " ? 80 : 48);
    }
  }
  sampleTimer = setTimeout(typeNext, 100);
}

examples.forEach(button => button.addEventListener("click", () => playSample(button.dataset.example)));
input.addEventListener("focus", () => {
  if (!playingSample) return;
  stopSample({ finish: false });
  update();
});
input.addEventListener("input", event => {
  stopSample({ finish: false });
  if (event.inputType === "deleteContentBackward") flashKey(keyByAction.get("delete"));
  if (event.inputType === "insertText" && event.data) {
    flashKey(event.data === " " ? keyByAction.get("space") : keyByLetter.get(event.data.toLowerCase()));
  }
  update();
});
reducedMotion.addEventListener("change", () => {
  if (reducedMotion.matches) stopSample();
});
clear.addEventListener("click", () => {
  stopSample({ finish: false });
  writeSample("");
  input.focus({ preventScroll: true });
});
copy.addEventListener("click", async () => {
  stopSample();
  const value = output.value;
  try {
    await navigator.clipboard.writeText(value);
    if (value === output.value) setCopyState(true, "Kirillcha matn nusxalandi.");
  } catch {
    output.focus();
    output.select();
    setCopyState(false, "Matn belgilandi. Uni nusxalashingiz mumkin.");
  }
});

const devices = [...document.querySelectorAll("[data-device]")];
const panels = [...document.querySelectorAll("[data-panel]")];
function selectDevice(device) {
  devices.forEach(button => button.setAttribute("aria-pressed", String(button.dataset.device === device)));
  panels.forEach(panel => { panel.hidden = panel.dataset.panel !== device; });
}

const platform = (navigator.userAgentData?.platform || navigator.platform || "").toLowerCase();
const ua = navigator.userAgent;
let suggested = "windows";
if (/Android/i.test(ua)) suggested = "android";
else if (/iPhone|iPad|iPod/i.test(ua) || (platform.includes("mac") && navigator.maxTouchPoints > 1)) suggested = "iphone";
else if (platform.includes("mac")) suggested = "mac";
devices.forEach(button => button.addEventListener("click", () => selectDevice(button.dataset.device)));
selectDevice(suggested);

function showKeys(visible) {
  keyboard.hidden = !visible;
  keysToggle.setAttribute("aria-expanded", String(visible));
}
keysToggle.addEventListener("click", () => showKeys(keyboard.hidden));
showKeys(!matchMedia("(max-width: 760px)").matches);

function makeKey(label) {
  const key = document.createElement("button");
  key.type = "button";
  key.className = "key";
  key.setAttribute("aria-label", label);
  return key;
}

function makeLetterKey(letter, hintText, label) {
  const key = makeKey(letter + " → " + hintText);
  key.dataset.letter = letter;
  const hint = document.createElement("small");
  hint.textContent = hintText;
  key.append(label, hint);
  return key;
}

const keypad = keyboard.querySelector(".keypad");
for (const row of ["qwertyuiop", "asdfghjkl", "zxcvbnm'"]) {
  const group = document.createElement("div");
  group.className = "key-row";
  for (const letter of row) {
    const key = makeLetterKey(letter, letters[letter], letter.toUpperCase());
    keyByLetter.set(letter, key);
    group.append(key);
  }
  keypad.append(group);
}

const shortcutKeys = keyboard.querySelector(".shortcut-keys");
for (const token of ["sh", "ch", "yo", "shch", "y'", "''"]) {
  shortcutKeys.append(makeLetterKey(token, digraphs[token], token));
}

const editingRow = document.createElement("div");
editingRow.className = "key-row";
for (const [action, label] of [["space", "Bo‘sh joy"], ["delete", "O‘chirish"]]) {
  const key = makeKey(label);
  key.classList.add("editing-key");
  key.dataset.action = action;
  if (action === "delete") {
    key.innerHTML = '<svg class="icon" aria-hidden="true"><use href="icons.svg#backspace"/></svg>';
  } else {
    key.textContent = label;
  }
  keyByAction.set(action, key);
  editingRow.append(key);
}
keypad.append(editingRow);

keyboard.addEventListener("click", event => {
  const key = event.target.closest("button");
  if (!key) return;
  stopSample();
  let start = input.selectionStart;
  const end = input.selectionEnd;
  let insertion = key.dataset.letter ?? " ";
  if (key.dataset.action === "delete") {
    if (start === end && start > 0) {
      const previous = Array.from(input.value.slice(0, start)).pop();
      start -= previous.length;
    }
    insertion = "";
  }
  if (input.value.length - (end - start) + insertion.length > input.maxLength) return;
  input.setRangeText(insertion, start, end, "end");
  flashKey(key);
  update();
});

writeSample(input.value);
if (!reducedMotion.matches && !input.matches(":focus") && input.value === examples[0].dataset.example) {
  playSample(input.value);
}
