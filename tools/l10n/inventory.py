"""Lists hard-coded user-facing text in mobile/lib (outside l10n/):
lines with Hangul in a string literal (not in a comment), and the two-language
helpers (`_ko ?`, `ko ?`, `tr(`). Usage: python inventory.py [count|list [file-substring]]"""
import io
import os
import re
import sys

ROOT = 'mobile/lib'
HANGUL = re.compile(r'[가-힣]')
STR = re.compile(r"""('(?:[^'\\\n]|\\.)*'|"(?:[^"\\\n]|\\.)*")""")
PAIR = re.compile(r"""\b_?ko\s*\?|\btr\(|\bisKo\b|languageCode\s*==\s*'ko'""")


def code_part(line):
    """The line without a trailing // comment (quotes respected, roughly)."""
    out, quote, i = [], None, 0
    while i < len(line):
        c = line[i]
        if quote:
            out.append(c)
            if c == '\\':
                i += 1
                if i < len(line):
                    out.append(line[i])
            elif c == quote:
                quote = None
        else:
            if c in '\'"':
                quote = c
            elif c == '/' and line[i:i + 2] == '//':
                break
            out.append(c)
        i += 1
    return ''.join(out)


def scan():
    found = {}
    for base, _dirs, files in os.walk(ROOT):
        if os.sep + 'l10n' in base or base.endswith('l10n'):
            continue
        for name in files:
            if not name.endswith('.dart'):
                continue
            path = os.path.join(base, name).replace('\\', '/')
            rows = []
            for n, line in enumerate(io.open(path, encoding='utf-8').read().splitlines(), 1):
                code = code_part(line)
                if not code.strip():
                    continue
                hangul = any(HANGUL.search(s) for s in STR.findall(code))
                pair = bool(PAIR.search(code))
                if hangul or pair:
                    rows.append((n, 'H' if hangul else ' ', 'P' if pair else ' ', code.strip()))
            if rows:
                found[path] = rows
    return found


if __name__ == '__main__':
    mode = sys.argv[1] if len(sys.argv) > 1 else 'count'
    found = scan()
    if mode == 'count':
        total = 0
        for path, rows in sorted(found.items(), key=lambda kv: -len(kv[1])):
            h = sum(1 for r in rows if r[1] == 'H')
            print('%4d (hangul %3d)  %s' % (len(rows), h, path))
            total += len(rows)
        print('total', total, 'in', len(found), 'files')
    else:
        want = sys.argv[2] if len(sys.argv) > 2 else ''
        out = io.open(sys.stdout.fileno(), 'w', encoding='utf-8', closefd=False)
        for path, rows in sorted(found.items()):
            if want not in path:
                continue
            out.write('## %s\n' % path)
            for n, h, p, code in rows:
                out.write('%d %s%s %s\n' % (n, h, p, code[:220]))
        out.flush()
