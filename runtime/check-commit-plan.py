import argparse
import json
import re
import subprocess
import xml.etree.ElementTree as ET
from pathlib import Path
import held_paths
from plan_review import review
ROOT = Path(__file__).resolve().parents[1]
PLAN = ROOT / "contracts" / "commit_plan.json"
TARGETS = ROOT / "targets"
SCRIPTS = "Unity/Assets/Scripts"
TOKEN = re.compile(r"\b[A-Za-z_][A-Za-z0-9_]{5,}\b")
KEEP = {"added", "modified", "deleted", "unversioned", "missing", "replaced", "conflicted"}
COMMON = {"GetComponent", "AddComponent", "RemoveComponent", "GetParent", "Instance", "ToString", "EntityRef", "ETTask", "Debug", "LogError", "LogWarning", "Component", "Transform", "Position", "Rotation", "Dispose", "Awake", "Destroy", "Update", "Object", "String", "Boolean", "gameObject", "GameObject"}
def norm(path):
    text = str(path).replace("\\", "/")
    mark = text.find(SCRIPTS)
    return text[mark:] if mark >= 0 else text.lstrip("./")
def load_plan(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))
def save_plan(path, plan):
    Path(path).write_text(json.dumps(plan, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
def svn_out(root, args):
    done = subprocess.run(["svn", *args], cwd=str(root), capture_output=True)
    if done.returncode:
        raise SystemExit(done.stderr.decode('utf-8', 'replace'))
    return done.stdout
def dirty_map(root):
    if not (Path(root) / SCRIPTS).is_dir():
        return {}
    raw = svn_out(root, ["status", "--xml", SCRIPTS])
    if not raw:
        raise SystemExit("svn status failed")
    found = {}
    for entry in ET.fromstring(raw).iter("entry"):
        rel = norm(entry.get("path") or "")
        status = entry.find("wc-status")
        if not rel.startswith(SCRIPTS + "/") or status is None or status.get("item") not in KEEP or (Path(root) / rel).is_dir():
            continue
        found[rel] = status.get("item")
    return found
def tokens_of(text):
    lines = [line for line in text.splitlines() if line.startswith("+") and not line.startswith("+++")]
    return {token for line in lines for token in TOKEN.findall(line) if token not in COMMON and any(ch.isupper() for ch in token)}
def change_text(root, rel, rev, item):
    if item == "unversioned":
        body = (Path(root) / rel).read_bytes()[:80000].decode("utf-8", "replace")
        return "\n".join("+" + line for line in body.splitlines()[:500])
    args = ["diff", "-c", str(rev), rel] if rev else ["diff", rel]
    return svn_out(root, args).decode("utf-8", "replace")
def covered(plan):
    return {norm(rel) for unit in plan.get("units") or [] for rel in unit.get("paths") or []}
def local_only_of(root):
    root = Path(root).resolve()
    for path in TARGETS.glob("*.json"):
        target = json.loads(path.read_text(encoding="utf-8"))
        if Path(str(target.get("workspace_path") or "")).resolve() == root:
            return [str(p).replace("\\", "/").lower() for p in target.get("local_only") or []]
    return []
def match_local_only(key, entries):
    for entry in entries:
        base = entry.rstrip("/")
        if key in (base, base + ".meta") or (entry.endswith("/") and key.startswith(entry)):
            return True
    return False
def is_local_only(root, rel):
    key = norm(rel).replace("\\", "/").lower()
    return match_local_only(key, local_only_of(root))
def workspaces(plan):
    found = []
    for unit in plan.get("units") or []:
        root = str(unit.get("workspace_path") or "")
        if unit['status'] == 'committed':
            continue
        if not root or not Path(root).is_dir():
            raise SystemExit('工作副本不存在: ' + root)
        if not (Path(root) / SCRIPTS).is_dir() and any(norm(p).startswith(SCRIPTS + '/') for p in unit['paths']):
            raise SystemExit('缺少 Scripts: ' + root)
        if root not in found and (Path(root) / SCRIPTS).is_dir(): found.append(root)
    return found
def unit_symbols(plan):
    bags = {}
    for unit in plan.get("units") or []:
        root = str(unit.get("workspace_path") or "")
        rev = str(unit.get("committed_rev") or "") if unit.get("status") == "committed" else ""
        bag = set()
        for rel in unit.get("paths") or []:
            rel = norm(rel)
            if not rel.startswith(SCRIPTS + "/") or not (Path(root) / rel).is_file():
                continue
            item = "unversioned" if rev == "" and subprocess.run(["svn", "info", rel], cwd=root, capture_output=True).returncode != 0 else ""
            bag |= tokens_of(change_text(root, rel, rev, item))
        bags[unit["id"]] = bag
    return bags
def owner_unit(plan, rel):
    for unit in plan["units"]:
        if rel in [norm(item) for item in unit.get("paths") or []]:
            return unit
    return None
def check_plan(args):
    path = args.plan
    plan = load_plan(path)
    errors, omitted, approved = [], [], set()
    if args.exclude and not (args.workspace and args.note):
        raise SystemExit('需要 --workspace 和 --note')
    for root in workspaces(plan):
        units = [u for u in plan['units'] if u['workspace_path'] == root and u['status'] != 'committed']
        if not units:
            continue
        group = {'units': units}
        known = set().union(*unit_symbols(group).values())
        for rel, item in dirty_map(root).items():
            if item == 'conflicted':
                errors.append('冲突: ' + rel)
                continue
            if rel in covered(group) or is_local_only(root, rel):
                continue
            held = held_paths.held_match(root, rel)
            owner = owner_unit(group, rel[:-5]) if rel.endswith('.cs.meta') else None
            if owner:
                if args.fill and not held:
                    owner['paths'].append(rel)
                    print('补配套文件:', rel)
                else:
                    errors.append('缺配套文件: ' + rel)
                continue
            if args.exclude and Path(root) == Path(args.workspace) and rel in args.exclude:
                review(plan, root, rel, item, held, args.note)
                approved.add(rel)
            decision = review(plan, root, rel, item, held)
            if decision:
                print('已确认排除:', rel)
                continue
            if decision is False:
                errors.append('裁决已失效: ' + rel)
                continue
            hit = known & tokens_of(change_text(root, rel, '', item))
            if hit:
                errors.append(('暂留相交: ' if held else '需确认: ') + rel + ' (' + ', '.join(sorted(hit)[:4]) + ')')
            elif not held:
                omitted.append(dict(path=rel, note='与本计划新增符号无交集'))
                print('提示: 无符号交集', rel)
    if args.exclude and set(args.exclude) != approved:
        raise SystemExit('排除项必须是对应工作副本中未列入计划的实际改动')
    if (args.fill or args.exclude) and any(u['status'] != 'committed' for u in plan['units']):
        plan['omitted'] = omitted
        save_plan(path, plan)
    for error in errors:
        print(error)
    if not errors:
        print('没有待裁决项')
    return int(bool(errors))
def main():
    parser = argparse.ArgumentParser(description="check commit plan against Scripts")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--fill", action="store_true")
    mode.add_argument("--verify", action="store_true")
    mode.add_argument('--exclude', action='append')
    parser.add_argument('--workspace')
    parser.add_argument('--note')
    parser.add_argument("--plan", default=str(PLAN))
    args = parser.parse_args()
    raise SystemExit(check_plan(args))
if __name__ == "__main__":
    main()
