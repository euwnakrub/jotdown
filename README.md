<p align="center">
  <img src="docs/icon.png" width="128" alt="Jotdown icon">
</p>

<h1 align="center">Jotdown</h1>

<p align="center">
  A fast, lightweight Markdown editor for macOS that feels like Notion.<br>
  You see formatted text while you write, and your notes stay plain <code>.md</code> files.
</p>

<p align="center">
  <a href="https://jotdown-app.vercel.app"><b>Website</b></a> ·
  <a href="https://github.com/euwnakrub/jotdown/releases/latest/download/Jotdown.zip"><b>Download</b></a> ·
  <a href="https://jotdown-app.vercel.app/#install"><b>Install guide (English / ไทย)</b></a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshot-dark.png">
    <img src="docs/screenshot-light.png" width="800" alt="Jotdown editing a Kyoto trip note with a checklist, a budget table, hotel details in a code block, a numbered day plan and a quote">
  </picture>
</p>

## Why Jotdown?

- **Write without seeing syntax.** Headings look like headings and bold text looks bold. You never see `#` or `**`, the same as in Notion or a word processor.
- **Your files stay yours.** Jotdown reads and writes ordinary Markdown files that any other app can open, including Obsidian, VS Code and GitHub.
- **Fast and native.** Jotdown is built with Swift and AppKit and contains no web browser. It opens instantly and handles documents with thousands of lines smoothly.
- **Never lose work.** Changes are saved about a second after you stop typing.

## Features

| | |
|---|---|
| **Text** | Bold, italic, strikethrough, inline code, links |
| **Blocks** | Headings 1–6, bulleted, numbered and checklists (nestable), quotes, code blocks, dividers |
| **Code** | Syntax highlighting for Swift, Python, JavaScript/TypeScript, JSON, Bash, HTML/XML, CSS, SQL, Go, Rust, C/C++, Java, Kotlin, C#, YAML and Markdown. Click the language label at the top right of a code block to change it. |
| **Tables** | Edit cells directly, use Tab to move between cells, add and remove rows and columns, set column alignment |
| **Images** | Drag in images or paste screenshots. Images are copied into an `assets/` folder next to your note |
| **YouTube** | Paste a YouTube link on its own line (or use Format → Insert YouTube Video…) to get a video card with thumbnail and title. Click play to watch right in the note. The file keeps the plain link, so it still works anywhere. A link in the middle of a sentence stays an ordinary link |
| **Links** | Hover a link to open, copy, edit or remove it. Open with ⌥↩ or ⌘-click. Web addresses become links automatically when you paste them, or when you type one (`https://…` or `www.…`) and press Space, Return or Tab |
| **Obsidian** | `[[wikilinks]]`, `![[embedded images]]` and front matter work and are saved back exactly as written |
| **Toolbar** | One-click buttons for every format. The buttons you are using light up |
| **Look** | Warm paper theme with an amber accent, IBM Plex Sans Thai fonts, light and dark mode |
| **Zoom** | View → Zoom In / Zoom Out / Actual Size (70%–200%, remembered). Only the display changes, never the file |
| **Copy & paste** | ⌘C keeps headings, lists and formatting when pasting into Notion, Google Docs or Mail. ⇧⌘C (Copy as Markdown) copies plain Markdown text; with nothing selected it copies the whole note |
| **Text Replacement** | Your macOS Text Replacements (System Settings → Keyboard) work while typing, except inside code |
| **PDF** | File → Export as PDF… (⇧⌘E) saves the note as a paged PDF with selectable text and clickable links |
| **Windows** | Multiple windows and tabs, file versions, find (⌘F) |
| **Quick Look** | Select a `.md` file in Finder and press Space to preview it as it looks in Jotdown |
| **Updates** | Jotdown checks for a new version once a day and installs it for you after asking. Jotdown → Check for Updates… checks right away |
| **Feedback** | Help → Send Feedback… sends a message straight to the developer |

## Download and install

