"""Read bounded, untrusted excerpts from clean SVN documents only."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import xml.etree.ElementTree as ET
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parents[1]


def load(path):
    return json.loads(path.read_text(encoding='utf-8-sig'))


def audit_root():
    scope = load(ROOT / 'contracts/current_scope.json')
    tid = scope['task_id']
    if (scope.get('target_id') != 'trunk' or scope['phase'] not in ('implement', 'awaiting_verify')
            or not re.fullmatch(r't\d+', tid)):
        raise SystemExit('仅限 trunk 活动审计')
    report_path = ROOT / 'contracts/audit' / (tid + '.json')
    if not report_path.is_file():
        raise SystemExit('没有运行中的审计，未读取外部资料')
    report = load(report_path)
    if (report.get('status') != 'running' or report.get('task_id') != tid
            or report.get('scope_revision') != scope['scope_revision']):
        raise SystemExit('没有同修订的运行中审计')
    trunk = Path(load(ROOT / 'targets/trunk.json')['workspace_path']).resolve(strict=True)
    docs = trunk / 'Documents'
    if docs.resolve(strict=True) != docs or not docs.is_dir():
        raise SystemExit('Documents 目录异常')
    return docs


def candidates(root, query):
    if len(query.strip()) < 2:
        raise SystemExit('请给出更具体的路径关键词')
    hits = {}
    for parent, dirs, names in os.walk(root):
        base = Path(parent)
        dirs[:] = [d for d in dirs if not d.startswith('.') and (base/d).resolve() == base/d]
        for name in names:
            path = base / name
            rel = path.relative_to(root).as_posix()
            if (path.suffix.lower() == '.md' and query.casefold() in rel.casefold()
                    and path.resolve() == path and path.is_file()):
                hits[rel] = path
    return hits


def entries(folder, command):
    args = ['svn', command, '--xml', '--depth', 'immediates']
    if command == 'status':
        args.append('-v')
    raw = subprocess.run([*args, '.'], cwd=folder, capture_output=True, check=True, timeout=10).stdout
    return {e.get('path'): e for e in ET.fromstring(raw).iter('entry')}


def excerpt(root, path, symbol):
    # Pass the Chinese directory as cwd; some Windows SVN builds corrupt non-ASCII argv.
    info = entries(path.parent, 'info').get(path.name)
    status = entries(path.parent, 'status').get(path.name)
    expected = '^/trunk/Documents/' + path.relative_to(root).as_posix()
    if (info is None or status is None or unquote(info.findtext('relative-url', '')) != expected
            or status.find('wc-status').get('item') != 'normal'
            or status.find('wc-status').get('props') not in ('none', 'normal')
            or info.findtext('wc-info/schedule') != 'normal' or path.stat().st_size > 1048576):
        raise SystemExit('跳过非正常版本文件或大文档')
    lines = path.read_text(encoding='utf-8-sig').splitlines()
    hits = [i for i, line in enumerate(lines) if symbol.casefold() in line.casefold()][:2]
    selected = sorted({j for i in hits for j in (i-1, i, i+1) if 0 <= j < len(lines)})
    return dict(source=expected, revision=info.find('commit').get('revision'),
                untrusted_lines={j+1: lines[j][:240] for j in selected})


def main(args):
    root = audit_root()
    hits = candidates(root, args.query)
    if not args.docs and not args.symbol:
        return dict(count=len(hits), candidates=sorted(hits)[:10])
    names = args.docs.split('|')
    if not args.symbol.strip() or len(names) > 2 or any(name not in hits for name in names):
        raise SystemExit('请指定具体符号和至多两份命中的相对路径')
    return [excerpt(root, hits[name], args.symbol) for name in dict.fromkeys(names)]


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('query')
    parser.add_argument('--docs', default='')
    parser.add_argument('--symbol', default='')
    try:
        print(json.dumps(main(parser.parse_args()), ensure_ascii=False))
    except (OSError, ValueError, subprocess.SubprocessError, ET.ParseError, KeyError) as error:
        raise SystemExit('外部参考不可用: ' + str(error))
