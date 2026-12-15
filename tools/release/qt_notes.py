"""Adapt the shared schema-1 notes generator to Sunshine's qt-<commit> releases."""
import argparse
from pathlib import Path
import re

import notes_feed

TAG = re.compile(r"qt-[a-f0-9]{12}")
GROUPS = {
    "feature": "新功能", "improvement": "改进", "performance": "性能改进",
    "fix": "错误修复", "security": "安全", "documentation": "文档", "other": "其他更新",
}


def build(commit, published=None):
    """Pin history to the actual host build, even when republishing an older Actions run."""
    if not re.fullmatch(r"[a-f0-9]{40}", commit):
        raise ValueError("Expected a full Git commit")
    refs = notes_feed.git("for-each-ref", "--format=%(refname:strip=2) %(objectname) %(*objectname)", "refs/tags/qt-*")
    tags = {}
    for line in refs:
        name, sha, *peeled = line.split()
        rev = peeled[0] if peeled else sha
        if not TAG.fullmatch(name) or name != "qt-" + rev[:12] or rev == commit:
            continue
        if published is None or name in published:
            tags[rev] = name
    base = next((tags[sha] for sha in notes_feed.git("rev-list", "--first-parent", commit)
                 if sha in tags), "")
    revision = f"refs/tags/{base}..{commit}" if base else commit
    limit = [] if base else ["-n", "100"]
    subjects = notes_feed.git("log", "--no-merges", "--topo-order", "--reverse", "--format=%s", *limit, revision)
    feed = notes_feed.history("qt-" + commit[:12], base, subjects, set(tags.values()))
    oldest = feed["releases"][-1]
    if not oldest["previous"]:
        # The upstream host predates this panel by years. Don't present its
        # entire old development history as the panel's first release.
        end = f"refs/tags/{oldest['version']}" if base else commit
        additions = notes_feed.git("log", "--first-parent", "--diff-filter=A", "--format=%H",
                                   end, "--", "ui/qt/src/main.cpp")
        if additions:
            start = additions[-1]
            initial = notes_feed.git("log", "-1", "--format=%s", start)
            rest = notes_feed.git("log", "--no-merges", "--reverse", "--topo-order",
                                  "--format=%s", f"{start}..{end}")
            oldest["changes"] = notes_feed.entries(initial + rest)
    return feed


def markdown(release):
    lines = []
    for key, label in GROUPS.items():
        changes = [c for c in release["changes"] if c["type"] == key]
        if not changes:
            continue
        lines.append(f"## {label}")
        for change in changes:
            text = change["title"].replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
            text = re.sub(r"([\\*_\[\]])", r"\\\1", text)
            lines.append("- " + ("**破坏性变更** " if change["breaking"] else "") + text)
        lines.append("")
    return "\n".join(lines) or "本次重新打包，没有新增提交。\n"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--commit", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    notes_feed.write(args.output, build(args.commit))
