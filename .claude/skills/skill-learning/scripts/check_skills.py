"""Checks the project skills: header, row in CLAUDE.md and that every project file they name exists."""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
PROJECT_FILE = re.compile(
    r"(?<![\w/.<])((?:features|world|core|art|tests|tools_src|docs|scripts|\.claude)/[\w./-]+\.\w+)"
)


def problems_of(skill: Path, project_map: str) -> list[str]:
    text = (skill / "SKILL.md").read_text(encoding="utf-8")
    header = text.split("---")[1] if text.startswith("---") else ""
    fields = dict(re.findall(r"^(\w+): *(.+)$", header, re.M))
    found = []

    if fields.get("name") != skill.name:
        found.append("name differs from the folder")

    if not fields.get("description"):
        found.append("no description")

    # Third-party skills carry a license and follow their own rules.
    if "license" in fields:
        return found

    if f"`{skill.name}`" not in project_map:
        found.append("not in the table of CLAUDE.md")

    # x.py is the placeholder of the command examples.
    missing = [
        name
        for name in sorted(set(PROJECT_FILE.findall(text)))
        if Path(name).stem != "x" and not (ROOT / name).exists() and not (skill / name).exists()
    ]

    return found + [f"names a missing file: {name}" for name in missing]


def main() -> int:
    project_map = (ROOT / "CLAUDE.md").read_text(encoding="utf-8")
    skills = sorted(path.parent for path in (ROOT / ".claude/skills").glob("*/SKILL.md"))
    reports = [f"{skill.name}: {text}" for skill in skills for text in problems_of(skill, project_map)]

    print("\n".join(reports) or f"{len(skills)} skills ok")

    return 1 if reports else 0


if __name__ == "__main__":
    sys.exit(main())
