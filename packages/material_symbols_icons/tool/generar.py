#!/usr/bin/env python3
"""Regenera lib/symbols.dart con solo los íconos Rounded del paquete original.
Uso (desde packages/material_symbols_icons): python3 tool/generar.py <carpeta del paquete original>"""
import re,sys
P=sys.argv[1]
s=open(P+'/lib/symbols.dart').read()
decls=re.findall(r'  static const IconData [a-z0-9_]+_rounded =\s*IconData\([^)]*\);',s)
head=open('lib/symbols.dart').read().split('abstract final class Symbols {')[0]
open('lib/symbols.dart','w').write(head+'abstract final class Symbols {\n'+'\n'.join(decls)+'\n}\n')
print(len(decls),'íconos')
