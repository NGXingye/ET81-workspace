import argparse
import datetime as dt
import hashlib
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
INDEX = 'standards/_index.md'
HEADER = re.compile(r'^> 最新修改时间：[^\n]+\n> 版本号：(\d+)\.(\d+)\.(\d+)\n')
HISTORY = re.compile(r'^# \d+\. 版本历史 *$', re.M)
LINK = re.compile(r'^- .*?\]\(\./([\w-]+\.md)\).*?关键词：(.*)$', re.M)


def section(text, number):
    match = re.search(rf'^# {number}\. .*?(?=^# |\Z)', text, re.M | re.S)
    return match.group().strip() if match else ''


def context(query):
    index = (ROOT / INDEX).read_text(encoding='utf-8-sig')
    ranked = []
    for name, words in LINK.findall(index):
        terms = set(re.split(r'[、，,。；;\s]+', words.casefold())) | {Path(name).stem.casefold()}
        hits = [term for term in terms if term and term in query.casefold()]
        if hits:
            ranked.append((sum(len(term) for term in hits), name))
    if not ranked:
        print('无精确命中，请按 standards/_index.md 手动路由。')
    for _, name in sorted(ranked, reverse=True)[:2]:
        path = ROOT / 'standards' / name
        text = path.read_text(encoding='utf-8-sig')
        print('standards/' + name, section(text, 0), section(text, 2), sep='\n')
    print(section(index, 3))


def digest(text):
    return hashlib.sha256(text.encode()).hexdigest()[:24]


def parse(text):
    header = HEADER.match(text)
    if not header:
        raise SystemExit('文档缺少标准时间或版本号')
    history = HISTORY.search(text)
    metadata = header.group() + (text[history.start():].rstrip('\n') if history else '')
    return header, history, digest(metadata), digest(text[header.end():history.start() if history else None])


def update(text, bump, note, stamp, card, new):
    header, history, _, _ = parse(text)
    version = list(map(int, header.groups()))
    if new:
        version = [1, 0, 0]
    elif bump != 'time':
        pos = ['major', 'minor', 'patch'].index(bump)
        version[pos] += 1
        version[pos+1:] = [0] * (2-pos)
    number = '.'.join(map(str, version))
    if bump != 'time' and not card:
        if not history or not note.strip() or len(note.splitlines()) != 1:
            raise SystemExit('升版需要版本历史节及单行 -Note')
        rows = [line for line in text[history.end():].splitlines() if line.strip()]
        if any(not re.match(r'^- \d+\.\d+\.\d+', line) for line in rows):
            raise SystemExit('历史格式异常，拒绝截断')
        row = f'- {number}（{stamp[:10]}）：{note.strip()}'
        text = text[:history.end()] + '\n\n' + '\n'.join([row] + rows[:4]) + '\n'
    return f'> 最新修改时间：{stamp} UTC+8\n> 版本号：{number}\n' + text[header.end():]


def docs(args):
    names = sorted(set(args.query.replace('\\', '/').split('|')))
    cards = {n for n in names if re.fullmatch(r'standards/[\w-]+\.md', n) and n != INDEX}
    if cards and INDEX not in names:
        names.append(INDEX)
    raw, texts, tokens = {}, {}, [digest('|'.join(names))]
    for name in names:
        path = ROOT / name
        if not re.fullmatch(r'(?:(?:standards|global_rules|\.cursor/commands)/[\w-]+|runtime/_index|AGENTS|project_index)\.md', name) or path.resolve() != path:
            raise SystemExit('非受支持的文档: ' + name)
        if not path.exists() and name in cards and not args.before:
            tokens.append('new')
            continue
        raw[name] = path.read_bytes()
        texts[name] = raw[name].decode('utf-8-sig').replace('\r\n', '\n')
        _, _, meta, body = parse(texts[name])
        tokens.append(meta + body)
    if not args.before:
        print('.'.join(tokens))
        return
    old = args.before.split('.')
    if len(old) != len(tokens) or old[0] != tokens[0]:
        raise SystemExit('基线路径不匹配')
    changes = {}
    stamp = dt.datetime.now(dt.timezone(dt.timedelta(hours=8))).strftime('%Y-%m-%d %H:%M')
    for name, prior, current in zip(names, old[1:], tokens[1:]):
        if prior != 'new' and prior[:24] != current[:24]:
            raise SystemExit('版头或历史已变化，请重新核对: ' + name)
        if prior != current:
            changes[name] = prior == 'new'
    if cards.intersection(changes) and args.bump != 'time':
        changes[INDEX] = False
    output = {}
    for name, new in changes.items():
        text = update(texts[name], args.bump, args.note, stamp, name in cards, new)
        if b'\r\n' in raw[name]:
            text = text.replace('\n', '\r\n')
        output[name] = text.encode('utf-8-sig' if raw[name].startswith(b'\xef\xbb\xbf') else 'utf8')
        print(name, text.splitlines()[1])
    if args.dry_run:
        return
    written = []
    try:
        for name, data in output.items():
            path = ROOT / name
            if path.read_bytes() != raw[name]:
                raise SystemExit('文档并发变化: ' + name)
            written.append(name)
            path.write_bytes(data)
    except BaseException:
        for name in written:
            (ROOT / name).write_bytes(raw[name])
        raise


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('command', choices=['docs', 'context'])
    parser.add_argument('query')
    parser.add_argument('--before')
    parser.add_argument('--note', default='')
    parser.add_argument('--bump', choices=['major', 'minor', 'patch', 'time'], default='minor')
    parser.add_argument('--dry-run', action='store_true')
    options = parser.parse_args()
    context(options.query) if options.command == 'context' else docs(options)
