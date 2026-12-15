#!/usr/bin/env python3
"""Stage 2 (docs/linux-mobile/roadmap.md): what the frontend's QML uses from Lomiri.

For every object type that is neither Qt Quick's nor defined in the pages, lists the properties set,
the signal handlers and the files, plus the members read from Lomiri's singletons and attached
types (units, theme, PopupUtils, ContentHub, ...). A rough QML scanner: braces, strings and
comments are tracked, which is enough for these files.

  linux/tools/lomiri-inventory.py [Source/Core/DolphinUT/qml]
"""
import collections, pathlib, re, sys

QT_TYPES = {
    "Item", "Rectangle", "Column", "Row", "Flow", "Grid", "Repeater", "ListView", "GridView",
    "Flickable", "MouseArea", "Image", "Text", "Timer", "Connections", "Component", "Loader",
    "Window", "QtObject", "Binding", "ListModel", "ListElement", "FolderListModel", "Settings",
    "TextInput", "TapHandler", "DragHandler", "Behavior", "NumberAnimation", "ColorAnimation",
    "PropertyAnimation", "SequentialAnimation", "ParallelAnimation", "State", "Transition",
    "PropertyChanges", "Gradient", "GradientStop", "FileDialog", "FolderDialog", "Instantiator",
    "Shortcut", "Keys", "Canvas", "FontMetrics", "TextMetrics", "PinchArea", "WheelHandler",
    "Translate", "Scale", "Rotation", "ScriptAction", "PauseAnimation",
}
SINGLETONS = ("units", "theme", "PopupUtils", "ContentHub", "ContentTransfer", "ContentType",
              "ContentHandler", "Haptics", "i18n", "Qt.inputMethod")

def strip(src):
    """Blank out comments and string contents, keeping offsets."""
    out, i, n = [], 0, len(src)
    while i < n:
        c = src[i]
        if src.startswith("//", i):
            j = src.find("\n", i); j = n if j < 0 else j
            out.append(" " * (j - i)); i = j
        elif src.startswith("/*", i):
            j = src.find("*/", i + 2); j = n if j < 0 else j + 2
            out.append(re.sub(r"[^\n]", " ", src[i:j])); i = j
        elif c in "\"'`":
            j = i + 1
            while j < n and src[j] != c:
                j += 2 if src[j] == "\\" else 1
            out.append(c + " " * (j - i - 1) + c); i = j + 1
        else:
            out.append(c); i += 1
    return "".join(out)

def scan(folder):
    types = collections.defaultdict(lambda: {"props": collections.Counter(), "handlers": collections.Counter(), "files": set()})
    members = collections.defaultdict(collections.Counter)
    local = set()
    files = sorted(pathlib.Path(folder).glob("*.qml"))
    for f in files:
        local.add(f.stem)
        local.update(re.findall(r"^\s*component\s+([A-Z]\w*)\s*:", f.read_text(), re.M))
    for f in files:
        src = strip(f.read_text())
        for s in SINGLETONS:
            for m in re.findall(re.escape(s) + r"\.([A-Za-z_][\w.]*)", src):
                members[s][m] += 1
        stack = []  # (type, depth)
        depth = 0
        for m in re.finditer(r"(?:component\s+\w+\s*:\s*)?\b([A-Z][\w.]*)\s*\{|\{|\}|^\s*([a-z][\w.]*)\s*:", src, re.M):
            tok = m.group(0).strip()
            if m.group(1) and tok.endswith("{"):
                depth += 1
                stack.append((m.group(1), depth))
            elif tok == "{":
                depth += 1
                stack.append((None, depth))
            elif tok == "}":
                if stack:
                    stack.pop()
                depth -= 1
            elif m.group(2):
                owner = next((t for t, d in reversed(stack) if t), None)
                # Only properties written directly inside the owner's own braces.
                if stack and stack[-1][0] and owner and owner not in QT_TYPES and owner not in local:
                    name = m.group(2)
                    bucket = "handlers" if re.match(r"on[A-Z]", name) else "props"
                    types[owner][bucket][name] += 1
        for t in re.findall(r"\b([A-Z][\w.]*)\s*\{", src):
            if t not in QT_TYPES and t not in local:
                types[t]["files"].add(f.name)
    return types, members, local

def main():
    folder = sys.argv[1] if len(sys.argv) > 1 else "Source/Core/DolphinUT/qml"
    types, members, local = scan(folder)
    print("# Types (not Qt Quick's, not the pages' own)\n")
    for t in sorted(types, key=lambda t: -sum(types[t]["props"].values())):
        info = types[t]
        if not info["files"]:
            continue
        print(f"## {t}  ({len(info['files'])} files: {', '.join(sorted(info['files']))})")
        if info["props"]:
            print("  properties: " + ", ".join(f"{k}×{v}" for k, v in sorted(info["props"].items())))
        if info["handlers"]:
            print("  handlers:   " + ", ".join(f"{k}×{v}" for k, v in sorted(info["handlers"].items())))
    print("\n# Singleton and attached members\n")
    for s, c in members.items():
        if c:
            print(f"## {s}: " + ", ".join(f"{k}×{v}" for k, v in sorted(c.items())))
    print("\n# Local types (pages and inline components): " + ", ".join(sorted(local)))

if __name__ == "__main__":
    main()
