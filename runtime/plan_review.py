import hashlib
from pathlib import Path


def fingerprint(plan, root, rel, status, held):
    path = Path(root) / rel
    key = (plan['task_id'], status, bool(held))
    digest = hashlib.sha256(repr(key).encode())
    if path.is_file():
        with path.open('rb') as stream:
            for chunk in iter(lambda: stream.read(65536), b''):
                digest.update(chunk)
    return digest.hexdigest()


def review(plan, root, rel, status, held, note=None):
    rows = plan.get('reviewed_exclusions', [])
    old = next((row for row in rows if Path(row['workspace_path']) == Path(root)
                and row['path'] == rel), None)
    if not old and note is None:
        return None
    value = fingerprint(plan, root, rel, status, held)
    if note is None:
        return bool(old['note'].strip() and old['fingerprint'] == value)
    if not note.strip():
        raise SystemExit('必须说明排除原因')
    if old:
        rows.remove(old)
    rows.append(dict(workspace_path=root, path=rel, note=note, fingerprint=value))
    plan['reviewed_exclusions'] = rows
