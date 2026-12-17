"""Lleva radios, sombras y elevaciones sueltos a las escalas del sistema de diseño.

- BorderRadius.circular(N) / Radius.circular(N)  -> AppRadius.xs|sm|md|lg|xl|full
- boxShadow: [BoxShadow(... negro ...)]          -> AppShadow.sm|md|lg
- elevation: N (Material)                          -> AppElevation.none|sm|md|lg

Uso, desde la raíz del repo:  python3 demo-tools/diseno/formas.py [archivos...]
Sin archivos recorre lib/ (menos lib/demo, el tema, PDF/Excel). Es idempotente.
Las clases que dibujan (CustomPainter) no se tocan. Las sombras de color (brillos de la
marca, la llama de la racha) y las listas con varias sombras se dejan y se
listan al final para revisarlas a mano.
"""
import re, os, sys, collections

st = collections.Counter()
skipped = []


def radius_tok(v):
    if v <= 5: return 'AppRadius.xs'
    if v <= 9: return 'AppRadius.sm'
    if v <= 14: return 'AppRadius.md'
    if v <= 18: return 'AppRadius.lg'
    if v <= 40: return 'AppRadius.xl'
    return 'AppRadius.full'


def elev_tok(v):
    if v == 0: return 'AppElevation.none'
    if v <= 1: return 'AppElevation.sm'
    if v <= 4: return 'AppElevation.md'
    return 'AppElevation.lg'


NUM = r'(\d+(?:\.\d+)?)'


def radii(s):
    def r(m):
        st['radius'] += 1
        return f'{m.group(1)}({radius_tok(float(m.group(2)))})'
    return re.sub(r'\b(BorderRadius\.circular|Radius\.circular)\(\s*' + NUM + r'\s*\)', r, s)


def elevations(s):
    def r(m):
        st['elevation'] += 1
        return m.group(1) + elev_tok(float(m.group(2)))
    return re.sub(r'(\belevation:\s*)' + NUM + r'(?![\w.])', r, s)


def balanced(s, i):
    d = 0
    for j in range(i, len(s)):
        if s[j] == '(': d += 1
        elif s[j] == ')':
            d -= 1
            if d == 0: return j
    return -1


BLACKISH = re.compile(r'AppColors\.shadow|AppColors\.shadowOf|Color\.fromRGBO\(\s*0\s*,\s*0\s*,\s*0|Colors\.black|Color\(0x[0-9A-Fa-f]{2}000000\)|AppColors\.primary10|AppColors\.border\b|AppColors\.surfaceVariant')


def alpha_of(args):
    m = re.search(r'alpha:\s*([\d.]+)', args) or re.search(r'fromRGBO\([^)]*,\s*([\d.]+)\s*\)', args) \
        or re.search(r'withOpacity\(\s*([\d.]+)', args)
    if m: return float(m.group(1))
    m = re.search(r'Color\(0x([0-9A-Fa-f]{2})000000\)', args)
    if m: return int(m.group(1), 16) / 255
    m = re.search(r'withAlpha\(\s*(\d+)', args)
    if m: return int(m.group(1)) / 255
    return 0.05


def shadow_tok(args):
    blur = re.search(r'blurRadius:\s*([\d.]+)', args)
    blur = float(blur.group(1)) if blur else 0
    if blur >= 16: return 'AppShadow.lg'
    if alpha_of(args) <= 0.06 or blur <= 6: return 'AppShadow.sm'
    return 'AppShadow.md'


LIST = re.compile(r'(const\s+)?\[\s*(const\s+)?BoxShadow\(')


def shadows(s, path):
    out = []; i = 0
    while True:
        m = LIST.search(s, i)
        if not m: out.append(s[i:]); break
        open_paren = m.end() - 1
        e = balanced(s, open_paren)
        tail = re.match(r'\s*,?\s*\]', s[e + 1:])
        args = s[open_paren + 1:e]
        line = s.count('\n', 0, m.start()) + 1
        if not tail:
            skipped.append(f'{path}:{line} varias sombras'); out.append(s[i:m.end()]); i = m.end(); continue
        if not BLACKISH.search(args):
            skipped.append(f'{path}:{line} sombra de color: {" ".join(args.split())[:70]}')
            out.append(s[i:m.end()]); i = m.end(); continue
        out.append(s[i:m.start()]); out.append(shadow_tok(args)); st['shadow'] += 1
        i = e + 1 + tail.end()
    return ''.join(out)


def painter_spans(s):
    """Rangos de las clases que dibujan (CustomPainter): ahí no se toca nada."""
    spans = []
    for m in re.finditer(r'class\s+\w+\s+extends\s+CustomPainter[^{]*\{', s):
        d = 0
        for j in range(m.end() - 1, len(s)):
            if s[j] == '{': d += 1
            elif s[j] == '}':
                d -= 1
                if d == 0: spans.append((m.start(), j + 1)); break
    return spans


def outside_painters(s, fn):
    out = []; i = 0
    for a, b in painter_spans(s):
        out.append(fn(s[i:a])); out.append(s[a:b]); i = b
    out.append(fn(s[i:]))
    return ''.join(out)


def add_import(s):
    if 'app_dimens.dart' in s or not re.search(r'AppRadius\.|AppElevation\.', s): s2 = s
    else:
        m = re.search(r"^import '([^']*)app_colors\.dart';\n", s, re.M)
        line = f"import '{m.group(1)}app_dimens.dart';\n" if m else \
            "import 'package:boccia_coaching_app/core/theme/app_dimens.dart';\n"
        imps = list(re.finditer(r'^import [^\n]*;\n', s, re.M))
        s2 = line + s if not imps else s[:imps[-1].end()] + line + s[imps[-1].end():]
    if 'AppShadow.' in s2 and 'app_colors.dart' not in s2:
        line = "import 'package:boccia_coaching_app/core/theme/app_colors.dart';\n"
        imps = list(re.finditer(r'^import [^\n]*;\n', s2, re.M))
        s2 = line + s2 if not imps else s2[:imps[-1].end()] + line + s2[imps[-1].end():]
    return s2


files = sys.argv[1:] or [os.path.join(r, f) for r, _, fs in os.walk('lib') for f in fs if f.endswith('.dart')]
for p in files:
    if not os.path.exists(p) or '/demo/' in p or '/reports/' in p or '/core/theme/' in p: continue
    s = open(p).read()
    if 'package:pdf' in s or 'package:excel' in s or 'excel' in os.path.basename(p): continue
    t = add_import(outside_painters(s, lambda x: shadows(elevations(radii(x)), p)))
    if t != s: open(p, 'w').write(t); st['files'] += 1
print(dict(st))
for k in skipped: print('  revisar:', k)
