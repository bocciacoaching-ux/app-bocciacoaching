"""Genera el manual de usuario en PDF a partir de assets/help/guias.json.

Uso:  python3 tool/help/manual_pdf.py [--chrome /ruta/a/chrome]

Antes corre tool/help/ilustraciones.py (usa las imágenes con números de los pasos).
Sale en web/manual/manual-boccia-coaching.pdf, que se publica con la app web y se
abre desde Ayuda y soporte → "Manual de usuario completo (PDF)".
"""
import base64
import json
import re
import sys
from datetime import date
from html import escape
from pathlib import Path

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[2]
GUIAS = ROOT / 'assets/help/guias.json'
IMGS = ROOT / 'tool/help/out'
LOGO = ROOT / 'web/img/isologo-h-crema.svg'
OUT = ROOT / 'web/manual/manual-boccia-coaching.pdf'

MESES = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre',
         'noviembre', 'diciembre']


def rich(t):
    """**texto** → <b>texto</b>, escapando el resto."""
    return re.sub(r'\*\*(.+?)\*\*', r'<b>\1</b>', escape(t))


def data_uri(path, mime):
    return f'data:{mime};base64,' + base64.b64encode(path.read_bytes()).decode()


def flow_html(f, n):
    pasos = ''.join(
        f'<li><b>{escape(p["titulo"].rstrip("."))}{"" if p["titulo"][-1] in "?!." else "."}</b> {rich(p["texto"])}</li>'
        for p in f['pasos'])
    antes = f'<p class="antes"><b>Antes de empezar:</b> {rich(f["antes"])}</p>' if f.get('antes') else ''
    tips = ''
    if f.get('consejos'):
        tips = '<div class="tips"><b>Consejos</b><ul>' + ''.join(f'<li>{rich(c)}</li>' for c in f['consejos']) + '</ul></div>'
    img = data_uri(IMGS / f'{f["id"]}-numeros.png', 'image/png')
    return f'''
<section class="flow" id="{f['id']}">
  <h3><span class="n">{n}</span>{escape(f['titulo'])}</h3>
  <p class="resumen">{rich(f['resumen'])} <span class="t">· {f['minutos']} min</span></p>
  {antes}
  <div class="cols">
    <figure><img src="{img}" alt="Pantalla: {escape(f['titulo'])}"><figcaption>Los números corresponden a los pasos.</figcaption></figure>
    <div><ol>{pasos}</ol>{tips}</div>
  </div>
</section>'''


