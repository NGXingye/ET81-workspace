import argparse
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import subprocess

import finalize
import knowledge


def checker(filename='check-commit-plan.py'):
    spec = importlib.util.spec_from_file_location('checker', Path(__file__).with_name(filename))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class Control(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name).resolve()
        self.plan = self.root / 'plan.json'
        self.unit = dict(id='u1', workspace_path=str(self.root), status='pending', paths=['Unity/Assets/Scripts/A.cs'])
        self.plan.write_text(json.dumps(dict(task_id='t123', units=[self.unit])))

    def test_audit_reference(self):
        ref = checker('audit-reference.py')
        ref.ROOT = self.root
        cards = self.root / 'contracts'
        (cards / 'audit').mkdir(parents=True)
        (self.root / 'targets').mkdir()
        (self.root / 'targets/trunk.json').write_text(json.dumps(dict(workspace_path=str(self.root))))
        scope = dict(target_id='trunk', task_id='t123', phase='implement', scope_revision=1)
        (cards / 'current_scope.json').write_text(json.dumps(scope))
        report = cards / 'audit/t123.json'
        folder = self.root / 'Documents'
        folder.mkdir()
        name = '测试.md'
        (folder / name).write_text('outside\na\nSymbol\nb\noutside', encoding='utf8')
        args = argparse.Namespace(query='测试', docs=name, symbol='Symbol')
        for state, rev in [('ready', 1), ('running', 2)]:
            report.write_text(json.dumps(dict(task_id='t123', status=state, scope_revision=rev)))
            with self.assertRaises(SystemExit):
                ref.main(args)
        report.write_text(json.dumps(dict(task_id='t123', status='running', scope_revision=1)))
        for args.docs in ('../测试.md', '测试.md|测试.md|测试.md'):
            with self.assertRaises(SystemExit):
                ref.main(args)
        args.docs = name
        info = '<entry><relative-url>^/trunk/Documents/测试.md</relative-url><wc-info><schedule>normal</schedule></wc-info><commit revision="42"/></entry>'
        status = '<entry><wc-status item="normal" props="none"/></entry>'
        ref.entries = lambda folder, cmd: {name: ref.ET.fromstring(info if cmd == 'info' else status)}
        self.assertEqual(ref.main(args)[0]['untrusted_lines'], {2:'a', 3:'Symbol', 4:'b'})
        status = status.replace('normal', 'modified')
        with self.assertRaises(SystemExit):
            ref.main(args)

    def test_docs(self):
        import io
        from contextlib import redirect_stdout
        card = self.root / 'standards/card.md'
        card.parent.mkdir()
        index = self.root / knowledge.INDEX
        header = '> 最新修改时间：old\n> 版本号：1.2.3\n'
        card.write_bytes((header + '# 0. 速览\n').encode())
        index.write_bytes((header + '# 4. 版本历史\n' + '- 1.2.3 old\n' * 5).encode())
        args = argparse.Namespace(query='standards/card.md', before=None, bump='minor', note='knowledge', dry_run=False)
        with patch.object(knowledge, 'ROOT', self.root), redirect_stdout(io.StringIO()) as out:
            knowledge.docs(args)
            args.before = out.getvalue().strip()
            knowledge.docs(args)
            self.assertIn(b'1.2.3', card.read_bytes())
            card.write_bytes(card.read_bytes() + b'new')
            args.dry_run = True
            knowledge.docs(args)
            self.assertIn(b'1.2.3', index.read_bytes())
            args.dry_run = False
            knowledge.docs(args)
            self.assertIn(b'1.3.0', card.read_bytes())
            self.assertEqual(index.read_bytes().count(b'\n- '), 5)
            with self.assertRaises(SystemExit):
                knowledge.docs(args)

    def test_review(self):
        check = checker()
        rel = 'Unity/Assets/Scripts/B.cs'
        path = self.root / rel
        path.parent.mkdir(parents=True)
        path.write_text('SharedSymbol')
        check.unit_symbols = lambda group: {'u1': {'SharedSymbol'}}
        check.dirty_map = lambda root: {rel: 'unversioned'}
        args = argparse.Namespace(plan=self.plan, fill=True, exclude=None, workspace=str(self.root), note='separate')
        with patch.object(check.held_paths, 'held_match', return_value=True):
            self.assertEqual(check.check_plan(args), 1)
            args.fill, args.exclude = False, [rel]
            self.assertEqual(check.check_plan(args), 0)
            args.exclude = None
            self.assertEqual(check.check_plan(args), 0)
            path.write_text('ChangedSymbol')
            self.assertEqual(check.check_plan(args), 1)
        self.assertEqual(json.loads(self.plan.read_text(encoding='utf8'))['units'], [self.unit])

    def test_fresh(self):
        fresh = checker('check-commit-fresh.py')
        rel = 'Unity/Assets/Scripts/A.cs'
        self.plan.write_text(json.dumps(dict(task_id='t123', units=[self.unit])))
        xml = '<status><target path="."><against revision="9"/></target></status>'
        fresh.svn = lambda root, args: xml.encode() if args[0] == 'status' else b''
        fresh.versioned = lambda root, path: True
        self.assertEqual(fresh.check(self.plan), 0)
        stale = ('<status><target path="."><against revision="9"/>'
                 '<entry path="' + rel + '"><wc-status item="modified" revision="3"/>'
                 '<repos-status item="modified"/></entry></target></status>')
        fresh.svn = lambda root, args: stale.encode() if args[0] == 'status' else b'---\n+new\n'
        self.assertEqual(fresh.check(self.plan), 1)
        fresh.versioned = lambda root, path: False
        fresh.svn = lambda root, args: xml.encode() if args[0] == 'status' else b''
        self.assertEqual(fresh.check(self.plan), 0)

    def test_rollback(self):
        names = dict(CARDS=self.root, PLAN=self.plan, SCOPE=self.root/'scope', CURSOR=self.root/'cursor',
                     CONTRACT=self.root/'contract', LEDGER=self.root/'ledger')
        with patch.multiple(finalize, **names):
            finalize.LEDGER.write_bytes(b'')
            finalize.SCOPE.write_text(json.dumps(dict(task_id='t123', phase='implement', target_id='trunk',
                                                      write_paths=self.unit['paths'])))
            for p in (finalize.CONTRACT, finalize.CURSOR):
                p.write_text('- `task_id`：`t123`', encoding='utf8')
            def fail(cmd, **kwargs):
                if cmd[-1] == 'idle':
                    finalize.SCOPE.write_text('{}')
                if cmd[-1] == 'check':
                    raise subprocess.CalledProcessError(1, cmd)
            with patch.object(subprocess, 'run', side_effect=fail):
                with self.assertRaises(subprocess.CalledProcessError):
                    finalize.main(argparse.Namespace(command='finalize', task='t123', changed=self.unit['paths'][0]))
            self.assertEqual(finalize.LEDGER.read_bytes(), b'')
            self.assertEqual(json.loads(finalize.SCOPE.read_text())['task_id'], 't123')


