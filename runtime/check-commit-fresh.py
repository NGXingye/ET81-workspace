"""Read-only check: pending plan paths against the repository. No update."""
import argparse
import json
import subprocess
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PLAN = ROOT / "contracts" / "commit_plan.json"
SKIP = {"unversioned", "added", "ignored"}


def norm(path):
    return str(path or "").replace("\\", "/").lstrip("./")


def pending(plan):
    groups = {}
    for unit in plan.get("units") or []:
        if unit.get("status") == "committed":
            continue
        root = str(unit.get("workspace_path") or "")
        bucket = groups.setdefault(root, [])
        for rel in unit.get("paths") or []:
            item = norm(rel)
            if item and item not in bucket:
                bucket.append(item)
    return groups


def svn(root, args):
    done = subprocess.run(["svn", *args], cwd=str(root), capture_output=True, timeout=60)
    if done.returncode:
        text = (done.stderr or done.stdout).decode("utf-8", "replace").strip()
        raise SystemExit(text or "svn " + args[0] + " failed")
    return done.stdout


def entries_of(root, paths):
    raw = svn(root, ["status", "-u", "--xml", "--", *paths])
    found = {}
    against = ""
    tree = ET.fromstring(raw)
    node = tree.find("target/against")
    if node is not None:
        against = node.get("revision") or ""
    for entry in tree.iter("entry"):
        found[norm(entry.get("path"))] = entry
    return found, against


def match_entry(found, rel):
    if rel in found:
        return found[rel]
    for path, entry in found.items():
        if path.endswith("/" + rel):
            return entry
    return None


def versioned(root, rel):
    done = subprocess.run(["svn", "info", rel], cwd=str(root), capture_output=True, timeout=30)
    return done.returncode == 0


def incoming(root, rel):
    text = svn(root, ["diff", "-r", "BASE:HEAD", "--", rel]).decode("utf-8", "replace")
    lines = text.splitlines()
    if len(lines) > 40:
        lines = lines[:40] + ["..."]
    return lines


def check(path):
    plan = json.loads(Path(path).read_text(encoding="utf-8"))
    groups = pending(plan)
    if not groups:
        print("没有待交路径")
        return 0
    stale, blocked, current = [], [], 0
    heads = []
    for root, paths in groups.items():
        if not root or not Path(root).is_dir():
            raise SystemExit("工作副本不存在: " + root)
        found, against = entries_of(root, paths)
        if against:
            heads.append(against)
        for rel in paths:
            entry = match_entry(found, rel)
            status = None if entry is None else entry.find("wc-status")
            item = "" if status is None else (status.get("item") or "")
            # svn status 不列出干净且已是当前版本的路径。
            if entry is None:
                if versioned(root, rel):
                    current += 1
                    continue
                print("跳过未入库: " + rel)
                continue
            # 未入库和已 add 未提交的路径没有可对照的仓库版本。
            if item in SKIP:
                print("跳过未入库: " + rel)
                continue
            if item == "conflicted":
                blocked.append(rel + "  冲突，先合并")
                continue
            if entry.find("repos-status") is not None:
                rev = "" if status is None else (status.get("revision") or "")
                stale.append((root, rel, rev))
                continue
            current += 1
    if heads:
        print("仓库 r" + heads[0] if len(set(heads)) == 1 else "仓库 " + " ".join("r" + h for h in heads))
    for rel in blocked:
        print("不能提交: " + rel)
    for root, rel, rev in stale:
        print("落后仓库: " + rel + (("  工作副本 r" + rev) if rev else ""))
        for line in incoming(root, rel):
            print("  " + line)
    if stale:
        print("需要先更新再合并，本次不更新")
    elif not blocked and current:
        print("计划路径已是仓库当前版本")
    elif not blocked:
        print("没有可对照的仓库版本")
    return int(bool(stale or blocked))


def main():
    parser = argparse.ArgumentParser(description="check pending plan paths against repository")
    parser.add_argument("--plan", default=str(PLAN))
    args = parser.parse_args()
    raise SystemExit(check(args.plan))


if __name__ == "__main__":
    main()
