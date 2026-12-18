"""Validate the active task, then publish the ledger and idle state together."""
import argparse
import datetime
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
CARDS = ROOT / 'contracts'
LEDGER = ROOT / 'standards/records/task_outcomes.jsonl'
PLAN = CARDS / 'commit_plan.json'
SCOPE = CARDS / 'current_scope.json'
CURSOR = ROOT / 'project_cursor.md'
CONTRACT = CARDS / 'current.md'


def read(path):
    return path.read_text(encoding='utf-8-sig')


def fields(path):
    return dict(re.findall(r'^- `([^`]+)`：`([^`]*)`', read(path), re.M))


def replace(path, data):
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as stream:
        stream.write(data)
    os.replace(stream.name, path)


def main(args):
    scope = json.loads(read(SCOPE))
    tid = scope['task_id']
    plan = json.loads(read(PLAN))
    cursor, contract = fields(CURSOR), fields(CONTRACT)
    rows = [json.loads(line) for line in read(LEDGER).splitlines() if line.strip()]
    existing = [row for row in rows if row['task_id'] == (args.task or tid)]
    pending = [u['id'] for u in plan['units'] if u['status'] != 'committed']
    if args.command == 'diagnose':
        print(json.dumps(dict(task_id=tid, phase=scope['phase'], cursor_task=cursor.get('task_id'),
                              contract_task=contract.get('task_id'), profile=scope.get('profile_id'),
                              active_profile=cursor.get('active_profile'), recorded=len(existing),
                              plan_task=plan['task_id'], pending=pending,
                              interrupted=bool(existing and tid != 'none')), indent=2))
        return
    if not re.fullmatch(r't\d+', args.task or ''):
        raise SystemExit('finalize requires a task id')
    if tid != cursor.get('task_id') or tid != contract.get('task_id'):
        raise SystemExit('task pointers disagree')
    if tid == 'none' and scope['phase'] == 'idle' and len(existing) == 1:
        print('{"ok":true,"already_idle":true}')
        return
    if args.task != tid or plan['task_id'] not in ('none', tid) or len(existing) > 1:
        raise SystemExit('task or ledger mismatch')
    audit = CARDS / 'audit' / (tid + '.json')
    if audit.exists() and json.loads(read(audit)).get('status') == 'running':
        raise SystemExit('audit still running')
    if plan['units'] and plan['task_id'] != tid:
        raise SystemExit('units without matching task')
    if any(u['status'] not in ('committed', 'pending') for u in plan['units']):
        raise SystemExit('unknown unit status')
    if pending:
        subprocess.run([sys.executable, '-X', 'utf8', str(ROOT / 'runtime/check-commit-plan.py'), '--verify'],
                       check=True, stdout=sys.stderr)
    if not args.changed and not existing:
        raise SystemExit('specify -Changed "path1|path2" or -Changed none for analysis only')
    paths = (existing[0]['changed_paths'] if not args.changed else
             [] if args.changed == 'none' else args.changed.split('|'))
    if len(set(paths)) != len(paths) or not set(paths) <= set(scope.get('write_paths', [])):
        raise SystemExit('changed paths must be unique and in scope')
    targets = [scope['target_id']] if paths else []
    if existing and (existing[0]['changed_targets'] != targets or existing[0]['changed_paths'] != paths):
        raise SystemExit('existing ledger does not match; refusing overwrite')
    if not paths and plan['units']:
        raise SystemExit('analysis-only outcome cannot have units')
    files = [SCOPE, CURSOR, CONTRACT, PLAN, LEDGER, CARDS / 'candidates/_index.md', audit, audit.with_suffix('.diff')]
    before = {p: p.read_bytes() if p.exists() else None for p in files}
    try:
        if not existing:
            row = dict(task_id=tid, changed_targets=targets, changed_paths=paths,
                       recorded_at=datetime.date.today().isoformat())
            line = json.dumps(row, ensure_ascii=False, separators=(',', ':')).encode()
            replace(LEDGER, before[LEDGER].rstrip(b'\r\n') + (b'\n' if rows else b'') + line + b'\n')
        ps = ['powershell', '-NoProfile', '-File', str(ROOT / 'runtime/etctl.ps1')]
        idle = subprocess.run([*ps, 'idle'], check=True, stdout=subprocess.PIPE)
        subprocess.run([*ps, 'check'], check=True, stdout=sys.stderr)
        sys.stdout.buffer.write(idle.stdout)
    except BaseException:
        for path, data in before.items():
            if data is not None and (not path.exists() or path.read_bytes() != data):
                replace(path, data)
        raise


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('command', choices=['diagnose', 'finalize'])
    parser.add_argument('task', nargs='?')
    parser.add_argument('changed', nargs='?')
    try:
        main(parser.parse_args())
    except subprocess.CalledProcessError as exc:
        raise SystemExit(exc.returncode)
