import html
import json
import os
from urllib.parse import quote

PROJECTS_ROOT = r"g:\My Drive\Antigravity\Projects"
OUTPUT_DIR = os.path.dirname(os.path.abspath(__file__))

CATEGORIES = {
    "01 Hubs & Index": {
        "index folder",
        "chrome tab and bar",
        "Choogle",
        "onestop",
        "portfolio",
        "Github Portfolio",
        "Bookmark-favorites",
    },
    "02 AI & Agents": {
        "agent 365",
        "ai defense",
        "ai models tools from threads",
        "ai slop",
        "bot finder",
        "How to train your AI",
        "is this AI",
        "MCP",
        "Neon- orchestrator",
        "ollama",
        "personal assistant",
        "using ai agents for profit",
    },
    "03 Cybersecurity & IT": {
        "aws",
        "baselines",
        "Cert Training Guide",
        "comptia exam simulator",
        "docker",
        "MY Security",
        "openshift",
        "reverse engineer applications",
        "RHCSA Exam200",
        "sandbox",
        "Scripting",
        "spam block",
        "vulnerability management",
        "windows event viewer",
    },
    "04 Games & 3D": {
        "3d images",
        "anime",
        "backgrounds for gaming,apps",
        "chancenvaders",
        "chess",
        "emulator and rom hunter",
        "Game Library",
        "game mods",
        "game review",
        "game studio",
        "Highschool basketball",
        "improve gaming pc performance",
        "mobile game",
        "monopoly",
        "Motion",
        "Record my Gameplay",
        "Scary Water Slides",
        "VR creation apps",
        "youtube shorts edit for gaming",
    },
    "05 Finance & Productivity": {
        "automate my day",
        "deal Finder",
        "email organizer",
        "google drive organizer",
        "increase my bing score",
        "note taker",
        "onedrive cleanup",
        "personal training",
        "REA",
        "resume",
        "scheduled task",
        "stock Bot traders",
        "stock watch",
        "synergize and pay",
        "Track Home Value",
    },
}

DEFAULT_CATEGORY = "06 Web, Media & Other"


def to_file_url(path: str) -> str:
    """Convert a Windows path to a properly percent-encoded file:/// URL."""
    norm = path.replace("\\", "/")
    if norm.endswith("/"):
        norm_stripped = norm.rstrip("/")
        trailing = "/"
    else:
        norm_stripped = norm
        trailing = ""
    parts = norm_stripped.split("/")
    # Keep drive letter like G: unencoded
    encoded_parts = [parts[0]] + [quote(p) for p in parts[1:]]
    return "file:///" + "/".join(encoded_parts) + trailing


def find_entry_html(project_dir: str) -> str | None:
    """Find index.html (root first, then up to depth 2) or another top-level .html file."""
    top_index = os.path.join(project_dir, "index.html")
    if os.path.isfile(top_index):
        return top_index

    for cur, subdirs, files in os.walk(project_dir):
        subdirs[:] = sorted(
            s for s in subdirs
            if s not in ("node_modules", ".git", ".venv", "venv", "__pycache__", ".next", "dist", "build")
        )
        rel = os.path.relpath(cur, project_dir)
        depth = 0 if rel == "." else rel.count(os.sep) + 1
        if depth > 2:
            subdirs[:] = []
            continue
        if "index.html" in files:
            return os.path.join(cur, "index.html")

    # Fallback: top-level .html file
    top_htmls = sorted(f for f in os.listdir(project_dir) if f.lower().endswith(".html"))
    if top_htmls:
        return os.path.join(project_dir, top_htmls[0])

    return None


def detect_label(project_dir: str, entry_html: str | None) -> str:
    """Build a concise label prefix indicating index.html vs server/folder requirements."""
    files = os.listdir(project_dir)
    has_node = "package.json" in files
    has_py = any(f.endswith(".py") for f in files) or "requirements.txt" in files or "pyproject.toml" in files
    has_ps1 = any(f.endswith(".ps1") for f in files)

    runtime_parts = []
    if has_py:
        runtime_parts.append("Python")
    if has_node:
        runtime_parts.append("Node")
    if has_ps1:
        runtime_parts.append("PS1")

    if entry_html:
        base_name = os.path.basename(entry_html)
        if runtime_parts:
            return f"[{base_name} | {'/'.join(runtime_parts)}]"
        return f"[{base_name}]"
    if runtime_parts:
        return f"[{'/'.join(runtime_parts)} | Folder]"
    return "[Folder]"


def get_category(name: str) -> str:
    for cat, names in CATEGORIES.items():
        if name in names:
            return cat
    return DEFAULT_CATEGORY


def scan_projects() -> dict[str, list[dict]]:
    dirs = sorted(
        (
            d for d in os.listdir(PROJECTS_ROOT)
            if os.path.isdir(os.path.join(PROJECTS_ROOT, d)) and not d.startswith(".")
        ),
        key=str.lower,
    )

    grouped: dict[str, list[dict]] = {cat: [] for cat in list(CATEGORIES.keys()) + [DEFAULT_CATEGORY]}

    for name in dirs:
        project_dir = os.path.join(PROJECTS_ROOT, name)
        entry_html = find_entry_html(project_dir)
        label = detect_label(project_dir, entry_html)
        target_path = entry_html if entry_html else (project_dir + os.sep)
        url = to_file_url(target_path)
        cat = get_category(name)
        grouped[cat].append({
            "name": name,
            "title": f"{label} {name}",
            "url": url,
            "has_html": entry_html is not None,
            "category": cat,
        })

    return grouped


def write_netscape_html(grouped: dict[str, list[dict]], out_path: str) -> None:
    lines = [
        "<!DOCTYPE NETSCAPE-Bookmark-file-1>",
        "<!-- This is an automatically generated file.",
        "     It will be read and overwritten.",
        "     DO NOT EDIT! -->",
        '<META HTTP-EQUIV="Content-Type" CONTENT="text/html; charset=UTF-8">',
        "<TITLE>Antigravity Projects Bookmarks</TITLE>",
        "<H1>Bookmarks</H1>",
        "<DL><p>",
        '    <DT><H3 PERSONAL_TOOLBAR_FOLDER="true">Antigravity Projects</H3>',
        "    <DL><p>",
    ]

    for cat, items in grouped.items():
        if not items:
            continue
        lines.append(f"        <DT><H3>{html.escape(cat)}</H3>")
        lines.append("        <DL><p>")
        for item in items:
            lines.append(
                f'            <DT><A HREF="{html.escape(item["url"], quote=True)}">{html.escape(item["title"])}</A>'
            )
        lines.append("        </DL><p>")

    lines.extend([
        "    </DL><p>",
        "</DL><p>",
    ])

    with open(out_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")


def main() -> None:
    grouped = scan_projects()
    total = sum(len(v) for v in grouped.values())
    with_html = sum(1 for items in grouped.values() for i in items if i["has_html"])

    html_out = os.path.join(OUTPUT_DIR, "antigravity-all-projects-bookmarks.html")
    json_out = os.path.join(OUTPUT_DIR, "projects-bookmarks.json")

    write_netscape_html(grouped, html_out)
    with open(json_out, "w", encoding="utf-8") as f:
        json.dump(grouped, f, indent=2)

    print(f"Generated {total} project bookmarks ({with_html} with HTML entry, {total - with_html} folder-only).")
    print(f"HTML: {html_out}")
    print(f"JSON: {json_out}")


if __name__ == "__main__":
    main()
