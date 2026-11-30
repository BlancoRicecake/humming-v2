"""Lists (and with --apply removes) ARB keys no Dart code reads.

A key counts as used when `.key` appears (as a whole word) anywhere under
mobile/lib or mobile/test outside lib/l10n/generated (and outside the
generated test/support/long_l10n.dart).

Run from the repo root; after --apply run `flutter gen-l10n` and
tools/l10n/make_long_l10n.py:
    python tools/l10n/unused_keys.py [--apply]
"""
import io
import json
import os
import re
import sys

KO = 'mobile/lib/l10n/app_ko.arb'
EN = 'mobile/lib/l10n/app_en.arb'


def sources():
    text = []
    for root in ('mobile/lib', 'mobile/test', 'mobile/integration_test'):
        for base, _dirs, files in os.walk(root):
            if 'l10n' in base.replace('\\', '/').split('/') and base.replace('\\', '/').endswith('generated'):
                continue
            for name in files:
                # the generated long-text stand-in overrides every key: with
                # it no key would ever look unused
                if name == 'long_l10n.dart' and base.replace('\\', '/').endswith('test/support'):
                    continue
                if name.endswith('.dart'):
                    text.append(io.open(os.path.join(base, name), encoding='utf-8').read())
    return '\n'.join(text)


def main():
    apply = '--apply' in sys.argv
    ko = json.loads(io.open(KO, encoding='utf-8').read())
    keys = [k for k in ko if not k.startswith('@')]
    code = sources()
    words = set(re.findall(r"\.([A-Za-z_][A-Za-z0-9_]*)", code))
    unused = [k for k in keys if k not in words]
    if '--only' in sys.argv:
        only = set(io.open(sys.argv[sys.argv.index('--only') + 1], encoding='utf-8').read().split())
        unused = [k for k in unused if k in only]
    out = io.open(sys.stdout.fileno(), 'w', encoding='utf-8', closefd=False)
    for k in unused:
        out.write('%s\t%s\n' % (k, str(ko[k]).replace('\n', '\\n')[:60]))
    out.write('-- %d of %d keys unused\n' % (len(unused), len(keys)))
    if apply and unused:
        for path in (KO, EN):
            raw = io.open(path, encoding='utf-8', newline='').read()
            eol = '\r\n' if '\r\n' in raw else '\n'
            lines = raw.split(eol)
            keep = []
            for line in lines:
                m = re.match(r'\s*"(@?)([A-Za-z_][A-Za-z0-9_]*)":', line)
                if m and m.group(2) in unused:
                    continue
                keep.append(line)
            text = eol.join(keep)
            # a removed last entry leaves a trailing comma before the brace
            text = re.sub(r",(\s*)\}(\s*)$", r"\1}\2", text)
            json.loads(text)
            io.open(path, 'w', encoding='utf-8', newline='').write(text)
        out.write('removed\n')
    out.flush()


if __name__ == '__main__':
    main()
