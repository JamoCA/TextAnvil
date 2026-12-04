# TextAnvil

TextAnvil changes the case and shape of text where it already sits. Select text in any Windows program, press a hotkey or Ctrl+Right-click, pick a transform from a two-column menu at the cursor, and the selection is replaced. If nothing is selected, it transforms the clipboard instead. Pin the menu and it stays open as a palette that acts on whatever you select next. The same program is a command-line tool with plain or JSON output, so a ColdFusion app or a PowerShell script gets the same answer without a network call.

I wrote it because I kept fixing song titles typed in ALL CAPS inside Mp3Tag, and the tool I had been using for that posted the text to a remote API and pasted the answer back. Six steps for one title case. Everything here runs on your own machine, and there is nothing to sign up for or install.

Written in AutoHotkey v2. MIT License. Third-party notices are in `THIRD-PARTY.md`. The project page with screenshots is at https://www.mycfml.com/textanvil/ and the source and releases live at https://github.com/JamoCA/TextAnvil/.

## Download

Grab `TextAnvil-<version>.zip` from the releases page. It contains:

| File | Purpose |
|---|---|
| `TextAnvil.exe` | The tray utility. Run it with no arguments. |
| `textanvil-cli.exe` | The command-line tool. Same program, built to behave like a console app. |
| `TextAnvil.default.ini` | The settings the utility starts from. |
| `source\` | The AutoHotkey source, data, tests, and build scripts. |

Unzip anywhere and run. Nothing is written to the registry. The utility creates `TextAnvil.ini` next to itself the first time it runs.

### About the SmartScreen prompt

The executables are not signed, so Windows SmartScreen or Defender may warn about an unknown publisher the first time you run them. A signing certificate costs more than this project is worth to me. If you would rather not run an unsigned binary, install [AutoHotkey v2](https://www.autohotkey.com/) and run `source\TextAnvil.ahk` directly. It is the same code, and you can read all of it.

## The tray utility

Start `TextAnvil.exe`. An anvil appears in the system tray.

### Two ways to open the menu

- **Ctrl+Shift+E** opens the floating menu at the text caret (or at the mouse when there is no caret).
- **Ctrl+Right-click** opens it at the mouse. This is for programs that give you no right-click menu on selected text.

Both are configurable from the Settings window (right-click the tray icon) or in `TextAnvil.ini`.

### What gets transformed

1. Select some text first, and the selection is replaced in place. Your clipboard is put back the way it was afterward.
2. Select nothing, and the text on your clipboard is transformed and left on the clipboard. Nothing is pasted.
3. If nothing is selected and the clipboard holds no text (an image, say), a tooltip says so and nothing changes.

The menu's title bar tells you which mode you are in and how many characters are involved.

Terminals are the exception. In cmd, PowerShell, Windows Terminal, Warp, PuTTY, and friends, a selection is a read-only patch of screen, so nothing can replace it in place, and a terminal with nothing selected treats Ctrl+C as an interrupt. TextAnvil therefore never sends Ctrl+C to a terminal window (the `[Apps]` section of the ini lists them by window class and process name). The clipboard is the input there: copy the text first, open the menu, and the result is left on the clipboard for you to paste where you want it. The title bar reads `Clipboard (N chars) - terminal` and a tooltip reminds you to copy first. The one blind spot is a terminal embedded in another program, such as the VS Code panel or a JetBrains tool window. Those hosts show one window class for everything, so TextAnvil cannot tell the panel from the editor. Select something before opening the menu there, or add the host's process name to the `[Apps]` list and accept clipboard-only behavior everywhere in that program.

### Using the menu

The menu is four columns under a title bar: three columns of grouped items (the last is the list commands) and a Stats column on the right. Nearly every item has a letter or digit before it: press it and the transform is applied. The menu has only about 35 keys, so the list commands after the first few have none; click them or use the arrow keys and Enter. Up and Down move within a column, Left and Right jump across, Enter applies the highlighted item, and the mouse works too. Escape closes the menu with no change, and so does any other key, a click outside the menu, or switching to another window. While the menu is open, plain keystrokes never reach the text behind it. The footer, `p` with a checkbox and `Protect URLs and emails`, toggles protection for the current session (see below). The title bar carries the anvil icon, a pin, a `?` that opens the Help page, and a close box.

Hold Shift with any item (Shift+click or Shift+letter) and the result is typed into the target character by character instead of pasted. That is for fields that block Ctrl+V. `Type it out` (`j`) types whatever is on the clipboard, as-is: copy the text first, then open the menu in the field that refuses to paste. With text selected, the typed text replaces it; in pinned mode it works with nothing selected and types at the caret. Typing runs at a human pace, 50 to 150 milliseconds per character with an occasional longer pause, and Escape stops it. It pauses while you hold Ctrl, Shift, Alt, or Win, so a character never lands as a shortcut, and the menu refuses to open again until the typing is done. Line breaks are typed as spaces unless you change `LineBreaks` in the ini, because TextAnvil never presses Enter for you.

### The Stats column

The right-hand column fills in as the menu opens: Words, Characters, Without spaces, Lines, Sentences, Non-ASCII, Hidden whitespace, URLs, and Emails. `Copy stats` (`b`) puts those lines on the clipboard as `Label: value`. `More stats...` opens a window with the full set (bytes as UTF-8, paragraphs, unique words, reading time at 230 words per minute, average word and sentence length, the longest word, Flesch reading ease, numbers, HTML tags) and the list of every hidden whitespace character by code point, with buttons to copy the figures as text or as a two-column table for a spreadsheet. Neither changes your text.

Hidden whitespace is the point of the column. Text pasted from Excel, web pages, and chat often carries characters that look like a space but are not one, most often the no-break space (U+00A0), and `trim()` in ColdFusion and SQL leaves them alone, so `CA` plus a no-break space is not `CA`. When the selection holds anything outside the plain space, tab, line feed, and carriage return, the column opens with `! N unsafe whitespace` in the accent color, and `Fix hidden whitespace` (`f`) replaces the space-like characters with plain spaces and removes the zero-width and control characters. Selections above 200,000 characters show words, characters, and lines only.

Click the pin in the title bar, or press Ctrl+P, and the menu stays open as a palette. A pinned menu grabs no keys, so you can keep typing in your document; each click captures whatever is selected at that moment in the active window and transforms it. With nothing selected, a pinned click does nothing and says so: it never falls back to the clipboard, so a stray click cannot overwrite your clipboard with transformed leftovers. Drag the title bar to move it. Click the pin again, or the close box, to dismiss it.

Three color themes ship: `graphite` (the default, a neutral dark), `ember` (warm, for when you want the menu to stand out), and `phosphor` (green on near-black). Set `Theme=` under `[Appearance]` in the ini. There is no white theme, on purpose; a white panel popping up over a dark editor at night is a flashlight in the face.

The menu does not take keyboard focus. That is deliberate so it can work inside the Explorer rename box: press F2 on a file, select part of the name, run a transform, and the box should still be open for you to confirm with Enter or back out with Escape. TextAnvil never presses Enter for you. I have verified the paste-back against ordinary edit controls; the rename box is on the hand-check list below and I will update this paragraph once it has been through it.

### List commands

The `list` group treats the selection as a list with one item per line: sort, remove duplicates, remove empty lines, count, reverse, shuffle, number, and turn a list into a comma-separated line and back. Output keeps the input's line breaks (CRLF, LF, or CR) and a trailing line break if there was one. List commands are never protected: URLs and emails are compared and sorted as the text they are. From the command line they chain like any other type, for example `--type trimlines,dedupenocase,sortnocase`.

The menu has nowhere to type a value, so what `join`, `split`, `surround`, `surroundjoin`, and `hardwrap` use comes from the `[Lists]` section of the ini (see below). A value cannot start or end with a space, so write a space as `\s` (also `\t` tab, `\n` line break, `\\` backslash). `Delimiter=\s|\s` gives `a | b | c`, `Delimiter=\s` gives `a b c`, and `Delimiter=;` gives `a;b;c`. `split` uses the same delimiter without its surrounding spaces, so `, ` splits both `a,b` and `a, b`, and a delimiter of only spaces splits at every run of spaces. `WrapWith=(` with `WrapWithEnd=)` gives `(a)`. For a SQL list of strings, run `surroundjoin` with `WrapWith='`.

