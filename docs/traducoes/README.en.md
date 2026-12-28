# How to translate Ratatouille

🇧🇷 [Leia em português](README.md)

You don't need to know how to code: translating means copying one file and changing the text in quotes.
The mod currently has **Portuguese** (`pt`) and **English** (`en`). Fixing a sentence in either one helps too.

Item and dish names are **not** translated here: they come from the game itself.

## 1. Create the language file

Copy [`en.lua`](../../mod/scripts/ratatouille_idiomas/en.lua), in the same folder, and name it after the language code:

| Language | Code | | Language | Code |
|---|---|---|---|---|
| Spanish | `es` | | Polish | `pl` |
| Spanish (Latin America) | `mex` | | Russian | `ru` |
| French | `fr` | | Turkish | `tr` |
| German | `de` | | Korean | `ko` |
| Italian | `it` | | Simplified / Traditional Chinese | `zh` / `zht` |

These are the game's own codes. Use them exactly, so the **Automatic** language works. Save the file as **UTF-8**.

## 2. Translate the text in quotes

```lua
coz_colhendo = "Collecting {prato}...",     -- before
coz_colhendo = "Recogiendo {prato}...",     -- after
```

- **Don't change what is left of the `=`**: the mod looks texts up by that name.
- **Keep the words in curly braces as they are**, even though they are in Portuguese: `{prato}` becomes the dish name. You can move them around in the sentence.
- **Keep the quotes and the final comma.** To use quotes inside the text, write `\"`.

| In braces | Becomes |
|---|---|
| `{n}`, `{i}`, `{total}` | numbers |
| `{prato}`, `{pratos}` | the name of one or more dishes |
| `{lugar}`, `{lugares}` | "Ice Box 2", or several of them with amounts |
| `{estado}` | the dish's status in the queue |
| `{dias}`, `{pct}` | days on the drying rack, percentage |

**Singular and plural.** `um` (one) is used for 1 and `outros` (others) for everything else:

```lua
qtd_varal = { um = "1 hook", outros = "{n} hooks" },
```

If your language makes no difference, use a single text: `qtd_varal = "{n} hooks"`. If it has more than two forms, like Russian and Polish,
prefer a sentence that works for any number, like "Hooks: {n}".

**Length.** Tabs, buttons and seals have little room. Text that doesn't fit ends in "...". Prefer a short, clear word over a literal translation.

**Tone.** Simple and direct, talking to the player. Use the game's own translation for words like ice box, crock pot and drying rack.

## 3. Teach the mod to recognise the language

At the top of the file, write the name of one or two items **exactly as the game writes them** in your language:

```lua
reconhecer = { CARROT = "Zanahoria" },
```

Pick words that are **not the same in another language on the list**. "Carne", for example, is meat in both Portuguese and Spanish, and the mod
could pick the wrong one.

## 4. Add the language to the list

1. In [`lista.lua`](../../mod/scripts/ratatouille_idiomas/lista.lua), add the code:

   ```lua
   return { "pt", "en", "es" }
   ```
2. In [`mod/modinfo.lua`](../../mod/modinfo.lua), in the `idioma` option, add a line **in the same order** as the list:

   ```lua
   { description = "Español",   data = "es" },
   ```
3. *(Optional)* At the top of the same `modinfo.lua`, copy the `en = { ... }` table inside `TEXTOS` to your code and translate it. These are the
   texts of the configuration screen. Without it, that screen is in English.

## 5. Check it

**In the game.** Copy the `mod/` folder to `Don't Starve Together/mods/` under the name `Ratatouille`, enable it and pick the language in the mod's configuration.

**Without opening the game** (it must be installed, along with Python 3.10+ and [uv](https://docs.astral.sh/uv/)):

```bash
# reports missing or extra texts, changed {values} and overlapping text
uv run --no-project --with lupa python testes/rodar.py teste_mod.lua teste_tela.lua

# saves an image of each page to the "previas" folder
uv run --no-project --with lupa --with numpy --with pillow python testes/ver_tela.py previas pergaminho --idioma es
```

- `FALHA` (failure) must be fixed.
- `cortado: ...` (cut) is not a failure, but shows text that didn't fit. Try to shorten it.
- Food names show up in English in the previews. That is expected.
- The previews can't draw non-Latin alphabets. For those, check in the game.

## 6. Send it

Open a **pull request** with the changed files. Don't use git? Open an [issue](../../../../issues/new/choose), say which language it is and attach
your `.lua` file (if GitHub refuses it, zip it). It doesn't have to be complete: just say what is missing. In the game, missing texts show in English,
but the test reports them.

## Common questions

**What if my language doesn't use the Latin alphabet?** The title fonts cover the Latin-alphabet languages in the table. For the others, the mod asks the game to
use its own letters, but this hasn't been checked with a real translation yet. If it looks wrong, there is the option **Title font: From game**.

**Does the Grimoire search ignore accents?** Yes, the common ones (á, ç, ñ, ü...). Others, like `ł` and `ş`, have to be typed.

**I see a text in square brackets, like `[aba_capa]`.** The mod couldn't find that text in any language. It's a bug: please open an issue.
