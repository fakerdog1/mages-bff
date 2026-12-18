"""Offline regression tests for the public chat collector (synthetic data only)."""
from pathlib import Path
import json
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from tools.audit import collect as audit


def log(text):
    return ('12/18 16:00:00.123  ' + text + '\r\n').encode()


class AuditTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.folder = Path(temp.name)
        self.log = self.folder / 'WoWChatLog.txt'
        self.db = audit.connect(self.folder / 'public.sqlite3')
        self.addCleanup(self.db.close)

    def poll(self):
        return audit.collect(self.db, self.log, {'myname'})

    def test_channels(self):
        for label, source in [
            ('[2. Trade] Bob Example:', 'trade'), ('[1. General] Bob Example:', 'general'),
            ('[4. Trade (Local)] Bob Example:', 'trade'), ('[5. Trade (Services)] Bob Example:', 'trade'),
            ('Bob Example yells:', 'yell'), ('Bob Example says:', 'say'),
            ('[2. Trade - City] Bob-Realm:', 'trade'), ('[1. Général - Forgefer] [Bob] :', 'general'),
            ('[3. LocalDefense - Westfall] Bob:', 'other'), ('[4. LookingForGroup] Bob:', 'lfg'),
            ('Bob yells:', 'yell'), ('[Bob] crie :', 'yell'), ('Élise dit :', 'say'),
            ('|Hplayer:Bob-Realm:0|h[Bob]|h says:', 'say')]:
            self.assertEqual(audit.public_line(log(label + ' hey'), set())[1:], (source, 'hey'))
        raw = ('12/18/2026 16:00:00.123+2  |Hchannel:CHANNEL:2|h[2. Trade]|h '
               '|Hplayer:Bob:55|h[Bob]|h: |Hplayer:Someone:2|h[Someone]|h LF '
               '|cffff8000|Htrade:Player-123:8|h[Enchanting]|h|r').encode()
        self.assertEqual(audit.public_line(raw, set())[1:], ('trade', '[player] LF [Enchanting]'))

    def test_exclusions(self):
        lines = ['Bob Example whispers:', 'To Bob Example:', 'Myname Example says:', '[1. General] Myname Example:',
                 '[7. Trade (Friends)] Bob Example:', '[Guild] Bob Example:', 'Bob whispers:', 'To Bob:', '[Guild] Bob:', '[Party] Bob:', '[Raid] Bob:',
                 '[7. Trade - Friends] Bob:', '[5. MyTrade] Bob:', '[4. Custom] Bob:', '[1. Trade] Myname:',
                 'Myname-Realm says:', '|Hchannel:GUILD|h[Guild]|h Bob:', 'Bob:', 'Bob shouts:']
        self.log.write_bytes(b''.join(log(x + ' [2. Trade] Bob: secret') for x in lines))
        self.assertEqual(self.poll(), (len(lines), 0))
        self.assertNotIn(b'secret', (self.folder / 'public.sqlite3').read_bytes())

    def test_restart_partial_and_replacement(self):
        one = log('Bob says: LF portal to SW')
        self.log.write_bytes(one + one[:-5])
        self.assertEqual(self.poll(), (1, 1))
        self.db.close()
        self.db = audit.connect(self.folder / 'public.sqlite3')
        self.addCleanup(self.db.close)
        self.assertEqual(self.poll(), (0, 0))
        with self.log.open('ab') as out:
            out.write(one[-5:])
        self.assertEqual(self.poll(), (1, 1))
        self.log.write_bytes(log('[2. Trade] Bob: WTB mage water 2g') * 3)
        self.assertEqual(self.poll(), (3, 3))
        self.log.write_bytes(log('Bob says: hello'))
        self.assertEqual(self.poll(), (1, 1))
        archive = self.folder / 'public.jsonl'
        audit.export(self.db, archive)
        rows = [json.loads(row) for row in archive.read_text().splitlines()]
        self.assertEqual(len(rows), 6)
        self.assertEqual([r['matches'][0]['service'] for r in rows[:-1]], ['portal']*2 + ['water']*3)
        self.assertEqual(rows[-1]['result'], 'none')
        self.assertNotIn('Bob', archive.read_text())

    def test_failure_does_not_skip(self):
        self.log.write_bytes(log('Bob says: hey'))
        with patch.object(audit, 'replay', side_effect=RuntimeError):
            with self.assertRaises(RuntimeError):
                self.poll()
        self.assertEqual(self.poll(), (1, 1))
        self.assertEqual(self.poll(), (0, 0))

    def test_bounded_and_continuous(self):
        self.log.write_bytes(log('Bob says: hey') * 5001)
        self.assertEqual([self.poll()[1] for _ in range(21)], [250] * 20 + [1])
        self.assertEqual(self.poll(), (0, 0))

    def test_replay(self):
        rows = audit.replay(['LF [Enchanting: Enchant Bracer - Superior Agility]',
                             'LF greater agility bracers enchant', 'LF cook', 'LF BS for [Sageblade]. My mats + tg',
                             'Free [Enchanting] tips what you want', 'need a rogue to open lockboxes pls'])
        matches = [json.loads(r[1]) for r in rows]
        self.assertEqual([m[0]['item'] for m in matches[:2]], ['bracer:agility:superior', 'bracer:agility:greater'])
        self.assertEqual([m[0]['service'] if m else None for m in matches[2:]],
                         ['cooking', 'blacksmithing', None, 'lockbox'])


if __name__ == '__main__':
    unittest.main()
