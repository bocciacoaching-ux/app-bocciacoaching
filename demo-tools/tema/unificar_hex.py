"""Unifica los colores escritos a mano (Color(0x...)) con los tokens que ya existen.

Para cada Color(0xAARRGGBB) de los archivos indicados busca el token de
AppColors más parecido en modo claro (distancia ΔE en Lab; los tokens con
transparencia se comparan ya mezclados sobre blanco):
  - ΔE <= 6  → se reemplaza por el token (con su alfa si el color tenía alfa).
  - ΔE <= 12 → se informa como «parecido» para revisar a mano.
  - más      → se informa como «sin token».
Los archivos de dibujo (CustomPainter, animaciones de cancha y dianas) no se
tocan: sus colores son ilustración. Para no romper el modo oscuro:
  - colores dentro de un degradado se informan, no se cambian (llevan texto
    blanco encima y deben quedar oscuros en los dos modos);
  - un fondo oscuro solo se cambia por un token que también es oscuro en modo
    oscuro (p. ej. los *Fill);
  - un fondo claro (pastel) solo por un token que en oscuro pasa a oscuro;
  - un texto, ícono o serie solo por un token que se ve en modo oscuro;
  - un gris solo por un token neutro (superficies, bordes, textos).

Uso: python3 demo-tools/tema/unificar_hex.py <lista-de-archivos> [--dry]
"""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(__file__))
from ctx import kind  # noqa: E402  (fondo o texto/ícono según dónde está el color)

COLORS = 'lib/core/theme/app_colors.dart'
MAX_OK, MAX_NEAR = 6.0, 12.0
# Tokens que no se ofrecen al unificar (sombras, velos, nombres antiguos).
SKIP = {'shadow', 'scrim', 'onColorOverlay', 'transparent'}


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def lab(c):
    def f(u):
        u /= 255
        return u / 12.92 if u <= 0.04045 else ((u + 0.055) / 1.055) ** 2.4
    r, g, b = map(f, c)
    x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
    y = 0.2126 * r + 0.7152 * g + 0.0722 * b
    z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883

    def g2(t):
        return t ** (1 / 3) if t > 0.008856 else 7.787 * t + 16 / 116
    fx, fy, fz = g2(x), g2(y), g2(z)
    return 116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)


def de(a, b):
    return sum((p - q) ** 2 for p, q in zip(lab(a), lab(b))) ** 0.5


def over_white(c, alpha):
    a = alpha / 255
    return tuple(round(v * a + 255 * (1 - a)) for v in c)


DARK_SURFACE = (0x16, 0x21, 0x2C)
OLD = {
    'A65F0E': 'warning', '1A7F33': 'success', 'B45F0A': 'trendDown', '0A7EA4': 'inProgress', 'B7791F': 'rating',
    'D9480F': 'streakFlame', '0F8A7E': 'planRecovery', '4E95BC': 'scaleLow', '6366F1': 'chart3', 'A855F7': 'chart4',
    '14B8A6': 'chart2', 'EAB308': 'chart5', '0EA5E9': 'chart6', 'DA821E': 'readinessAmber', 'D4A017': 'medalGold',
    '9AA5B1': 'medalSilver', 'CD7F32': 'medalBronze', '858C94': 'iconMuted', '477D9E': 'headerGradientBottom',
}
NEUTRAL = {'background', 'surface', 'surfaceVariant', 'surfaceInverse', 'border', 'borderStrong', 'textStrong',
           'textPrimary', 'textSecondary', 'textDisabled', 'iconMuted', 'white', 'black', 'onColor', 'onColorMuted'}


def over(c, alpha, bg):
    a = alpha / 255
    return tuple(round(v * a + w * (1 - a)) for v, w in zip(c, bg))


def tokens():
    """{nombre: (rgb claro, rgb oscuro)} de los tokens opacos (los de alfa, ya mezclados)."""
    src = open(COLORS).read()
    base = {}
    for m in re.finditer(r'static Color get (\w+) => _t\(0x[0-9A-Fa-f]{2}([0-9A-Fa-f]{6}), 0x[0-9A-Fa-f]{2}([0-9A-Fa-f]{6})\)', src):
        base[m.group(1)] = (rgb(m.group(2)), rgb(m.group(3)), 255)
    for m in re.finditer(r'static const Color (\w+) = Color\(0x([0-9A-Fa-f]{2})([0-9A-Fa-f]{6})\)', src):
        base[m.group(1)] = (rgb(m.group(3)), rgb(m.group(3)), int(m.group(2), 16))
    for _ in range(3):  # derivados (_a(x, alfa)) y alias (`=> otroToken;`)
        for m in re.finditer(r'static Color get (\w+) => _a\((\w+), 0x([0-9A-Fa-f]{2})\)', src):
            if m.group(2) in base:
                l, d, a = base[m.group(2)]
                al = int(m.group(3), 16) * a // 255
                base[m.group(1)] = (over(l, al, (255, 255, 255)), over(d, al, DARK_SURFACE), 255)
        for m in re.finditer(r'static Color get (\w+) => (\w+);', src):
            if m.group(2) in base:
                base.setdefault(m.group(1), base[m.group(2)])
    toks = {n: (l, d) for n, (l, d, a) in base.items() if n not in SKIP and a == 255}
    # Valores anteriores de la paleta (antes de los ajustes de contraste): main
    # todavía los usa sueltos y son el mismo token.
    for hx, n in OLD.items():
        if n in toks:
            toks[n + '@' + hx] = (rgb(hx), toks[n][1])
    return toks


