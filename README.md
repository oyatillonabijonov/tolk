# Tolk

Tolk lotin tugmalaridan ruscha yozishga yordam beradi. Masalan, `Dobroe utro` → `Доброе утро`.

## O‘rnatish uchun tayyor fayllar

| Tizim | Fayl | O‘rnatish |
| --- | --- | --- |
| Windows | [Tolk-Windows.exe](https://github.com/oyatillonabijonov/tolk/releases/download/v1.6/Tolk-Windows.exe) | O‘rnatuvchini oching. U Keyman va Tolk’ni birga o‘rnatadi. Windows klaviatura menyusidan Tolk’ni tanlang. |
| macOS 13 va keyingi versiyalar | [Tolk-macOS-1.6.zip](https://github.com/oyatillonabijonov/tolk/releases/download/v1.6/Tolk-macOS-1.6.zip) | Arxivni oching va **Tolk Setup** ilovasini oching. **Tolk’ni o‘rnatish** va **Tolk’ni yoqish** tugmalarini bosing. Intel va Apple Silicon uchun Xcode talab qilinmaydi. |
| iPhone | [Tolk.kmp](https://github.com/oyatillonabijonov/tolk/releases/download/v1.6/Tolk.kmp) | Faylni **Files** ga saqlang. Keyman ilovasida **… → Settings → Install From File** orqali tanlang. Boshqa ilovalarda ishlatish uchun **System Keyboard Settings** orqali Keyman’ni yoqing. |
| Android | [Tolk.kmp](https://github.com/oyatillonabijonov/tolk/releases/download/v1.6/Tolk.kmp) | Faylni telefonga saqlang. Keyman sozlamalaridagi **Install Keyboard or Dictionary** menyusidan mahalliy faylni tanlang. **Enable Keyman as system-wide keyboard** orqali yoqing. |

Telefoningizga Keyman’ni rasmiy do‘kondan o‘rnating. Batafsil ko‘rsatmalar va yuklash sahifalari shu yerda. [iPhone](https://keyman.com/iphone/) · [Android](https://keyman.com/android/) · [iOS sozlamalari](https://help.keyman.com/products/iphone-and-ipad/current-version/basic/config/) · [Android sozlamalari](https://help.keyman.com/products/android/current-version/basic/config/)

Windows va telefonlarda harflar, tanlangan so‘zlar va ayrim iboralar paket ichidagi qoidalar bilan oflayn o‘giriladi. Masalan, `ona prishol` → `она пришла`. Mac versiyasi tizimning ruscha lug‘ati va grammatik tahlilidan ham foydalanadi. O‘ng Shift’ni ikki marta bosish Mac versiyasida ishlaydi. Tolk ichida **ABC** lotincha, **РУ** ruscha yozishni yoqadi. Globus tugmasi tizimdagi boshqa klaviaturalarga o‘tkazadi.

Mahalliy tarqatma uchun Windows EXE’si noshir sertifikati bilan imzolanmagan. Mac ilovasi mahalliy imzo bilan yig‘ilgan va Apple notarizatsiyasidan o‘tmagan.

## Yuklash sahifasi

`python3 scripts/build-site.py` buyrug‘i sayt va tayyor yuklamalarni `.build/site/` jildiga joylaydi. Shu jildni statik hostingga joylash mumkin. Sahifa qurilmani oldindan tanlaydi, tanlovni qo‘lda almashtirishga ruxsat beradi va transliteratsiya namunasini brauzerda ishlatadi.

Mahalliy ko‘rish uchun `python3 -m http.server 8765 --bind 127.0.0.1 --directory .build/site` buyrug‘idan foydalaning.

Windows o‘rnatuvchisi 107 MiB. Hosting bunday hajmdagi faylni qabul qilmasa, EXE’ni fayl hostingiga yuklab, saytni `python3 scripts/build-site.py --windows-url HTTPS_MANZIL` bilan yig‘ing.

Mac ommaviy tarqatmasi uchun `LAT_RU_MAC_SIGNING_IDENTITY` ga Developer ID Application imzosini bering va tayyor arxivni Apple notary xizmatidan o‘tkazing. Windows ommaviy tarqatmasi uchun tayyor EXE’ga Authenticode imzosi qo‘ying. [Apple tarqatish qo‘llanmasi](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution)

### Paketlarni qayta yig‘ish

Mac arxivi `./scripts/build-mac-release.sh` buyrug‘i bilan yig‘iladi. Telefon va Windows paketlarini qayta yig‘ish uchun Python 3.9+, Node.js va Keyman kompilyatori kerak.

```sh
npm install --prefix .build/keyman-toolchain --ignore-scripts @keymanapp/kmc@18.0.255
KMC="$PWD/.build/keyman-toolchain/node_modules/.bin/kmc" ./scripts/build-windows-release.sh
```

Faqat `.kmp` kerak bo‘lsa, `python3 portable/build.py --kmc "$PWD/.build/keyman-toolchain/node_modules/.bin/kmc"` yetarli. Natijalar `release/` jildiga tushadi.

## Build and install the native macOS input source

Requires macOS 13 or later and the Xcode Command Line Tools with Swift 5.9 or later.

```sh
./scripts/install.sh
```

1. Open **System Settings → Keyboard**. Under **Text Input**, click **Edit** beside **Input Sources**.
2. Click **+**, choose **Russian → Tolk**, and click **Add**. Select **Tolk** in the menu bar Input menu.

If Tolk is missing from the list after installation, log out and back in to refresh the macOS input source catalog.

## Switch languages

Tap the **right Shift** key twice quickly to switch to Tolk. Tap it twice again to restore your previous input source. Regular Shift chords still work.

After enabling the keyboard in Tolk Setup, look for **O‘ng Shift × 2** and click **Ruxsat so‘rash** if the shortcut needs permission. In **System Settings → Privacy & Security → Input Monitoring**, enable Tolk. For upgrades from LatRu, the installed bundle can still be named `LatRu.app` under `~/Library/Input Methods/`. The agent looks at Shift events and whether another key or mouse button interrupted the gesture. It does not read typed characters or save events.

## Type

The current word appears inline and underlined. Space and punctuation commit the corrected word with the separator. Return commits the word and performs the app’s usual action, such as inserting a newline. Backspace edits the Latin keystrokes, and Esc commits the original Latin spelling. Command, Control, and Option shortcuts retain their usual behavior.

For example, `Privet!` becomes `Привет!`, `xorosho` becomes `хорошо`, and `semya` defaults to `семья`. Type `semja` for `семя`, or use an apostrophe for an explicit `ь` and two for `ъ`.

In text fields that expose the surrounding word to macOS input methods, Tolk uses Apple's on-device Russian word tagger and spelling dictionary for nearby gender and number agreement. For example, `ona prishol` becomes `она пришла`, and `krasiviy devushka` becomes `красивая девушка` when the noun is committed. The checks cover nearby subjects, past-tense verbs, and modifiers of common nouns. A standalone `ya` leaves the writer's gender open.

### Ruscha harflarni yozish

`j` yoki `zh` har ikkisi ham `ж` beradi. Masalan, `jena` → `жена`, `jurnal` → `журнал`. Probel yoki tinish belgisi bilan tasdiqlanganda `jenshini` → `женщины`, `jensky` → `женский` bo‘ladi.

| Harf | Tugmalar | Harf | Tugmalar | Harf | Tugmalar |
| --- | --- | --- | --- | --- | --- |
| а | a | к | k | х | x, h, kh |
| б | b | л | l | ц | ts, tc, c |
| в | v, w | м | m | ч | ch |
| г | g | н | n | ш | sh |
| д | d | о | o | щ | shch, sch |
| е | e, ye | п | p | ъ | `''` |
| ё | yo | р | r | ы | `y'` |
| ж | j, zh | с | s | ь | `'` |
| з | z | т | t | э | `e'` |
| и | i | у | u | ю | yu |
| й | y | ф | f | я | ya |

Undoshdan keyin `y` odatda `ы` beradi. Istalgan harfni yoki ismni lug‘at tuzatishisiz tasdiqlash uchun kerakli tugmalarni bosib, **→** ni bosing. Bu amal probel qo‘shmaydi. Masalan, `s` **→** `h` **→** yozilsa, `сх` chiqadi. Faol yozuvni katta harflarda tasdiqlash uchun **Shift+→** ni bosing. Bu usul bilan `Ъ` va `Ь` ham yoziladi.

## Test

```sh
swift test
```

The integration test uses the local macOS Russian spelling service. If a development sandbox blocks that service, run the tests from a regular Terminal session.

O‘rnatilgan klaviaturani tekshirish uchun Tolk’ni **Input Sources** ro‘yxatiga qo‘shib, Terminalda quyidagini ishga tushiring.

```sh
swift scripts/test-installed.swift
```

Sinov o‘zining macOS matn oynasida `jenshini`, `jensky`, rod moslashuvi va barcha 33 harfning katta-kichik shakllarini yozib tekshiradi. Tugagach, avvalgi klaviaturani qayta tanlaydi.


## Deploy the website

Use a Coolify application connected through a GitHub App. Select the `main` branch, the Dockerfile build pack, and port `80`. The Docker build stages the website and links downloads to the matching GitHub Release. Attach the three release files when publishing a new version.

Tolk source code is distributed under the [MIT license](LICENSE). Google Sans, Phosphor Icons, and the bundled Keyman installer have their own licenses.
