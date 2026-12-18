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


def checker():
    spec = importlib.util.spec_from_file_location('checker', Path(__file__).with_name('check-commit-plan.py'))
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


if __name__ == '__main__':
    unittest.main()