New to Mac apps from outside the App Store? The [website](https://jotdown-app.vercel.app/#install) has the same steps with pictures, in English and Thai.

1. Download `Jotdown.zip` from the [Releases](../../releases) page and unzip it.
2. Move **Jotdown.app** to your Applications folder.
3. Open it. Jotdown is signed ad hoc and not notarized by Apple, so macOS blocks the first launch:
   - **macOS 14 Sonoma:** right-click the app, choose **Open**, then click **Open** again.
   - **macOS 15 Sequoia or later:** right-click → Open no longer works. Open Jotdown once (it is blocked), then go to **System Settings → Privacy & Security**, scroll down to the message about Jotdown, click **Open Anyway** and enter your password.
   - **Terminal alternative:** `xattr -dr com.apple.quarantine /Applications/Jotdown.app`

**Quick Look preview:** open Jotdown once after installing so macOS finds its previewer. If another app (such as Obsidian) still previews your `.md` files, go to **System Settings → General → Login Items & Extensions → Quick Look** and turn on Jotdown and turn off the other app.

Jotdown requires **macOS 14 Sonoma or later** and runs on **Apple silicon Macs only** (M1 and later).

## Quick start

- **New note:** ⌘N. **Open a note:** ⌘O, or drag a `.md` file onto the app icon.
- **Saving:** automatic. Press ⌘S on a new note to choose where to save it.
- **Formatting:** use the toolbar, the shortcuts below, or type Markdown shortcuts at the start of a line.

### Markdown shortcuts

Type these at the start of a line and they turn into formatting. Press ⌘Z to undo.

| Type | You get |
|---|---|
| `# ` `## ` `### ` | Heading 1, 2, 3 |
| `- ` or `* ` | Bulleted list |
| `1. ` | Numbered list |
| `[] ` | Checklist |
| `> ` | Quote |
| ` ``` ` then Enter | Code block |
| `---` then Enter | Divider |
| `\| a \| b \|` then Enter | Table |
| `**text**` `*text*` `` `text` `` `~~text~~` | Bold, italic, code, strikethrough |

### Keyboard shortcuts

| Action | Shortcut |
|---|---|
| Bold / Italic / Strikethrough | ⌘B / ⌘I / ⇧⌘X |
| Inline code / Link | ⌘E / ⌘K |
| Body text / Heading 1–6 | ⌥⌘0 / ⌥⌘1–6 |
| Bulleted / Numbered / Checklist | ⇧⌘8 / ⇧⌘7 / ⇧⌘9 |
| Tick a checklist item | ⌘↩ |
| Quote / Code block | ⇧⌘. / ⌥⌘C |
| Insert table / Insert image | ⌃⌘T / ⇧⌘I |
| Insert YouTube video | ⌃⌘Y |
| Insert divider | ⌃⌘- |
| Open link | ⌥↩ |
| Copy as Markdown | ⇧⌘C |
| Export as PDF | ⇧⌘E |
| Indent / Outdent list item | Tab / ⇧Tab |
| Line break inside a list item | ⇧↩ |
| Show / hide toolbar | ⌥⌘T |
| Zoom in / Zoom out / Actual size | ⌘+ (or ⌘=) / ⌘− / ⌘0 |

Lists behave like Notion's. Enter starts a new item. Enter on an empty item moves it out one level or ends the list. Backspace at the start of an item turns it into plain text.

## Good to know

- Jotdown saves notes in a consistent Markdown style. For example, `*` bullets become `-`. Your content never changes, but if your notes are in Git you may see small formatting differences after the first edit.
- Obsidian callouts, `#tags`, block references and math are shown as plain text.

## Build from source

You only need Apple's Command Line Tools (`xcode-select --install`). Xcode is not required.

```sh
git clone https://github.com/euwnakrub/jotdown.git
cd jotdown
./build-app.sh      # creates build/Jotdown.app and build/Jotdown.zip
./test.sh           # runs the test suite
```

- Run `./make-signing-cert.sh` once (optional). It creates a local signing identity so macOS treats each new build as the same app.
- Developer notes, in Thai, are in [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md).

## Credits

- Fonts: [IBM Plex Sans Thai and IBM Plex Sans Thai Looped](https://github.com/IBM/plex), licensed under the [SIL Open Font License](Resources/Fonts/OFL.txt).
- Markdown parsing: [swift-markdown](https://github.com/swiftlang/swift-markdown) by Apple.
