"""Convierte en getters los `final` de nivel superior o `static final` que usan AppColors.

Un `static final x = AppColors.y;` guarda el color la primera vez que se usa y
ya no cambia al pasar de claro a oscuro. Como getter se vuelve a leer cada vez.
Uso: python3 demo-tools/tema/getters.py [archivos...]  (sin argumentos: todo lib/)
"""
import glob
import re
import sys


def stmt_end(s, i):
    d = 0
    while i < len(s):
        c = s[i]
        if c in '([{':
            d += 1
        elif c in ')]}':
            d -= 1
        elif c == ';' and d == 0:
            return i
        i += 1
    return -1


def infer(expr):
    e = expr.strip()
    if re.match(r'AppColors\.\w+(\.\w+\(.*\))?$', e, re.S):
        return 'Color'
    m = re.match(r'(TextStyle|BoxDecoration|BorderSide|LinearGradient|BoxShadow)\(', e)
    if m:
        return m.group(1)
    return ''


def fix(path):
    s = open(path).read()
    out, last, n = [], 0, 0
    pat = re.compile(r'^([ \t]*)(static\s+)?final\s+(?:([\w<>,?() ]+?)\s+)?(\w+)\s*=\s*', re.M)
    for m in pat.finditer(s):
        if m.start() < last:
            continue
        indent, static, typ, name = m.group(1), m.group(2), m.group(3), m.group(4)
        if indent and not static:
            continue  # campo de instancia: se calcula en cada build
        end = stmt_end(s, m.end())
        expr = s[m.end():end]
        if end < 0 or 'AppColors.' not in expr:
            continue
        typ = (typ or infer(expr)).strip()
        head = f"{indent}{'static ' if static else ''}{typ + ' ' if typ else ''}get {name} =>"
        out.append(s[last:m.start()] + head + ' ' + expr.lstrip() + ';')
        last = end + 1
        n += 1
    if n:
        out.append(s[last:])
        open(path, 'w').write(''.join(out))
    return n


if __name__ == '__main__':
    files = sys.argv[1:] or [f for f in glob.glob('lib/**/*.dart', recursive=True)
                             if not f.startswith(('lib/demo', 'lib/core/theme'))]
    total = 0
    for f in files:
        k = fix(f)
        if k:
            print(f'{f}: {k}')
            total += k
    print('getters:', total)
