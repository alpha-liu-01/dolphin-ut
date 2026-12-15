# Stage 2: the QML toolkit

Stage 2 of `roadmap.md`. Date: 2026-12-15. Phone: the Redmi Note 12 5G on the stone-droidian image, Phosh, as in stages 0 and 1.

## Goal

Every page of the frontend loads and works on Phosh, with decision 1: a stand-in for `Lomiri.Components` on Qt Quick Controls, so the pages stay the same as on Ubuntu Touch.

## The inventory

`linux/tools/lomiri-inventory.py` scans `Source/Core/DolphinUT/qml/` and lists, for every type that isn't Qt Quick's or the pages' own, the properties and handlers used and in which files, plus the members read from `units`, `theme`, `PopupUtils` and content-hub. Its output was the stand-in's specification.

**Types (25):** `Label` (19 files), `Button` (14), `Page` and `PageHeader` (19 each), `ListItem` and `ListItemLayout` (15 each), `Dialog` (10), `Action`, `Switch`, `TextField`, `OptionSelector`, `TextArea`, `ProgressBar`, `Icon`, `Slider`, `DatePicker`, `ActivityIndicator`, `LomiriShape`, `Scrollbar`, `ListItemActions`, `MainView`, `Sections`, `ProgressionSlot`, `AbstractButton`, `PullToRefresh`, `PageStack`. Plus the attached `SlotsLayout.position`.

**Singletons and context properties:**
- `units.gu` ×134 and `units.dp` ×1;
- 11 `theme.palette` colours;
- `PopupUtils.open` ×40 and `PopupUtils.close` ×74;
- content-hub (`ContentHub`, `ContentPeerPicker`, `ContentTransfer`): only in `Main.qml`, `ImportPage.qml` and `SharePage.qml`.

## How it is built

**QML,** `Source/Core/DolphinUT/qml-compat/` (33 files, 1626 lines):
- modules `Lomiri.Components`, `Lomiri.Components.Popups`, `Lomiri.Components.Pickers` and `Lomiri.Content`, each with its `qmldir`;
- bundled by CMake under `qrc:/lomiri-compat`, which `LomiriCompat::Install()` adds to the engine's import path.

The pages import `Lomiri.Components` as before and get these files. Inside them, Qt Quick Controls is imported as `B` (the Basic style), so the stand-in's `Button` can be a `B.Button` without naming itself.