### Aligning text

The `align` group lines up the selected lines the way the VS Code "Alignment" extension does. `alignall` picks the operator most lines have (from `[Align] Chars`: `:=`, `::`, `===`, `==`, `=>`, `!=`, `<=`, `>=`, `+=`, `-=`, `*=`, `/=`, `->`, `=`, `:`), pads the text on its left so the operators share one column, puts one space after it, then repeats for the next operator on the lines that have one. `alignfirst` does only the first. Lines without that operator, and blank lines, are left alone. Columns count from the start of the line, indentation included (a selection that starts at the first character of its first line loses that line's indentation, so when the other lines are indented the first is treated as indented the same), and `:` and `::` stay against the text on their left (`NoSpaceBefore`). Add your own operators (a `|` or a `,`) to `Chars`; `SpaceBefore` and `SpaceAfter` set the spacing. Alignment assumes a fixed-width font and counts a tab as one character. Align commands, like the list commands, are never protected.

### Protection

Before any transform runs, URLs, email addresses, GUIDs, @handles, and #hashtags are set aside and put back untouched afterward. So `upper` on `email jane@example.org today` gives `EMAIL jane@example.org TODAY`. Protection is on by default; turn it off in the ini, in the menu, or with `--no-protect` on the command line.

### Tray menu

Right-click the tray icon for: Open menu now, Settings..., Reload (after a hand edit of the ini), About, Exit.

### Stopping and restarting

Only one tray instance runs at a time, and starting `TextAnvil.exe` again replaces the running one, so "restart" is just "run it again." To stop it without the tray, run `textanvil-cli --exit` (or `TextAnvil.exe --exit`). In Task Manager the process shows up under its file description, "TextAnvil text transformer", not under the file name. If you launch it as `TextAnvil.exe /child` (for a launcher script that manages its own tray presence) the icon is hidden on purpose, and `--exit` is the way to stop it.

If an older AutoHotkey script of yours already owns Ctrl+Shift+E, the script started most recently wins that hotkey. Retire the old one or change `Menu=` in the ini.

`TextAnvil.exe /ini C:\path\other.ini` starts the utility with a different settings file. It still replaces the running instance; there is one tray utility at a time. If something goes wrong inside the utility it writes a line to `%TEMP%\TextAnvil-errors.log` and shows a balloon instead of an error dialog.

### Settings

`TextAnvil.ini` sits next to the exe and is created from the built-in defaults on first run. The Settings window edits it: right-click the tray icon and choose Settings..., or click the `?` in the menu's title bar. Its pages are Hotkeys, Behavior, Menu and columns, Appearance, Type it out, Terminal apps, and Title case words, then Quick start, Help, and About. Apply validates the fields, rewrites only the keys it owns (your comments and any extra keys stay), and applies the result live, so a new hotkey or theme works at once. The Quick start page shows at startup until you uncheck its box. You can still edit the file by hand; choose Reload from the tray menu afterward.

```ini
[Hotkeys]
; AutoHotkey syntax: ^ Ctrl, + Shift, ! Alt, # Win. Leave Gesture blank to disable it.
Menu=^+e
Gesture=^RButton

[Behavior]
; Protect: shield URLs, emails, GUIDs, @handles, #hashtags
; ClipboardFallback: transform the clipboard when nothing is selected
; CopyWaitSeconds: how long to wait for Ctrl+C to produce text
; PasteDelayMs: pause after Ctrl+V before the clipboard is restored
; MenuAtCaret: the hotkey opens the menu at the caret instead of the mouse
; ShowQuickStart: show the quick start page at startup
Protect=1
ClipboardFallback=1
CopyWaitSeconds=0.3
PasteDelayMs=100
ShowTooltips=1
MenuAtCaret=1
ShowQuickStart=1

[TitleCase]
SmallWords=a an and as at but by en for from if in nor of on or per so the to v v. via vs vs. yet
AlwaysLower=feat. ft. 'n' n'
AlwaysUpper=dj mc tv bbc usa uk us ep lp ok r&b ac/dc dvd cd mtv nyc la
RomanNumerals=ii iii iv vi vii viii ix xi xii xiii xiv xv xvi xvii xviii xix xx

[Appearance]
; graphite, ember, or phosphor
Theme=graphite

[Apps]
; Terminal windows: no Ctrl+C is ever sent, the clipboard is the input and the output
ClipboardOnlyClasses=CASCADIA_HOSTING_WINDOW_CLASS ConsoleWindowClass PuTTY KiTTY VirtualConsoleClass mintty
ClipboardOnlyExes=WindowsTerminal.exe warp.exe wezterm-gui.exe alacritty.exe mintty.exe Tabby.exe Hyper.exe putty.exe kitty.exe MobaXterm.exe ConEmu64.exe ConEmu.exe Termius.exe

[Menu]
; Which groups go in which column: case, code, cleanup, special, list, align, output
Columns=case,code | cleanup,special,output | list,align
; Display order; anything not listed is appended within its group
Items=upper,lower,sentence,title,capitalize,toggle,camel,pascal,snake,kebab,constant,slug,keystring,ascii,asciipunct,striphtml,whitespace,spaces,fixspaces,lines,trimlines,pseudo,pseudo1,depseudo,zerowidth,stripzerowidth,sort,sortnocase,dedupe,blanks,countlines,sortdesc,sortnat,dedupenocase,dupesonly,countdupes,reverse,shuffle,numberlines,join,split,surround,surroundjoin,hardwrap,alignall,alignfirst,alignspaces,plain,typeout
; Items to leave out
Hide=

[Lists]
; Settings for the list commands. The ini trims spaces from a value, so write
; a space as \s (also \t for a tab, \n for a line break, \\ for a backslash).
; Delimiter: Join, Surround and join, and Split use it. Split matches it without
; its surrounding spaces, so ",\s" splits "a,b" and "a, b". Try \s|\s or \s.
Delimiter=,\s
; WrapWith and WrapWithEnd: what Surround puts around each line. An empty
; WrapWithEnd repeats WrapWith, so " gives "text"; use ( and ) for (text).
WrapWith="
WrapWithEnd=
; WrapWidth: Wrap lines at column width breaks longer lines at spaces
WrapWidth=72

[Align]
; Settings for the align commands. Chars: the operators to align on, space
; separated; the operator most lines have is used, ties go to the earliest here.
; Longer operators win over shorter ones that start at the same place.
Chars=:= :: === == => != <= >= += -= *= /= -> = :
; NoSpaceBefore: operators that stay against the text on their left (key: value)
NoSpaceBefore=: ::
; SpaceBefore and SpaceAfter: spaces around the aligned operator, 0 to 8
SpaceBefore=1
SpaceAfter=1

[TypeOut]
; Milliseconds per character, and one character in SlowEvery takes the slow range
MinMs=50
MaxMs=150
SlowEvery=3
SlowMinMs=150
SlowMaxMs=350
; space (never presses Enter), shiftenter, or enter
LineBreaks=space
```

`Items` is the display order. Anything you leave out still shows up, after the listed items in its group, so an upgrade with new items needs no ini edit; put the ids you never want in `Hide`. `Columns` decides which groups go left and right. Add a window class or process name to the `[Apps]` lists for any other program that should be treated as a terminal.

## Transforms

| Id | Menu label | Example |
|---|---|---|
| `upper` | UPPERCASE | `Hello, world` -> `HELLO, WORLD` |
| `lower` | lowercase | `Hello, WORLD` -> `hello, world` |
| `sentence` | Sentence case | `THIS IS it. really?` -> `This is it. Really?` |
| `title` | Title Case | `THE BEST OF ME (LIVE)` -> `The Best of Me (Live)` |
| `capitalize` | Capitalize Each Word | `don't stop-me now` -> `Don't Stop-Me Now` |
| `toggle` | tOGGLE cASE | `Hello World` -> `hELLO wORLD` |
| `camel` | camelCase | `Hello big World` -> `helloBigWorld` |
| `pascal` | PascalCase | `hello big world` -> `HelloBigWorld` |
| `snake` | snake_case | `XMLParser v2` -> `xml_parser_v2` |
| `kebab` | kebab-case | `Hello big World` -> `hello-big-world` |
| `constant` | CONSTANT_CASE | `hello big world` -> `HELLO_BIG_WORLD` |
| `slug` | URL slug | `Cafe del Mar!` (with an accent) -> `cafe-del-mar` |
| `keystring` | KeyString | `Hello, World's Cafe` -> `Hello_Worlds_Cafe` |
| `ascii` | Transliterate to ASCII (AnyAscii) | Greek, Cyrillic, CJK, accents, emoji -> readable ASCII |
| `asciipunct` | Straighten quotes and dashes | curly quotes, em dashes, ellipsis -> `'` `"` `-` `...` |
| `striphtml` | Strip HTML | `<p>Hi &amp; bye</p>` -> `Hi & bye` |
| `whitespace` | Collapse whitespace | runs of spaces, tabs, and line breaks -> one space (ASCII whitespace only) |
| `spaces` | Remove extra spaces | runs of two or more spaces or tabs -> one space, per line; line breaks kept (ASCII whitespace only) |
| `fixspaces` | Fix hidden whitespace | NBSP and the other Unicode spaces -> one plain space; zero-width characters, the BOM, and control characters removed; fullwidth zero -> `0`; runs are not collapsed |
| `lines` | Remove line breaks | line breaks -> spaces |
| `trimlines` | Trim each line | leading and trailing spaces and tabs removed per line |
| `pseudo` | Pseudolocalize | `Abc` -> look-alike accented letters |
| `pseudo1` | Pseudolocalize one letter per word | one random letter per word |
| `depseudo` | Remove pseudolocalization | the reverse of the two above |
| `zerowidth` | Insert zero-width spaces | a U+200B between every pair of letters or digits, in any script (pseudolocalized text included) |
| `stripzerowidth` | Remove zero-width characters | deletes U+200B, U+200C, U+200D, U+2060, U+FEFF; see Fix hidden whitespace for the full set |
| `sort` | Sort A-Z | capitals before lowercase (code point order); the sort is stable |
| `sortnocase` | Sort A-Z (ignore case) | case-insensitive, accent-aware (your Windows locale) |
| `dedupe` | Remove duplicates | keeps the first of each identical line; exact match, so `a` and `a ` differ |
| `blanks` | Remove empty lines | drops lines that are empty or only spaces and tabs |
| `countlines` | Count lines | the whole result is the number of lines |
| `sortdesc` | Sort Z-A (ignore case) | the reverse of Sort A-Z (ignore case) |
| `sortnat` | Natural sort | digit runs compare as numbers, as in Windows Explorer: `file2` before `file10` |
| `dedupenocase` | Remove duplicates (ignore case) | `Apple` and `apple` count as the same line; the first spelling is kept |
| `dupesonly` | Keep only duplicated lines | lines that occur more than once, each shown once |
| `countdupes` | Count each line (most first) | `3<TAB>apple` per distinct line, most frequent first; pastes into a spreadsheet as two columns |
| `reverse` | Reverse line order | last line first |
| `shuffle` | Shuffle lines | random order; `--seed` makes it repeatable |
| `numberlines` | Number the lines | `1. first`, `2. second`, ... |
| `join` | Join lines with delimiter | non-blank lines on one line, separated by `[Lists] Delimiter` (default `, `): `a, b, c` |
| `split` | Split on delimiter into lines | the reverse of `join`: each item on its own line, trimmed, empties dropped |
| `surround` | Surround each line (quotes) | each non-blank line, trimmed, between `[Lists] WrapWith` and `WrapWithEnd` (default `"`): `"a"` |
| `surroundjoin` | Surround and join | `surround`, then `join`: `"a", "b", "c"` |
| `hardwrap` | Wrap lines at column width | lines longer than `[Lists] WrapWidth` (default 72) are broken at spaces; indentation is kept, short lines and paragraphs are left alone |
| `alignall` | Align on operator (all columns) | lines up the selected lines on `=`, `:`, `=>`, `+=` and the other operators in `[Align] Chars`, then on the next operator, and so on: `a=1, b=2` / `ccc=3, dd=4` become columns |
| `alignfirst` | Align on first operator | the same, but only the first operator on each line |
| `alignspaces` | Align on whitespace columns | every word starts in the same column on every line; indentation is kept |
| `plain` | Paste as plain text | the text unchanged; through the menu that replaces a formatted selection with plain text |

One menu item is an action rather than a transform. It does not appear in `--list` and the CLI rejects it as a type. The Stats column's two rows, `copystats` (Copy stats) and `morestats` (More stats...), are not catalog items either; they are always present and cannot be hidden. The old `count` item is gone; an ini that still lists it is accepted and the id ignored.

| Id | Menu label | What it does |
|---|---|---|
| `typeout` | Type it out | Types the clipboard text into the target character by character instead of pasting it. Needs no selection. |

### Title Case, in more detail

Title Case is the transform this project exists for, so here are its rules. They are opinionated, and the ini lets you change the word lists when you disagree.

- A line typed in ALL CAPS is lowercased first and rebuilt. A line with mixed case keeps every letter after each word's first letter, and words like `iPhone` or `McCartney` are left exactly as typed.
- Small words (`SmallWords` in the ini) stay lowercase unless they begin or end a line or a segment. A segment ends at a colon, a semicolon, a lone dash, or before an opening parenthesis or bracket, so `HOLD ON (FEAT. JANE DOE)` becomes `Hold On (feat. Jane Doe)`.
- `AlwaysLower` words stay lowercase everywhere (`feat.`, `'n'`). `AlwaysUpper` words are uppercased everywhere (`DJ`, `BBC`, `R&B`).
- Roman numerals are uppercased from an explicit list, not a pattern, because `mix`, `mi`, and `dc` are valid numerals and common words.
- Each part of a hyphenated word is capitalized: `sing-along` -> `Sing-Along`.

### KeyString and ASCII transliteration

`keystring` is a port of a ColdFusion function I have used in production for years. It decodes entities, removes tags, drops ASCII apostrophes, transliterates, turns punctuation into spaces, and turns the spaces into underscores. The order matters, and the port keeps it, down to the quirk that a curly apostrophe survives as an underscore while a straight one disappears. `ascii` uses the AnyAscii 0.3.3 data, which maps practically every Unicode character to a readable ASCII equivalent (`Blosse` for `Bloesse` with a sharp s, `ShenZhen` for the Han characters). Both run a punctuation map first so curly quotes and dashes come out as their plain ASCII forms.

## Command line

Use `textanvil-cli.exe` for scripts. It waits, prints to the console, and returns an exit code. (`TextAnvil.exe` also accepts the same arguments, but as a windowed program it returns to the prompt immediately, so scripts should not rely on it.)

```
textanvil-cli --type <id>[,<id>...] [options] [text...]
textanvil-cli --count [--in <file>] [--json] [text...]
textanvil-cli --stats [--in <file>] [--json] [text...]
textanvil-cli --list [--json]
textanvil-cli --version | --help
```

| Option | Meaning |
|---|---|
| `-t`, `--type <ids>` | A transform id, or a comma-separated chain applied left to right: `--type striphtml,title` |
| `-i`, `--in <file>` | Read the input from a file. UTF-8 assumed; a UTF-8 or UTF-16 BOM is honored and stripped. |
| `-o`, `--out <file>` | Write the output to a file as UTF-8 without a BOM. |
| `-j`, `--json` | Print a JSON envelope instead of plain text. |
| `--ini <file>` | Read `[TitleCase]` and `[Behavior]` from this ini instead of the one next to the exe. |
| `--no-protect` / `--protect` | Turn protection off or on for this call. |
| `--random` | Pseudolocalize with a random variant per character. |
| `--seed <n>` | Seed for `--random` and `pseudo1`, for reproducible output. |
| `--count` | Count words and characters instead of transforming. Takes the same input sources; cannot be combined with `--type`. |
| `--stats` | Print the full statistics set (words, sentences, paragraphs, reading time, Flesch reading ease, URLs, emails, numbers, HTML tags, and every hidden whitespace character by code point). Same input sources; cannot be combined with `--type` or `--count`. |
| `--list` | List the transforms. |
| `--exit` | Stop the running tray utility. Prints whether one was running; with `--json`, `{"ok":true,...,"stopped":true}`. |

Input comes from `--in` first, then from the text arguments, then from piped stdin. Line endings in the output match the input. Plain output is the transformed text plus one newline on stdout; errors go to stderr as `textanvil: <message>`.

Exit codes: `0` ok, `1` usage error, `2` unknown transform, `3` input file unreadable, `4` output file unwritable, `5` the transform threw.

### JSON output

With `--json`, stdout is always one JSON object on one line, and every non-ASCII character is escaped as `\uXXXX`. The bytes on stdout are pure ASCII, so they survive whatever decoding the caller applies. That matters for ColdFusion's `cfexecute`, which decodes stdout with the JVM's default charset.

```json
{"ok":true,"version":"1.2.0","type":"title","protect":true,"inputLength":15,"outputLength":15,"text":"Some Song Title"}
{"ok":true,"version":"1.2.0","type":"upper","protect":true,"inputLength":5,"outputLength":5,"outFile":"C:\\temp\\out.txt"}
{"ok":true,"version":"1.2.0","words":3,"characters":16,"charactersNoSpaces":13}
{"ok":true,"version":"1.2.0","words":3,"characters":13,"charactersNoSpaces":11,"bytesUtf8":13,"lines":1,"sentences":2,"paragraphs":1,"uniqueWords":3,"readingSeconds":1,"averageWordLength":3.3,"averageSentenceLength":1.5,"longestWord":"there","fleschScore":100.0,"fleschLabel":"very easy","urls":0,"emails":0,"numbers":0,"nonAscii":0,"htmlTags":0,"hiddenWhitespaceCount":0,"hiddenWhitespace":[]}
{"ok":false,"version":"1.2.0","errorCode":2,"error":"Unknown transform type 'bogus'","types":["upper","lower","..."]}
```

The third line is `--count --json`; plain `--count` prints `3 words, 16 characters, 13 without spaces`. The fourth is `--stats --json` for `Hi there. Bye`; its keys are fixed in that order, every count is a number, and `hiddenWhitespace` holds one object per offending character with `codePoint` (`U+00A0`), `code` (`NBSP`), `name`, `tier` (1 trimmed by some runtimes, 2 trimmed nowhere), and `count`. Plain `--stats` prints the same figures as `Label: value` lines. `textanvil-cli --type fixspaces "..."` runs the Fix hidden whitespace transform.

### From ColdFusion

`examples\cfml\TextAnvilClient.cfc` wraps the exe with `cfexecute`: it writes the text to a temp file, calls `--in` with `--json`, and returns the text or throws `TextAnvil.Error` with the envelope's message. It runs on Adobe ColdFusion 2016 and later and on Lucee.

```cfc
anvil = new TextAnvilClient( exePath="C:\tools\TextAnvil\textanvil-cli.exe" );
title = anvil.transform( "THE BEST OF ME (LIVE)", "title" );               // The Best of Me (Live)
key   = anvil.transform( "<p>Hi &amp; bye</p>", "striphtml,keystring" );  // Hi_bye
```

One ColdFusion footgun worth repeating: do not name the instance `client`. That is a built-in scope, and on Adobe ColdFusion the assignment lands in the scope struct instead of a variable.

The CLI never writes beside itself, never creates an ini, and reads its data from resources embedded in the exe, so it is safe to run under a service account from a read-only folder, several copies at a time. Ship a `TextAnvil.ini` with your application and pass `--ini` if you need the word lists pinned.

## What it will not do

- No Explorer shell menu. Dedicated rename tools exist, and the rename box already works through the normal selected-text path.
- No rewriting, summarizing, or anything that needs a language model.
- Programs where Ctrl+C and Ctrl+V mean something else (some games, remote desktops that capture the keyboard) are not supported. Terminals get the clipboard treatment described above.
- A pinned menu never reads the clipboard as input (terminals excepted). Select something, then click.
- Excel: with several cells selected, Ctrl+Right-click opens Excel's own menu and TextAnvil's result does not land. Use the hotkey there, or work one cell at a time. Word handles multi-line selections fine.
- Private-use Unicode characters (U+E000 to U+F8FF) in the input are reserved for the protection mechanism; they pass through case changes but may not survive every transform.

## Building from source

Requirements: AutoHotkey v2 installed at `C:\Program Files\AutoHotkey` (with its Ahk2Exe compiler) and PowerShell 7.

```
pwsh -File tools\Run-Tests.ps1          # unit tests under the interpreter
pwsh -File tests\Cli.Tests.ps1          # end-to-end CLI tests, uncompiled
pwsh -File tools\Build.ps1              # compile, patch the console copy, test the compiled CLI, zip
```

`Build.ps1` replaces `dist\`, so it asks a `TextAnvil.exe` running from there to exit first and starts it again afterward; a copy started elevated has to be closed by hand, and the build says so before it changes anything. `tools\Build-AnyAsciiData.ps1` regenerates `data\anyascii.bin` from a newer AnyAscii jar. `build\TextAnvil.ico` is the shipped icon; `tools\Make-Icon.ps1` can draw a plain placeholder if it is ever missing. The build refuses to run if any source file or help page (`docs\help`) contains a non-ASCII byte or if the version in `lib\Version.ahk` disagrees with the `;@Ahk2Exe-SetVersion` directive. The help, quick start, about, and license pages are compiled into the exe as resources.

### Verifying a build

Automated: `tools\Build.ps1` runs the CLI tests against the compiled exe, and `tests\GuiSmoke.ahk` drives the tray utility through its own test window (hotkey, menu, accelerators, arrow keys across columns, paste back, clipboard restore, clipboard mode, the Stats column and its warning, Copy stats, More stats, Fix hidden whitespace, Escape, pinned mode, Shift to type, type it out, the Settings window, the quick start). It runs the utility with `/ini` pointing at a throwaway settings file, so your own `TextAnvil.ini` is not touched, and if `TextAnvil.exe` was already running it relaunches that same exe when it finishes. Run the smoke test against a compiled build with:

```powershell
& "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe" tests\GuiSmoke.ahk dist\TextAnvil.exe
```

By hand, because they need real applications: the Explorer rename box (the box must stay open after the replace), a browser text field, Mp3Tag, the Ctrl+Right-click gesture, the tray balloon when a hotkey cannot be registered, and the tray menu items.

## Credits

- Transliteration data is [AnyAscii](https://anyascii.com) 0.3.3 by Hunter WB (ISC).
- The pseudolocalization table, the KeyString algorithm, the punctuation map, and the URL and email patterns are ported from the author's ColdFusion code that TextAnvil replaces.

The readability bands and the syllable heuristic in the stats follow TextStatsAnalyzer by kunkel321 (https://github.com/kunkel321/TextStatsAnalyzer). The hidden whitespace table comes from James Moberg's `whitespace.cfc` (https://gist.github.com/JamoCA/68673cbac81d5924c80754c3fe4effcf), written after years of state codes arriving from Excel with a no-break space glued on.
