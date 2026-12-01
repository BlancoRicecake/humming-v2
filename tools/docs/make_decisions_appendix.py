"""Rebuilds the appendix of docs/work-orders/implementation-vs-work-orders.md:
every "Claude가 정한 것" list of the work-order plan files, copied as written.

Run from the repo root after a plan file's list changes:
    python tools/docs/make_decisions_appendix.py
"""
import io
import re

DOC = 'docs/work-orders/implementation-vs-work-orders.md'
MARK = '<!-- APPENDIX -->'
SPECS = [
    ('WO-01 새 곡 시작하기', 'docs/specs/ui/ui-006-new-song-start.md'),
    ('WO-02 상단 바와 믹서 패널', 'docs/specs/ui/ui-007-top-bar-mixer.md'),
    ('WO-03 편곡 보기', 'docs/specs/ui/ui-008-arrange-view.md'),
    ('WO-04 음 넣는 화면', 'docs/specs/ui/ui-009-edit-view-grid.md'),
    ('WO-05 트랙 종류와 드럼 · 샘플 패드 · 보컬 · 악기 녹음', 'docs/specs/ui/ui-010-track-kinds-and-surfaces.md'),
    ('WO-06 오른쪽 속성 패널', 'docs/specs/ui/ui-011-inspector.md'),
    ('WO-07 내보내기', 'docs/specs/ui/ui-012-desktop-export.md'),
    ('WO-08 저장 표시와 백업', 'docs/specs/ui/ui-013-save-and-backup.md'),
    ('WO-09 구독 · 계정 · 클라우드 자동 백업', 'docs/specs/biz/biz-001-desktop-subscription.md'),
    ('WO-10 문구 옮기기와 단축키 정리', 'docs/specs/ui/ui-014-l10n-and-shortcuts.md'),
    ('추가: 보컬 소리의 품질', 'docs/specs/audio/audio-001-vocal-sound-quality.md'),
    ('추가: 오류 기록', 'docs/specs/ops/ops-001-error-recording.md'),
    ('추가: PC 프로그램은 로그인하고 시작', 'docs/specs/biz/biz-002-desktop-sign-in-first.md'),
    ('추가: 새 버전 알림과 업데이트', 'docs/specs/ops/ops-002-update-notice.md'),
]
HEAD = re.compile(r'^(#{1,6}) (.*)$')


def sections(path):
    """(the heading above, the list's lines) for every "Claude가 정한 것" list."""
    lines = io.open(path, encoding='utf-8').read().replace('\r\n', '\n').split('\n')
    found = []
    parents = {}  # heading level -> the last title seen at that level
    i = 0
    while i < len(lines):
        m = HEAD.match(lines[i])
        if not m:
            i += 1
            continue
        level, title = len(m.group(1)), m.group(2)
        if 'Claude가 정한 것' not in title:
            parents[level] = title
            for deeper in [k for k in parents if k > level]:
                del parents[deeper]
            i += 1
            continue
        # the part of the plan this list belongs to: the heading one step up
        ranks = [k for k in parents if k < level]
        above = parents[max(ranks)] if ranks else ''
        body = []
        i += 1
        while i < len(lines):
            n = HEAD.match(lines[i])
            if n and len(n.group(1)) <= level:
                break
            body.append(lines[i])
            i += 1
        while body and not body[-1].strip():
            body.pop()
        while body and not body[0].strip():
            body.pop(0)
        found.append((above, body))
    return found


def main():
    raw = io.open(DOC, encoding='utf-8', newline='').read()
    eol = '\r\n' if '\r\n' in raw else '\n'
    raw = raw.replace('\r\n', '\n')
    assert raw.count(MARK) == 1, 'the appendix mark'
    head = raw[:raw.index(MARK) + len(MARK)]
    out = [head, '',
           '## 부록: 계획서마다 적어 둔 "Claude가 정한 것" (그대로 옮김)', '',
           '구현할 때 지시서에 적혀 있지 않거나 지시서와 다르게 해야 했던 것을 그때그때 계획서에 적어 둔 목록이에요. '
           '아래는 `tools/docs/make_decisions_appendix.py`가 계획서에서 그대로 옮긴 것이라, 고칠 때는 계획서를 고치고 도구를 다시 돌려요. '
           '목록 안의 "이 회차", "위" 같은 말은 원래 계획서의 자리를 가리켜요.', '']
    total = 0
    for title, path in SPECS:
        found = sections(path)
        out += ['### %s' % title, '', '계획서: `%s`' % path, '']
        if not found:
            out += ['(이 계획서에는 따로 적어 둔 목록이 없어요.)', '']
            continue
        for above, body in found:
            if len(found) > 1 and above:
                out += ['**%s**' % above, '']
            # headings inside a list would break this document's outline
            out += [re.sub(r'^#{1,6} ', '**', line) + ('**' if HEAD.match(line) else '') for line in body]
            out.append('')
            total += sum(1 for line in body if re.match(r'^\d+\. ', line))
    io.open(DOC, 'w', encoding='utf-8', newline='').write('\n'.join(out).rstrip('\n').replace('\n', eol) + eol)
    print('appendix: %d numbered decisions from %d plan files' % (total, len(SPECS)))


main()