**C++,** `LomiriCompat.h` and `LomiriCompat.cpp`, only for `DOLPHIN_UT_PLATFORM=linux`; called from `main.cpp` before the engine loads:
- **`units`** (a context property, as Lomiri's plugin sets it):
  - `gu(n)` is n × 8 logical px, `dp(n)` is n logical px, both rounded to device pixels.
  - Qt already scales by the output's scale (3 here), so 1 gu is 24 physical px against 21 on Ubuntu Touch, about the size of Phosh's own text.
  - `DOLPHIN_GRID_UNIT_PX` overrides the 8.
- **`theme`** (a context property): `qml-compat/Lomiri/Components/Theme.qml`, with Lomiri's palette names and Adwaita's colours. It's dark or light from `Qt.styleHints.colorScheme`; Phosh's dark style was picked up with no setting.
- **`SlotsLayout`:** an attached type registered into `Lomiri.Components` 1.3. QML can't declare attached properties.
- **Icons:** an image provider, `image://lomiri-icon/<name>/<AARRGGBB>`.
  - It indexes the icon theme's SVGs once (the current theme, Adwaita, hicolor; symbolic first).
  - It renders them with `QSvgRenderer` in one colour. The phone has no Qt SVG icon-engine plugin, so `QIcon::fromTheme` can't draw them.
  - Suru names are mapped to freedesktop ones (`settings` → `preferences-system`, `import` → `folder-download`, `tick` → `object-select`, `save-to` → `folder-download`, …).
  - A name it can't find is logged as `lomiri-compat: no icon "…"`.
- **The `linux` file selector** (`setExtraFileSelectors`): `qml/+linux/ImportPage.qml` and `qml/+linux/SharePage.qml` replace the content-hub pages. They're bundled at `qrc:/qt/qml/DolphinUT/qml/+linux/`.
- **Development:** `DOLPHIN_LOMIRI_COMPAT_DIR` (development builds only) loads the stand-in's QML from a folder, to try QML changes without a build.

**Behaviour, type by type** (where it isn't simply Lomiri's API on a Qt Quick Controls control):

| Type | Stand-in |
| --- | --- |
| `PageStack` | `push(url or Component, properties)` creates the page from `PageStack.qml`, so its context chain runs through `Main.qml`, and pages see `window`, `mainView` and `pageStack` as with Lomiri. It hides the page below, sets the page's `pageStack`. `pop()` destroys the top page |
| `Page` | Puts its `header` at the top (the header may be one of the page's children, and may switch, as LibraryPage's search header does). It has a background, for pages shown over a paused game |
| `PageHeader` | The leading actions, or Back when the page isn't the first. The title and subtitle, or `contents` in their place (LibraryPage's search field). Trailing actions: past `numberOfSlots`, the rest go into an overflow menu (`B.Menu`). `extension` (Sections) goes below |
| `ListItem` | `clicked` and `pressAndHold` come from a `MouseArea` under the content, so a `Switch` in the row keeps its own touches. With `leadingActions`, a swipe right uncovers their buttons (red, as Lomiri's). `divider` |
| `ListItemLayout` | Title, subtitle and summary (Lomiri's defaults: one line, one line, two lines). Its children are slots, placed by `SlotsLayout.position`: Leading/First before the text, Trailing/Last (the default) after it. `padding.*` is a named inline component type, so `padding.leading: 0` resolves |
| `Dialog`, `PopupUtils` | A modal `B.Popup` centred on the window, the title, the text, then the children in a column. Buttons, list items and fields span its width (`lomiriCompatFillDialog`). It scrolls when taller than the window, and destroys itself once closed |
| `OptionSelector` | Always expanded: every option, the selected one ticked; `delegateClicked(index)`. `containerHeight` is accepted and not needed |
| `DatePicker` | `B.Tumbler` wheels for the fields in `mode`; `date` follows them within `minimum` and `maximum` |
| `LomiriShape` | A rounded `MultiEffect` mask over the `source` image (cropped for `PreserveAspectCrop`), with a drop shadow for `DropShadow` |
| `Slider` | `minimumValue`/`maximumValue`, `live`, and a bubble with the page's `formatValue()` while pressed |
| `TextArea` | A `B.ScrollView` around a `B.TextArea`: scrolls in a given height, or with `autoSize` grows up to `maximumLineCount` lines (0: no limit) |
| `Lomiri.Content` | `ContentHub` (whose signals never fire) and the enums `Main.qml` reads, so it loads unchanged |

**QML pitfalls hit on the way:**
- **Default properties.** In the file that declares a `default` property, the root's own children also go into it. `ListItem`'s and `ListItemLayout`'s internals are therefore assigned to `data` explicitly.
- **Clashing names.** Qt Quick Controls' buttons already have a final `action` property, so the stand-in `Button` doesn't redeclare it (no page sets it).
- **`Image` sizes.** `Image`'s `implicitWidth` and `implicitHeight` are read-only, so `Icon` sets a default `width` and `height` instead.

## The Linux pages

- **Import Games** (`qml/+linux/ImportPage.qml`):
  - Qt's `FileDialog` (several files, games and driver zips), starting in Downloads.
  - On Phosh it opens **GTK's file chooser**. The app logs GTK's start-up warnings and goes inactive while the chooser has focus.
  - The picked files go to `storage.importFiles(urls, true)`.
  - `Storage::importFiles` got a `keepOriginals` argument (default false, so Ubuntu Touch is unchanged). With it, the picked files are never renamed, so they stay where they were; they're hard-linked into the games folder (no time or space on the same file system), else copied. On Ubuntu Touch the rename moves content-hub's own copy.
- **Send to Another App,** called "Save a Copy" here (`qml/+linux/SharePage.qml`). There's no content-hub, and any app can open files in the home folder. So the file (a backup, a save state, a memory card) is copied into a folder the user picks with the app's own folder picker, through the new `UserData::copyOut(file, folder)`. It copies under a free name ("name (2).ext") and returns the copy's path.

## Checked on the phone

**Setup:**
- **Qt's QML modules:** installed with the user's approval: `qml6-module-qtquick`, `-window`, `-controls`, `-templates`, `-layouts`, `-dialogs`, `-effects`, `-shapes`, `qtqml`, `qtqml-models`, `qtqml-workerscript`, `qtcore`, `qt-labs-folderlistmodel` and their libraries.
  - 16 packages, all 6.8.2 from Droidian's archive.
  - apt's simulation first showed nothing removed or upgraded; `dpkg --audit` is clean.
  - The `.deb` will depend on them (stage 8).
- **The binary:** updated in `~/dolphin-dev/`.

**Every page,** through the UT port's harness (`ut/phone-debug/page-harness.qml`, `--qml` … `--test-page NAME`), one window grab each. These 24 loaded:
- library, game folders, folder picker, file picker, App Log;
- controllers, GameCube port, Wii Remote, GameCube and Wii mapping, hotkeys;
- settings (root, General, Graphics, Paths);
- GPU Driver, Wii System, User Data, Import, Save a Copy, Skylanders Portal, Convert File, Game Details.

Only `ConvertPage.qml:72` logs a `TypeError`: its `onCompressionChanged` runs during creation, before `levels` has its first value, and its `Component.onCompleted` sets the same value afterwards. It's the page's own ordering, not the stand-in's.

**What the grabs show:**
- All pages draw at 1080×2400 (a 360×753 logical window at scale 3), in Phosh's dark style.
- **Headers:** back buttons, an overflow menu, the library's tabs.
- **Lists:** list items with leading icons, trailing switches and chevrons.
- **Controls:** option selectors with the selected entry ticked, sliders, text fields.
- **The library:** with Need for Speed: Most Wanted linked into `~/Documents/Dolphin/Games` (a symlink to the test image), it shows its cover card, and Game Details shows the banner and every field.
- **Dialogs:**
  - Settings → Advanced → Set Custom RTC opens its dialog with the date and time wheels.
  - `--test-alert cpu-question@2500` on the real `Main.qml` opens Dolphin's question (Yes/No) through `PopupUtils`, over the library.
- **The bundled build** (no folder override) logs `lomiri-compat: qrc:/lomiri-compat, grid unit 8 px, scale 3` and loads the same.

**The Ubuntu Touch build** (`ut/build.sh`) still builds. The stand-in, its CMake block and `main.cpp`'s call are Linux-only; `importFiles`' new argument defaults to the old behaviour; `copyOut` is new.

**A test launcher:** `~/.local/share/applications/dolphin-dev.desktop` ("Dolphin (test build)", the Dolphin icon from `Data/`). It starts `~/dolphin-dev/dolphin-ut -u ~/dolphin-dev/user` from Phosh's app grid. It's for testing only; stage 3 brings the real `.desktop` file and app id.

## User checks (pending)

Touch can't be tested from a window grab. From the test launcher:
1. **Headers:** in the library, the overflow menu (⋮) opens and its entries open their pages. Back returns.
2. **Search:** the search icon, typing with squeekboard (text-input-v3), and Back out of the search.
3. **The game card:** a tap starts the game (the game window is stage 4's: whatever it shows now is fine). A long press opens the properties dialog, which scrolls and whose buttons work.
4. **Swipe:** Game Folders: swipe a folder to the right and Remove appears. Don't remove the games folder, or add it again afterwards.
5. **Settings:** a switch, a slider, a choice dialog, and Set Custom RTC with the wheels.
6. **Import Games:** GTK's chooser opens; picking a file imports it and keeps the original.
7. **User Data → Send a File to Another App:** Save a Copy into Documents.

## Left for later stages

- **Text that names Ubuntu Touch** (the CPU Boost description's "Ubuntu Touch has no game mode", "the File Manager", content-hub wording in User Data): a platform text pass in stage 3.
- **Lomiri's services,** still called and failing quietly on Phosh: `keepDisplayOn`, `com.lomiri.hfd` rumble, the restart through `lomiri-app-launch`, and the `APP_ID` paths. Stage 3.
- **Fonts:** the "Ubuntu Mono" the cheat code field and App Log ask for isn't on Droidian, so they fall back to the proportional default font.