def chroma(c):
    _, a, b = lab(c)
    return (a * a + b * b) ** 0.5


def candidates(c, ctx, toks):
    L = lab(c)[0]
    out = {}
    for n, (l, d) in toks.items():
        Ld = lab(d)[0]
        if chroma(c) < 5 and n.split('@')[0] not in NEUTRAL:
            continue
        if ctx == 'bg' and L < 50 and Ld >= 50:
            continue  # fondo oscuro con texto blanco: debe seguir oscuro en modo oscuro
        if L > 85 and Ld > 40:
            continue  # fondo pastel: en modo oscuro tiene que pasar a oscuro
        if ctx != 'bg' and L < 85 and Ld < 40:
            continue  # texto, ícono o serie de gráfico: tiene que verse sobre el fondo oscuro
        out[n] = l
    return out


def nearest(c, toks):
    if not toks:
        return '—', 99.0
    best = min(toks.items(), key=lambda kv: de(c, kv[1]))
    return best[0], de(c, best[1])


def relimport(path):
    return os.path.relpath(COLORS, os.path.dirname(path))


def main():
    files = [f for f in open(sys.argv[1]).read().split() if f.endswith('.dart') and os.path.exists(f)]
    dry = '--dry' in sys.argv
    toks = tokens()
    pat = re.compile(r'(?:const\s+)?Color\(0x([0-9A-Fa-f]{2})([0-9A-Fa-f]{6})\)')
    done, near, none = [], [], []
    for p in files:
        if p.startswith('lib/demo') or p.startswith('lib/core/theme') or 'pdf' in p or 'excel' in p:
            continue
        t = open(p).read()
        if 'extends CustomPainter' in t or 'Paint()' in t:
            continue
        o = t
        # 1) decisión por color
        dec = []
        for m in pat.finditer(t):
            al, hx = m.group(1).upper(), m.group(2).upper()
            line = t.count('\n', 0, m.start()) + 1
            before = t[max(0, m.start() - 160):m.start()]
            if 'Gradient(' in before and ']' not in before[before.rfind('Gradient('):]:
                dec.append([m, None, (p, line, hx, 'degradado: dejar fijo', 0.0), 'near'])
                continue
            ctx = kind(t, m)[0]
            name, d = nearest(rgb(hx), candidates(rgb(hx), ctx, toks))
            name = name.split('@')[0]
            row = (p, line, hx, name, d)
            ls = t.rfind('\n', 0, m.start()) + 1
            if re.match(r'\s*(?:static\s+)?const\s+Color\s+\w+\s*=', t[ls:m.start()]):
                # constante con nombre propio (paleta de un componente): se revisa a mano
                dec.append([m, None, (p, line, hx, name + ' (constante con nombre: revisar)', d), 'near'])
                continue
            after = t[m.end():m.end() + 300]
            if d <= MAX_OK and lab(rgb(hx))[0] > 85 and re.search(
                    r'color:\s*(?:const\s+)?(?!AppColors\.|Colors\.|Color\()[A-Za-z_]\w*\b(?!\.)', after):
                # fondo claro con un texto de color propio (constante o variable): el par se revisa a mano
                row = (p, line, hx, name + ' (el texto encima no es token: revisar el par)', d)
                dec.append([m, None, row, 'near'])
                continue
            if d <= MAX_OK:
                dec.append([m, 'AppColors.' + name + ('' if al == 'FF' else f'.withAlpha(0x{al})'), row, 'done'])
            else:
                dec.append([m, None, row, 'near' if d <= MAX_NEAR else 'none'])
        # 2) colores que van juntos (fondo y texto de una etiqueta, sin ';' entre
        #    ellos y cerca): o se cambian todos o ninguno, para no dejar texto
        #    oscuro sobre un fondo que en modo oscuro ya es oscuro.
        groups, cur = [], []
        for x in dec:
            if cur:
                gap = t[cur[-1][0].end():x[0].start()]
                if ';' in gap or len(gap) > 400:
                    groups.append(cur)
                    cur = []
            cur.append(x)
        if cur:
            groups.append(cur)
        for g in groups:
            if len(g) > 1 and any(x[3] != 'done' for x in g):
                for x in g:
                    if x[3] == 'done':
                        x[1], x[3] = None, 'pair'
                        r = x[2]
                        x[2] = (r[0], r[1], r[2], r[3] + ' (va con otro color sin token: revisar el par)', r[4])
        for x in dec:
            {'done': done, 'near': near, 'pair': near, 'none': none}[x[3]].append(x[2])
        out, last = [], 0
        for x in dec:
            if x[1]:
                out.append(t[last:x[0].start()] + x[1])
                last = x[0].end()
        out.append(t[last:])
        t = ''.join(out)
        if t != o and not dry:
            if 'app_colors.dart' not in t:
                imps = list(re.finditer(r'^import .*;\n', t, re.M))
                imp = f"import '{relimport(p)}';\n"
                t = t[:imps[-1].end()] + imp + t[imps[-1].end():] if imps else imp + t
            open(p, 'w').write(t)
    for title, rows in (('Unificados', done), ('Parecidos (revisar a mano)', near), ('Sin token', none)):
        print(f'{title}: {len(rows)}')
        for p, line, hx, name, d in rows:
            print(f'  {p}:{line}  #{hx} -> {name} (ΔE {d:.1f})')


if __name__ == '__main__':
    main()
