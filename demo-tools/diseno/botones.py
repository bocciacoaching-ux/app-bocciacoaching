"""Pasa FilledButton / ElevatedButton / OutlinedButton (y sus .icon) a AppButton.

Uso, desde la raíz del repo:  python3 demo-tools/diseno/botones.py [archivos...]
Solo convierte los botones simples (onPressed, child/icon/label y un style
hecho con styleFrom). El tamaño y la forma salen de AppButton; del style se
conserva el color de acento. Lo que no entiende lo deja como está.
"""
import re, os, sys, collections

def skip_str(s, j):
    q = s[j]
    if s[j:j+3] in ("'''", '"""'):
        e = s.index(s[j:j+3], j+3); return e+3
    j += 1
    while s[j] != q:
        if s[j] == '\\': j += 1
        j += 1
    return j+1

def bal(s, i):
    d = 0; j = i
    while True:
        c = s[j]
        if c in "'\"": j = skip_str(s, j); continue
        if c in '([{': d += 1
        elif c in ')]}':
            d -= 1
            if d == 0: return j
        j += 1

def split_args(body):
    out = []; d = 0; cur = ''; i = 0
    while i < len(body):
        ch = body[i]
        if ch in "'\"":
            e = skip_str(body, i); cur += body[i:e]; i = e; continue
        if ch in '([{': d += 1
        elif ch in ')]}': d -= 1
        if d == 0 and ch == ',': out.append(cur); cur = ''
        else: cur += ch
        i += 1
    if cur.strip(): out.append(cur)
    r = {}
    for a in out:
        a = a.strip()
        m = re.match(r'(\w+):\s*(.*)$', a, re.S)
        if not m: return None
        r[m.group(1)] = m.group(2).strip()
    return r

WHITE = {'AppColors.onColor', 'AppColors.white', 'Colors.white'}
PRIMARY = {'AppColors.primaryFill', 'AppColors.primary', 'AppColors.headerGradientBottom'}
st = collections.Counter()

def small(sa):
    if 'visualDensity' in sa and 'compact' in sa['visualDensity']: return True
    ms = sa.get('minimumSize', '')
    m = re.search(r'Size\([^,]*,\s*(\d+(?:\.\d+)?)\)', ms)
    if m and float(m.group(1)) < 46: return True
    if 'Size.zero' in ms: return True
    ts = sa.get('textStyle', '')
    m = re.search(r'fontSize:\s*(?:AppType\.(\w+)|(\d+(?:\.\d+)?))', ts)
    if m and (m.group(1) in ('caption', 'label', 'bodySm') or (m.group(2) and float(m.group(2)) <= 13)): return True
    pd = sa.get('padding', '')
    m = re.search(r'vertical:\s*(?:AppSpace\.s)?(\d+)', pd)
    if m and int(m.group(1)) <= 8: return True
    return False

def convert(kind, is_icon, a):
    allowed = {'onPressed', 'child', 'icon', 'label', 'style', 'key'}
    if a is None or set(a) - allowed or 'onPressed' not in a: return None
    sa = {}
    if 'style' in a:
        m = re.match(r'(?:Filled|Elevated|Outlined|Text)Button\.styleFrom\((.*)\)$', a['style'], re.S)
        if not m: return None
        sa = split_args(m.group(1))
        if sa is None: return None
        if set(sa) - {'backgroundColor', 'foregroundColor', 'shape', 'padding', 'minimumSize', 'textStyle',
                      'elevation', 'side', 'visualDensity', 'disabledBackgroundColor', 'disabledForegroundColor',
                      'tapTargetSize', 'shadowColor'}: return None
    color = None
    if kind in ('Filled', 'Elevated'):
        bg = sa.get('backgroundColor'); fg = sa.get('foregroundColor')
        if fg and fg not in WHITE: return None          # relleno claro con texto de color: se deja
        variant = 'primary'
        if bg == 'AppColors.errorFill': variant = 'danger'
        elif bg and bg not in PRIMARY: color = bg
    else:
        fg = sa.get('foregroundColor'); side = sa.get('side', '')
        variant = 'secondary'
        if fg and fg != 'AppColors.primary': color = fg
        elif not fg and side:
            m = re.search(r'color:\s*([^,)]+)', side)
            if m and m.group(1).strip() != 'AppColors.primary': color = m.group(1).strip()
    ms = sa.get('minimumSize', '')
    expand = 'double.infinity' in ms or (kind == 'Elevated' and not ms)   # Elevated estiraba por tema
    parts = []
    if 'key' in a: parts.append('key: ' + a['key'])
    parts.append('onPressed: ' + a['onPressed'])
    if is_icon:
        if 'icon' not in a or 'label' not in a: return None
        parts.append('icon: ' + a['icon'])
    if small(sa): parts.append('size: AppButtonSize.sm')
    if color: parts.append('color: ' + color)
    if expand: parts.append('expand: true')
    child = a.get('label') if is_icon else a.get('child')
    if child is None: return None
    parts.append('child: ' + child)
    st[kind + ('.icon' if is_icon else '') + '→' + variant] += 1
    return 'AppButton.%s(%s)' % (variant, ', '.join(parts))

PAT = re.compile(r'(?<![\w.])(const\s+)?(Filled|Elevated|Outlined)Button(\.icon)?\(')

def process(s):
    out = []; i = 0
    while True:
        m = PAT.search(s, i)
        if not m: out.append(s[i:]); break
        e = bal(s, m.end()-1)
        inner = s[m.end():e]
        inner2 = process(inner)                      # botones anidados
        r = convert(m.group(2), bool(m.group(3)), split_args(inner2))
        out.append(s[i:m.start()])
        if r is None:
            out.append(s[m.start():m.end()] + inner2 + ')'); st['se deja'] += 1
        else:
            out.append(r)
        i = e+1
    return ''.join(out)

def add_import(s, p):
    if 'AppButton.' not in s or re.search(r"app_button\.dart'|shared/widgets/widgets\.dart'", s): return s
    rel = os.path.relpath('lib/shared/widgets/app_button.dart', os.path.dirname(p))
    imps = list(re.finditer(r'^import [^\n]*;\n', s, re.M))
    line = "import '%s';\n" % rel
    k = imps[-1].end() if imps else 0
    return s[:k] + line + s[k:]

files = sys.argv[1:] or [os.path.join(r, f) for r, _, fs in os.walk('lib') for f in fs if f.endswith('.dart')]
for p in files:
    if '/demo/' in p or p.endswith('app_button.dart') or p.endswith('app_theme.dart'): continue
    s = open(p).read(); t = add_import(process(s), p)
    if t != s: open(p, 'w').write(t); st['archivos'] += 1
print(dict(st))
