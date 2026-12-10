#!/usr/bin/env python3
"""Draw a captured terminal transcript (command lines + real output) as a terminal-window SVG.

usage: render_svg.py INPUT.txt OUTPUT.svg "window title"
Lines starting with a shell prompt (user@host:...$) are coloured like a prompt,
lines starting with '#' are shown as comments. Long lines are wrapped, nothing is changed or dropped.
"""
import re
import sys
from xml.sax.saxutils import escape

FONT = 13
CHAR_W = 7.83          # Menlo / DejaVu Sans Mono advance at 13px
LINE_H = 17
PAD = 14
BAR = 30
MAX_COLS = 132

PROMPT = re.compile(r'^([\w.-]+@[\w.-]+):(~[^$]*)\$ ?(.*)$')


def wrap(line):
    line = line.expandtabs(8).rstrip('\n')
    if not line:
        return ['']
    return [line[i:i + MAX_COLS] for i in range(0, len(line), MAX_COLS)]


def render(text, title):
    rows = []                       # (kind, text) or ('prompt', (userhost, path, cmd))
    for raw in text.splitlines():
        m = PROMPT.match(raw)
        if m:
            userhost, path, cmd = m.groups()
            first = True
            prefix = len(userhost) + len(path) + 3
            for chunk in wrap(' ' * prefix + cmd):
                if first:
                    rows.append(('prompt', (userhost, path, chunk[prefix:])))
                    first = False
                else:
                    rows.append(('cmd', chunk))
        elif raw.startswith('# '):
            rows.extend(('comment', c) for c in wrap(raw))
        else:
            rows.extend(('out', c) for c in wrap(raw))
    while rows and rows[-1] == ('out', ''):
        rows.pop()

    def width_of(r):
        kind, val = r
        if kind == 'prompt':
            return len(val[0]) + len(val[1]) + 3 + len(val[2])
        return len(val)

    cols = max([60] + [width_of(r) for r in rows])
    w = int(PAD * 2 + cols * CHAR_W) + 2
    h = BAR + PAD * 2 + LINE_H * len(rows)

    out = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">',
           '<style>text{font-family:Menlo,"DejaVu Sans Mono",Consolas,monospace;font-size:%dpx;white-space:pre}'
           '.o{fill:#d6dbe6}.u{fill:#7ee787;font-weight:bold}.p{fill:#79c0ff;font-weight:bold}'
           '.c{fill:#f0f3f9}.k{fill:#8b93a7;font-style:italic}.t{fill:#aab2c5;font-size:12px}</style>' % FONT,
           f'<rect width="{w}" height="{h}" rx="9" fill="#1b1f2a"/>',
           f'<rect width="{w}" height="{BAR}" rx="9" fill="#2c3242"/>',
           f'<rect y="{BAR - 9}" width="{w}" height="9" fill="#2c3242"/>',
           '<circle cx="18" cy="15" r="6" fill="#ff5f57"/><circle cx="38" cy="15" r="6" fill="#febc2e"/>'
           '<circle cx="58" cy="15" r="6" fill="#28c840"/>',
           f'<text x="{w / 2:.0f}" y="19" text-anchor="middle" class="t">{escape(title)}</text>']
    y = BAR + PAD + FONT
    for kind, val in rows:
        if kind == 'prompt':
            userhost, path, cmd = val
            out.append(f'<text x="{PAD}" y="{y}" xml:space="preserve"><tspan class="u">{escape(userhost)}</tspan>'
                       f'<tspan class="o">:</tspan><tspan class="p">{escape(path)}</tspan>'
                       f'<tspan class="o">$ </tspan><tspan class="c">{escape(cmd)}</tspan></text>')
        else:
            cls = {'out': 'o', 'cmd': 'c', 'comment': 'k'}[kind]
            out.append(f'<text x="{PAD}" y="{y}" class="{cls}" xml:space="preserve">{escape(val)}</text>')
        y += LINE_H
    out.append('</svg>')
    return '\n'.join(out) + '\n'


if __name__ == '__main__':
    src, dst, title = sys.argv[1:4]
    with open(src, encoding='utf-8', errors='replace') as f:
        text = f.read()
    with open(dst, 'w', encoding='utf-8') as f:
        f.write(render(text, title))
