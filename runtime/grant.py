import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
OWNER = os.getenv('CODEX_THREAD_ID') or os.getenv('ET81_SESSION_ID')


def read(path):
    return json.loads(path.read_text(encoding='utf-8-sig'))


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def paths(scope, base):
    result = []
    for name in scope['write_paths']:
        p = (base / name).resolve()
        require(p.is_relative_to(base) and p != base and not p.is_dir(), f'not a target file: {name}')
        require(not set(p.relative_to(base).as_posix().lower().split('/')) &
                {'library', 'bundles', 'res', 'obj', 'bin', '.svn'}, f'restricted: {name}')
        result.append(str(p))
    require(result, 'empty write_paths')
    return sorted(set(result))


def fingerprint(scope, base, files):
    data = [base.as_posix(), files, *[scope.get(k) for k in (
        'task_id', 'scope_revision', 'target_id', 'profile_id', 'profile_menu',
        'route', 'edit_ops', 'svn_update', 'plan')]]
    return hashlib.sha256(json.dumps(data, sort_keys=True).encode()).hexdigest()


def status(p):
    if not p.parent.exists():
        return 'absent'
    raw = subprocess.check_output(['svn', 'status', '--xml', '--verbose', '--no-ignore',
                                   '--depth', 'empty', '--', p.name + '@'], cwd=p.parent)
    s = ET.fromstring(raw).find('.//wc-status')
    if s is None:
        require(not p.exists(), f'unknown status: {p}')
        return 'absent'
    require(s.get('tree-conflicted') != 'true' and s.get('props') in ('none', 'normal')
            and s.get('switched') != 'true', f'check SVN state: {p}')
    return s.get('item')


def sync(files, state, save, scope):
    done = state.setdefault('updated', [])
    baseline = state.get('baseline', [])
    for name in files:
        if name in done or name in baseline:
            continue
        p = Path(name)
        kind = status(p)
        if kind in ('unversioned', 'ignored', 'added', 'absent'):
            require(kind != 'absent' or 'add_file' in scope.get('edit_ops', []), f'missing: {p}')
            continue
        # 本地已改也更新：仓库没再改这个文件时 SVN 只推版本并保留本地内容；两边都改过则合并。冲突不自动选边，留给用户处理。
        require(kind in ('normal', 'modified'), f'check ownership/status {kind}: {p}')
        subprocess.run(['svn', 'update', '--non-interactive', '--depth', 'empty', '--', p.name + '@'],
                       cwd=p.parent, check=True, stdout=sys.stderr)
        after = status(p)
        require(after in ('normal', 'modified'), f'check after update {after}: {p}')
        done.append(name)
        save()


def run(action, expected=None):
    card = ROOT / 'contracts/current_scope.json'
    s = read(card)
    task = s['task_id']
    require(task.isalnum(), 'invalid task')
    folder = ROOT / '.et81-local'
    folder.mkdir(exist_ok=True)
    file = folder / (task + '.json')
    with (folder / 'grant.lock').open('a+b') as lock:
        import msvcrt
        lock.seek(0)
        msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
        state = read(file) if file.exists() else {}

        def save():
            tmp = file.with_suffix('.tmp')
            tmp.write_text(json.dumps(state, ensure_ascii=False, indent=2), encoding='utf8')
            tmp.replace(file)

        if action == 'close':
            if state:
                state.update(grant=None, owner=None, legacy=None)
                save()
            return
        require(s['phase'] in ('implement', 'awaiting_verify','discovery','awaiting_scope'), 'inactive')
        base = Path(read(ROOT / 'targets' / (s['target_id'] + '.json'))['workspace_path']).resolve(strict=True)
        files = paths(s, base)
        key = fingerprint(s, base, files)
        policy = s.get('svn_update')
        require(policy in ('done', 'skipped'), 'choose SVN update first')
        if action == 'baseline':
            require(not state and expected == task and policy == 'done' and s['phase'] == 'implement', 'not legacy')
            state.update(baseline=files, legacy=key)
            save()
            return
        audit = ROOT / 'contracts/audit' / (task + '.json')
        if audit.exists():
            report = read(audit)
            require(report['status'] == 'ready' and (action == 'begin' or report.get('land') == 'open'), 'audit locked')
        if action == 'refresh':
            require(expected == task and policy == 'done' and state.get('owner') in (None, OWNER), 'refresh refused')
            for field in ('updated', 'baseline'):
                state[field] = [p for p in state.get(field, []) if p not in files]
            state.update(grant=None, legacy=None)
            save()
            return
        if action == 'guard' and state.get('legacy') == key:
            return
        if action in ('continue','guard'):
            require(s['phase'] in ('implement','awaiting_verify') and state.get('grant') == key, 'new /implement required')
        if action in ('begin','continue'):
            require(OWNER, 'set unique ET81_SESSION_ID for this window')
            require(not state.get('owner') or state['owner'] == OWNER, 'other window owns implementation; release first')
            state.update(grant=None, legacy=None, owner=OWNER)
            save()
            if policy == 'done':
                sync(files, state, save, s)
            require(read(card) == s, 'scope changed during preparation')
            state['grant'] = key
            save()
        elif action == 'release':
            require(OWNER and state.get('owner') == OWNER, 'not owner')
            state['owner'] = None
            save()
        else:
            require(action == 'guard' and OWNER and state.get('owner') == OWNER, 'run continue-implement first')


if __name__ == '__main__':
    try:
        run(*sys.argv[1:])
    except Exception as exc:
        print(str(exc), file=sys.stderr)
        sys.exit(1)