def main():
    chrome = sys.argv[sys.argv.index('--chrome') + 1] if '--chrome' in sys.argv else None
    d = json.loads(GUIAS.read_text(encoding='utf-8'))
    hoy = date.today()
    fecha = f'{MESES[hoy.month - 1]} de {hoy.year}'
    logo = data_uri(LOGO, 'image/svg+xml')

    secciones = [
        ('todos', 'Flujos para todos', 'Crear la cuenta, entrar, completar el perfil y pedir ayuda funcionan igual para entrenadores y deportistas.'),
        ('entrenador', 'Flujos del entrenador', 'El entrenador arma su equipo, planifica la temporada y las sesiones, evalúa a sus atletas y sigue su progreso. El orden sugerido es el de esta sección.'),
        ('deportista', 'Flujos del deportista', 'El deportista se une al equipo de su entrenador, indica cuándo puede entrenar, hace sus sesiones y consulta sus resultados.'),
    ]
    cuerpo, indice, n = '', '', 0
    for rol, titulo, intro in secciones:
        flujos = [f for f in d['flujos'] if f['rol'] == rol]
        indice += f'<li class="sec">{escape(titulo)}<ol>'
        bloques = ''
        for f in flujos:
            n += 1
            indice += f'<li><a href="#{f["id"]}">{escape(f["titulo"])}</a></li>'
            bloques += flow_html(f, n)
        indice += '</ol></li>'
        cuerpo += f'<section class="rol"><h2>{escape(titulo)}</h2><p class="intro">{escape(intro)}</p>{bloques}</section>'

    faq = ''.join(f'<dt>{rich(q["pregunta"])}</dt><dd>{rich(q["respuesta"])}</dd>' for q in d['preguntas'])

    html = f'''<!doctype html><html lang="es"><head><meta charset="utf-8"><title>Manual de usuario · Boccia Coaching</title>
<style>
@page {{ size: Letter; margin: 18mm 16mm 18mm 16mm; }}
@page :first {{ margin: 0; }}
* {{ box-sizing: border-box; }}
body {{ margin: 0; font: 10.5pt/1.45 Roboto, "Segoe UI", system-ui, sans-serif; color: #2C3A4B; }}
b {{ color: #09101D; }}
.cover {{ height: 279.4mm; padding: 32mm 22mm; display: flex; flex-direction: column; justify-content: space-between;
  background: #477D9E; color: #F2F7ED; break-after: page; }}
.cover img {{ width: 92mm; }}
.cover h1 {{ margin: 0; font-size: 34pt; line-height: 1.1; font-weight: 700; }}
.cover p {{ margin: 6mm 0 0; font-size: 13pt; max-width: 130mm; opacity: .92; }}
.cover .pie {{ font-size: 10pt; opacity: .85; }}
h2 {{ margin: 0 0 2mm; font-size: 20pt; color: #477D9E; break-after: avoid; }}
.rol {{ break-before: page; }}
.intro {{ margin: 0 0 6mm; color: #545D69; }}
.toc {{ break-after: page; font-size: 10pt; line-height: 1.4; }}
.toc h2 {{ margin-bottom: 4mm; }}
.toc > ol {{ list-style: none; padding: 0; }}
.toc .sec {{ margin-bottom: 3mm; font-weight: 700; color: #09101D; }}
.toc .sec ol {{ margin: 2mm 0 0; padding-left: 6mm; font-weight: 400; counter-reset: none; }}
.toc a {{ color: #2C3A4B; text-decoration: none; }}
.uso {{ margin: 0 0 6mm; padding: 4mm 5mm; border-radius: 3mm; background: #EEF3F7; }}
.uso p {{ margin: 0 0 2mm; }}
.flow {{ margin: 0 0 9mm; break-inside: avoid; }}
.flow h3 {{ display: flex; align-items: center; gap: 3mm; margin: 0 0 1.5mm; font-size: 14pt; color: #09101D; break-after: avoid; }}
.flow .n {{ display: inline-grid; place-items: center; min-width: 7.5mm; height: 7.5mm; border-radius: 50%;
  background: #477D9E; color: #fff; font-size: 10pt; }}
.resumen {{ margin: 0 0 2mm; color: #394452; }} .t {{ color: #6D7580; }}
.antes {{ margin: 0 0 3mm; padding: 2.5mm 3.5mm; border-left: 1.2mm solid #EAB308; border-radius: 1.5mm; background: #FDF8E6; }}
.cols {{ display: flex; gap: 6mm; align-items: flex-start; }}
figure {{ flex: 0 0 52mm; margin: 0; }}
figure img {{ width: 100%; border: .3mm solid #DADEE3; border-radius: 3mm; }}
figcaption {{ margin-top: 1mm; font-size: 8pt; color: #6D7580; text-align: center; }}
.cols > div {{ flex: 1; }}
ol {{ margin: 0; padding-left: 5mm; }}
ol li {{ margin-bottom: 2mm; padding-left: 1mm; }}
ol li::marker {{ font-weight: 700; color: #477D9E; }}
.tips {{ margin-top: 3mm; padding: 2.5mm 3.5mm; border-radius: 2mm; background: #EEF3F7; font-size: 9.5pt; }}
.tips ul {{ margin: 1mm 0 0; padding-left: 4.5mm; }}
.faq {{ break-before: page; }}
dt {{ margin-top: 4mm; font-weight: 700; color: #09101D; }} dd {{ margin: 1mm 0 0; }}
.ayuda {{ margin-top: 8mm; padding: 4mm 5mm; border-radius: 3mm; background: #477D9E; color: #F2F7ED; }}
.ayuda b {{ color: #fff; }}
</style></head><body>
<div class="cover">
  <img src="{logo}" alt="Boccia Coaching">
  <div><h1>Manual de usuario</h1>
  <p>Guías paso a paso para entrenadores y deportistas: crear la cuenta, armar el equipo, planificar, entrenar y evaluar.</p></div>
  <div class="pie">Versión de {fecha} · app-bocciacoaching.onrender.com</div>
</div>
<section class="toc"><div class="uso"><p><b>Cómo usar este manual.</b> Está organizado por flujos: cada uno es una tarea completa, de principio a fin, con sus pasos en orden.</p>
<p>Los nombres de botones y pantallas aparecen en <b>negrita</b> tal como se ven en la app, y los números de cada ilustración corresponden a los pasos.</p>
<p style="margin:0">Las mismas guías están en la app, en <b>Mi perfil → Ayuda y soporte → Guías de uso</b>, con pasos interactivos.</p></div><h2>Contenido</h2><ol>{indice}<li class="sec"><a href="#faq">Preguntas frecuentes</a></li></ol></section>
{cuerpo}
<section class="faq" id="faq"><h2>Preguntas frecuentes</h2><dl>{faq}</dl>
<div class="ayuda"><b>¿No encuentras la respuesta?</b> En <b>Mi perfil → Ayuda y soporte</b> toca <b>Reportar una falla</b> y te respondemos por el mismo ticket.</div>
</section>
</body></html>'''

    OUT.parent.mkdir(parents=True, exist_ok=True)
    (ROOT / 'tool/help/out/manual.html').write_text(html, encoding='utf-8')
    with sync_playwright() as p:
        b = p.chromium.launch(executable_path=chrome, args=['--no-sandbox']) if chrome else p.chromium.launch()
        pg = b.new_page()
        pg.set_content(html, wait_until='load')
        pg.pdf(path=str(OUT), format='Letter', print_background=True, prefer_css_page_size=True,
               display_header_footer=True, header_template='<span></span>',
               footer_template='<div style="width:100%;font:8pt Roboto,sans-serif;color:#858C94;padding:0 16mm;display:flex;justify-content:space-between">'
                               '<span>Boccia Coaching · Manual de usuario</span><span><span class="pageNumber"></span></span></div>',
               margin={'top': '18mm', 'bottom': '18mm', 'left': '16mm', 'right': '16mm'})
        b.close()
    print(f'Manual: {OUT.relative_to(ROOT)} ({OUT.stat().st_size // 1024} KB)')


if __name__ == '__main__':
    main()