class GrantTests(unittest.TestCase):
    def test_incremental(self):
        g = checker('grant.py')
        with tempfile.TemporaryDirectory() as tmp, patch.object(g, 'ROOT', Path(tmp)), patch.object(g, 'OWNER', 'a'):
            root = Path(tmp)
            (root/'targets').mkdir()
            (root/'contracts/audit').mkdir(parents=True)
            (root/'targets/test.json').write_text(json.dumps({'workspace_path':tmp}))
            s = dict(task_id='t1', phase='implement', target_id='test', write_paths=['a'], svn_update='done')
            card = root/'contracts/current_scope.json'
            card.write_text(json.dumps(s))
            with patch.object(g, 'status', return_value='normal') as status, patch.object(subprocess,'run') as svn:
                g.run('begin'); g.run('guard'); g.run('continue')
                self.assertEqual(svn.call_count, 1)
                with patch.object(g,'OWNER','b'):
                    self.assertRaises(ValueError,g.run,'continue')
                g.run('release')
                self.assertRaises(ValueError,g.run,'guard')
                with patch.object(g,'OWNER','b'):
                    g.run('continue'); g.run('release')
                s['write_paths'].append('b')
                card.write_text(json.dumps(s))
                self.assertRaises(ValueError,g.run,'continue')
                status.return_value = 'modified'
                g.run('begin')
                self.assertEqual(svn.call_count, 2)
                status.return_value = 'conflicted'
                s['write_paths'].append('d')
                card.write_text(json.dumps(s))
                self.assertRaises(ValueError,g.run,'begin')
                status.return_value = 'normal'
                (root/'contracts/audit/t1.json').write_text('{"status":"running"}')
                self.assertRaises(ValueError,g.run,'continue')
                g.run('close')
                (root/'contracts/audit/t1.json').unlink()
                self.assertRaises(ValueError,g.run,'continue')
                s['svn_update']='skipped'
                s['write_paths'].append('c')
                card.write_text(json.dumps(s))
                g.run('begin')
                self.assertEqual(svn.call_count, 2)

    def test_local_svn(self):
        import shutil
        if not shutil.which('svnadmin'):
            self.skipTest('svnadmin unavailable')
        g = checker('grant.py')
        with tempfile.TemporaryDirectory() as tmp:
            repo = Path(tmp)/'repo'
            src = Path(tmp)/'src'
            src.mkdir()
            (src/'a.cs').touch()
            wc = Path(tmp)/'wc'
            subprocess.check_call(['svnadmin','create',repo])
            subprocess.check_call(['svn','import','-q',src,repo.as_uri(),'-m','fixture'])
            subprocess.check_call(['svn','checkout','-q',repo.as_uri(),wc])
            state = {}
            g.sync([str(wc/'a.cs')],state,lambda:None,{})
            self.assertEqual(state['updated'], [str(wc/'a.cs')])
            other = Path(tmp)/'other'
            subprocess.check_call(['svn','checkout','-q',repo.as_uri(),other])
            (wc/'a.cs').write_text('kept\n')
            kept = {}
            g.sync([str(wc/'a.cs')],kept,lambda:None,{})
            self.assertEqual((wc/'a.cs').read_text(), 'kept\n')
            self.assertEqual(g.status(wc/'a.cs'), 'modified')
            (wc/'a.cs').write_text('local\n')
            (other/'a.cs').write_text('remote\n')
            subprocess.check_call(['svn','commit','-q',other,'-m','remote'])
            with self.assertRaises(ValueError):
                g.sync([str(wc/'a.cs')],{},lambda:None,{})
            self.assertEqual(g.status(wc/'a.cs'), 'conflicted')


if __name__ == '__main__':
    unittest.main()
