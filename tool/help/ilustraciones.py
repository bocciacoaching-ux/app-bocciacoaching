"""Genera las ilustraciones esquemáticas de las guías de uso.

Uso:  python3 tool/help/ilustraciones.py [--chrome /ruta/a/chrome]

Para cada flujo de assets/help/guias.json dibuja una pantalla simplificada de la app
(HTML + CSS con los colores de AppColors) y la captura con Playwright:

- assets/help/img/<id>.webp         sin números: la app resalta el elemento del paso actual.
- assets/help/marcas.json           alto de cada imagen y posición de cada elemento señalado
                                     por paso (fracciones 0–1 del ancho y del alto).
- tool/help/out/<id>-numeros.png    con los números de los pasos, para el PDF y el doc.

Las pantallas son esquemas, no capturas: si cambia un texto de la app, cámbialo aquí.
"""
import json
import sys
from html import escape
from pathlib import Path

from PIL import Image
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[2]
GUIAS = ROOT / 'assets/help/guias.json'
IMG = ROOT / 'assets/help/img'
OUT = ROOT / 'tool/help/out'
W, H = 360, 640

# --- Componentes ---------------------------------------------------------------------
# Cada componente es (tipo, datos). "m" = número(s) de paso que señala.


def mk(m):
    if m is None:
        return ''
    ms = m if isinstance(m, list) else [m]
    return f' data-m="{",".join(str(x) for x in ms)}"'


def appbar(title, back=False, team=None, m=None, m_team=None, bell=False, m_bell=None, avatar=False, m_avatar=None):
    left = '<span class="ic">←</span>' if back else '<span class="ic">☰</span>'
    chip = f'<span class="teamchip"{mk(m_team)}>{escape(team)} ▾</span>' if team else ''
    right = ''
    if bell:
        right += f'<span class="ic bell"{mk(m_bell)}>🔔</span>'
    if avatar:
        right += f'<span class="avatar"{mk(m_avatar)}>OB</span>'
    return f'<header class="appbar"{mk(m)}>{left}<b>{escape(title)}</b>{chip}<span class="sp"></span>{right}</header>'


def title(t, sub=None):
    s = f'<p class="sub">{escape(sub)}</p>' if sub else ''
    return f'<div class="title"><h2>{escape(t)}</h2>{s}</div>'


def section(t):
    return f'<div class="section">{escape(t)}</div>'


def field(label, value='', m=None, hint=False):
    v = f'<span class="{"hint" if hint else "val"}">{escape(value)}</span>'
    return f'<div class="field"{mk(m)}><label>{escape(label)}</label>{v}</div>'


def button(t, kind='filled', m=None, icon=''):
    return f'<div class="btn {kind}"{mk(m)}>{icon}{escape(t)}</div>'


def row(t, sub='', icon='•', m=None, chev=True, tone=''):
    s = f'<small>{escape(sub)}</small>' if sub else ''
    c = '<span class="chev">›</span>' if chev else ''
    return f'<div class="row {tone}"{mk(m)}><span class="ri">{icon}</span><span class="rt"><b>{escape(t)}</b>{s}</span>{c}</div>'


def chips(items, m=None, on=None):
    on = on or []
    cs = ''.join(f'<span class="chip{" on" if i in on else ""}">{escape(x)}</span>' for i, x in enumerate(items))
    return f'<div class="chips"{mk(m)}>{cs}</div>'


def tabs(items, active=0, m=None):
    ts = ''.join(f'<span class="{"on" if i == active else ""}">{escape(x)}</span>' for i, x in enumerate(items))
    return f'<div class="tabs"{mk(m)}>{ts}</div>'


def stepper(n, cur):
    return '<div class="stepper">' + ''.join(
        f'<span class="{"done" if i < cur else "on" if i == cur else ""}"></span>' for i in range(n)) + '</div>'


def card(inner, m=None, tone=''):
    return f'<div class="card {tone}"{mk(m)}>{inner}</div>'


def text(t, cls='p'):
    return f'<p class="{cls}">{escape(t)}</p>'


def code(m=None):
    return f'<div class="code"{mk(m)}>' + ''.join('<span>•</span>' for _ in range(6)) + '</div>'


def week(days, m=None):
    ds = ''.join(f'<div class="day {c}"><b>{escape(d)}</b><small>{escape(v)}</small></div>' for d, v, c in days)
    return f'<div class="week"{mk(m)}>{ds}</div>'


def scale(label, val, m=None):
    dots = ''.join(f'<span class="{"on" if i == val else ""}">{i}</span>' for i in range(1, 6))
    return f'<div class="scale"{mk(m)}><label>{escape(label)}</label><div>{dots}</div></div>'


def menu(items):
    """Cajón lateral: items = [(texto, m)]"""
    rs = ''.join(f'<div class="mi{" on" if i == 0 else ""}"{mk(m)}>{escape(t)}</div>' for i, (t, m) in enumerate(items))
    return f'<aside class="drawer"><div class="dh">Boccia Coaching</div>{rs}</aside><div class="scrim"></div>'


def screen(*parts, bg=''):
    return ''.join(parts), bg


# --- Pantallas por flujo -------------------------------------------------------------
P = {}

P['crear-cuenta'] = screen(
    appbar('Crear cuenta', back=True),
    stepper(4, 3),
    title('¡Último paso!', 'Completa tu perfil para personalizar tu experiencia.'),
    field('Nombre completo', 'Ana González', m=5),
    section('¿Cómo usarás Boccia Coaching?'),
    '<div class="two">' + card('<b>🏃 Deportista</b><small>Entreno y compito</small>', m=5, tone='sel') +
    card('<b>📋 Entrenador</b><small>Dirijo deportistas</small>') + '</div>',
    section('Categoría en la que compites'),
    chips(['BC1', 'BC2', 'BC3', 'BC4'], on=[1], m=5),
    '<div class="check" data-m="6">☑ Acepto los términos y condiciones</div>',
    button('Crear cuenta', m=6),
)

P['iniciar-sesion'] = screen(
    '<div class="hero">BOCCIA<br><span>COACHING</span></div>',
    field('Correo electrónico', 'tu@correo.com', m=1),
    field('Contraseña', '••••••••', m=1),
    '<div class="link right" data-m="2">Recuperar contraseña</div>',
    button('Iniciar sesión', m=1),
    '<div class="or">o</div>',
    button('Continuar con Google', kind='outline', icon='<b class="g">G</b> '),
    '<div class="link center">¿No tienes cuenta? <b>Regístrate</b></div>',
    bg='login',
)

P['completar-perfil'] = screen(
    appbar('Mi perfil', back=True),
    '<div class="profile"><div class="bigavatar" data-m="2">OB<span>📷</span></div><b>Oscar Ballesta</b><small>Entrenador · Montería</small></div>',
    button('Editar perfil', kind='outline', m=3),
    section('Cuenta'),
    row('Editar información personal', 'Nombre, documento, contacto, tallas', '👤', m=3),
    row('Verificar mi perfil', 'Muestra la insignia de verificado', '✔'),
    row('Cambiar contraseña', '', '🔒'),
    section('Soporte'),
    row('Ayuda y soporte', 'Preguntas frecuentes y tickets', '❓'),
)

P['verificar-perfil'] = screen(
    appbar('Verificar perfil', back=True),
    text('Escribe tus datos como aparecen en tu documento.'),
    field('Nombre completo', 'Ana González', m=2),
    field('Fecha de nacimiento', '12/03/2004', m=2),
    section('Documento de identidad'),
    '<div class="two">' + card('<b>Frente</b><small>✓ Listo</small>', tone='ok') +
    card('<b>Reverso</b><small>⬆ Subir</small>', m=3) + '</div>',
    text('Fotos nítidas, sin reflejos y con el documento completo.', 'muted'),
    button('Enviar a revisión', m=4),
)

P['reportar-falla'] = screen(
    appbar('Ayuda y soporte', back=True),
    section('Soporte técnico'),
    row('Reportar una falla', 'Cuéntanos qué pasó y adjunta capturas', '🐞', m=2, tone='hl'),
    section('Mis tickets'),
    card('<b>No carga la evaluación</b><small>Falla técnica · Esperando tu respuesta</small>', m=4),
    card('<b>Cambio de correo</b><small>Cuenta · Resuelto</small>'),
    section('Tutoriales y guías'),
    row('Guías de uso', 'Paso a paso por rol', '📘'),
    row('Manual de usuario (PDF)', '', '📄'),
)

P['crear-equipo'] = screen(
    appbar('Nuevo equipo', back=True),
    '<div class="photo" data-m="3">📷<small>Agregar foto</small></div>',
    field('Nombre del equipo *', 'Selección Córdoba de Boccia', m=3),
    section('Nivel'),
    chips(['Club local', 'Liga', 'Regional', 'Federación'], on=[1], m=4),
    field('Ubicación', 'Colombia · Córdoba · Montería', m=4),
    section('Categorías'),
    chips(['BC1', 'BC2', 'BC3', 'BC4'], on=[0, 1], m=5),
    button('Crear equipo', m=6),
)

P['agregar-atletas'] = screen(
    appbar('Atletas', team='Selección Córdoba'),
    '<div class="two">' + button('✉ Invitar atleta', kind='outline', m=2) + button('＋ Registrar atleta', m=4) + '</div>',
    field('Busca atleta o clasificación', '', hint=True),
    row('Laura Gómez', 'BC2 · Activa', '<span class="av">LG</span>'),
    row('Andrés Pérez', 'BC1 · Activo', '<span class="av">AP</span>'),
    row('María Rojas', 'BC3 · Activa', '<span class="av">MR</span>'),
    card('<b>Datos de acceso</b><small>Usuario: deportista@correo.com</small><small>Contraseña: ••••••••</small>'
         '<div class="btn small" data-m="5">Copiar acceso</div>', tone='ok'),
)

P['crear-macrociclo'] = screen(
    appbar('Nuevo macrociclo', back=True),
    tabs(['Datos', 'Fechas', 'Eventos', 'Vista previa'], active=3),
    '<div class="bars" data-m="5">' + ''.join(
        f'<span style="flex:{f};background:{c}">{escape(t)}</span>' for t, f, c in
        [('Acumulación', 3, '#477D9E'), ('Transformación', 2, '#6E9BB6'), ('Realiz.', 1, '#A9D9DB')]) + '</div>',
    card('<b>Duración</b><small>40 semanas · 5 mesociclos · Por bloques (ATR)</small>'),
    section('Eventos del año'),
    row('Campeonato Nacional', 'Competencia · 12–16 oct', '🏆', m=4),
    row('Concentración Bogotá', 'Concentración · 3–7 ago', '🏕'),
    '<div class="two">' + button('Recalcular', kind='outline', m=5) + button('Guardar macrociclo', m=6) + '</div>',
)

P['crear-sesiones'] = screen(
    appbar('Entrenamiento', team='Selección Córdoba'),
    tabs(['Atletas', 'Mi calendario'], active=0, m=1),
    '<div class="weeknav" data-m="2"><span>‹</span><b>Semana 14 · 7–13 dic</b><span>›</span></div>',
    row('Laura Gómez', 'BC2 · Transformación', '<span class="av">LG</span>', chev=False),
    week([('L', '120', 'on'), ('M', '—', ''), ('X', '90', 'on'), ('J', '—', ''), ('V', '110', 'on'), ('S', '60', 'on'), ('D', '—', '')], m=4),
    card('<b>Miércoles · 90 lanzamientos</b><small>Precisión corta · 3 tandas</small><small>Juego condicionado · 2 tandas</small>', m=4),
    '<div class="two">' + button('✨ Planificar', kind='outline', m=3) + button('Crear sesiones', m=5) + '</div>',
)

P['crear-evaluacion'] = screen(
    appbar('Evaluaciones', team='Selección Córdoba'),
    section('Elige una evaluación'),
    card('<b>FUERZA · Control de fuerza</b><small>36 tiros en 6 cajones · Efectividad y precisión</small>', m=2, tone='sel'),
    card('<b>DIRECCIÓN · Control de dirección</b><small>Desviación izq./der.</small>'),
    card('<b>SAREMAS+ · Evaluación técnica</b><small>Puntaje sobre 140</small>'),
    button('Nueva evaluación', m=3),
    section('En curso'),
    card('<b>Fuerza · Diciembre</b><small>Tiro 14 de 36 · 3 atletas</small><div class="prog"><span style="width:39%"></span></div>', m=[5, 6]),
)

P['entrenamiento-en-vivo'] = screen(
    appbar('Entrenamientos en vivo', team='Selección Córdoba'),
    chips(['Todos', 'En vivo', 'Sin iniciar', 'Terminados'], on=[1], m=2),
    '<div class="grid2" data-m="3">' + ''.join(
        card(f'<b>{n}</b><small>{s}</small><div class="prog"><span style="width:{p}%"></span></div>', tone=t)
        for n, s, p, t in [('Laura G.', '● En vivo · 64/120', 53, 'live'), ('Andrés P.', '● En vivo · 30/90', 33, 'live'),
                           ('María R.', 'Sin iniciar', 0, ''), ('Juan D.', 'Terminado · RPE 7', 100, 'ok')]) + '</div>',
    card('<b>Calibración de la intensidad del equipo</b><small>Esperada vs. RPE reportado</small>', m=4),
)

P['ver-estadisticas'] = screen(
    appbar('Estadísticas', team='Selección Córdoba'),
    tabs(['Resumen', 'Fuerza', 'Dirección', 'SAREMAS+', 'Atleta'], active=0, m=2),
    '<div class="grid3">' + ''.join(card(f'<b class="num">{v}</b><small>{t}</small>') for v, t in
                                   [('12', 'Atletas'), ('48', 'Pruebas'), ('72%', 'Promedio')]) + '</div>',
    card('<b>Evolución mensual</b><div class="chart">' + ''.join(
        f'<span style="height:{h}%"></span>' for h in [40, 52, 48, 61, 66, 72]) + '</div>'),
    '<div class="two">' + button('Exportar PDF', kind='outline', m=3) + button('Compartir', m=4) + '</div>',
)

P['bienestar-equipo'] = screen(
    appbar('Bienestar del equipo', team='Selección Córdoba'),
    '<div class="grid4" data-m="2">' + ''.join(
        f'<div class="pill {c}"><b>{n}</b><small>{t}</small></div>' for n, t, c in
        [('7', 'Verde', 'g'), ('2', 'Amarillo', 'y'), ('1', 'Rojo', 'r'), ('2', 'Pendientes', 'n')]) + '</div>',
    row('Laura Gómez', 'Sueño 4 · Fatiga 2', '🟢', chev=False),
    row('Andrés Pérez', 'Dolor muscular alto', '🔴', chev=False),
    row('María Rojas', 'Sin responder', '⚪', m=3),
    button('Registrar por el atleta', kind='outline', m=3),
)

P['unirse-equipo'] = screen(
    appbar('Notificaciones', back=True),
    card('<b>Invitación a un equipo</b><small>Oscar Ballesta te invita a Selección Córdoba de Boccia.</small>'
         '<div class="two"><div class="btn small outline">Rechazar</div><div class="btn small" data-m="3">Aceptar</div></div>', tone='sel'),
    card('<b>Nueva sesión programada</b><small>Mañana 4:00 p. m. · 90 lanzamientos</small>'),
    card('<b>Evaluación terminada</b><small>Control de fuerza · 74 %</small>'),
)

P['dias-entrenamiento'] = screen(
    appbar('Mis días de entrenamiento', back=True),
    ''.join(card(f'<b>{d}</b><div class="seg"><span class="{"on" if p else ""}">Puedo</span><span class="{"" if p else "on"}">No puedo</span></div>'
                 + (f'<div class="chips">' + ''.join(f'<span class="chip{" on" if x in fr else ""}">{x}</span>' for x in ['Mañana', 'Tarde', 'Noche']) + '</div>' if p else ''),
                 m=2 if d == 'Lunes' else None)
            for d, p, fr in [('Lunes', True, ['Tarde']), ('Martes', False, []), ('Miércoles', True, ['Tarde', 'Noche'])]),
    field('Notas para tu entrenador (opcional)', 'Los martes salgo de clase a las 4 p. m.', m=3),
    button('Guardar disponibilidad', m=4),
)

P['cuestionario-bienestar'] = screen(
    appbar('Bienestar de hoy', back=True),
    title('¿Cómo te sientes hoy?'),
    scale('Sueño', 4, m=2), scale('Fatiga', 2), scale('Dolor muscular', 1), scale('Estrés', 2), scale('Ánimo', 4),
    field('Observaciones (opcional)', '', hint=True),
    button('Continuar', m=3),
)

P['realizar-sesion'] = screen(
    appbar('Entrenar', back=True),
    '<div class="timer">18:42</div>',
    card('<b>Precisión corta · Tanda 2 de 3</b><small>Cajón 4 · 10 lanzamientos</small>'
         '<div class="swipe" data-m="3"><span>← No lo hice</span><span>Completado →</span></div>', tone='sel'),
    '<div class="counter" data-m="3"><span>−</span><b>7</b><small>aciertos</small><span>＋</span></div>',
    card('<b>Juego condicionado</b><small>Siguiente ejercicio</small>'),
    button('Terminar la sesión', kind='outline', m=4),
)

P['ver-evaluaciones'] = screen(
    appbar('Mis evaluaciones', back=True),
    chips(['Todas', 'Fuerza', 'Dirección', 'SAREMAS+'], on=[0], m=2),
    card('<b>Mi rendimiento</b><div class="chart">' + ''.join(
        f'<span style="height:{h}%"></span>' for h in [50, 58, 55, 63, 70, 74]) + '</div>', m=2),
    section('Historial'),
    row('Control de fuerza', '11 dic · 74 %', '💪', m=3),
    row('Control de dirección', '20 nov · Desv. 8 cm', '🎯'),
    button('Descargar mi informe en PDF', m=4),
)

P['mis-boccias'] = screen(
    appbar('Mis boccias', back=True),
    button('＋ Nueva bola', m=2),
    '<div class="balls">' + ''.join(f'<div class="ball {c}"><span></span><b>{n}</b><small>{d}</small></div>' for n, d, c in
                                    [('R1 · La firme', 'Dura · 275 g', 'red'), ('R2', 'Media · 273 g', 'red'), ('A1', 'Blanda · 276 g', 'blue')]) + '</div>',
    card('<b>Nueva medición · R1</b><small>Piso: madera · Rampa 45 cm · Llegó a 450 cm</small>', m=3),
    card('<b>Cómo corren según el piso</b><div class="chart">' + ''.join(
        f'<span style="height:{h}%"></span>' for h in [70, 62, 80, 55]) + '</div>', m=4),
)

P['mis-logros'] = screen(
    appbar('Mis logros', back=True),
    button('＋ Agregar logro', m=2),
    card('<b>🥇 Campeonato Nacional de Boccia</b><small>Bogotá · 2026 · BC2 Individual</small><small>Con Selección Córdoba</small>', m=3),
    card('<b>🥈 Juegos Departamentales</b><small>Montería · 2025 · BC2 Parejas</small>'),
    card('<b>🥉 Copa Caribe</b><small>Barranquilla · 2025 · BC2 Individual</small>'),
)

CSS = """
*{box-sizing:border-box;margin:0}
body{width:%dpx;height:%dpx;overflow:hidden;font:13px/1.35 Roboto,system-ui,sans-serif;color:#2C3A4B;background:#F4F6F9}
.wrap{position:relative;height:100%%;display:flex;flex-direction:column;gap:8px;padding:0 14px 14px}
.appbar{display:flex;align-items:center;gap:10px;margin:0 -14px;padding:14px;background:#fff;border-bottom:1px solid #EBEEF2}
.appbar b{font-size:15px}.ic{font-size:16px;color:#545D69}.sp{flex:1}
.teamchip{padding:3px 9px;border-radius:12px;background:rgba(71,125,158,.12);color:#477D9E;font-size:11px;font-weight:600}
.avatar{display:grid;place-items:center;width:28px;height:28px;border-radius:50%%;background:#477D9E;color:#fff;font-size:11px}
.title h2{font-size:18px;color:#09101D}.sub,.muted{color:#6D7580;font-size:12px}
.section{margin-top:4px;color:#6D7580;font-size:11px;font-weight:600;text-transform:uppercase;letter-spacing:.04em}
.field{padding:8px 12px;border:1px solid #DADEE3;border-radius:10px;background:#fff}
.field label{display:block;color:#6D7580;font-size:11px}.field .val{font-weight:500}.field .hint{color:#A5ABB3}.field .hint:empty::before{content:'…'}
.btn{display:flex;align-items:center;justify-content:center;gap:4px;padding:11px;border-radius:10px;background:#477D9E;color:#fff;font-weight:600;text-align:center}
.btn.outline{background:#fff;color:#477D9E;border:1.5px solid #477D9E}.btn.small{padding:6px 10px;font-size:12px;margin-top:6px}
.g{color:#4285F4}
.row{display:flex;align-items:center;gap:10px;padding:9px 12px;border-radius:10px;background:#fff}
.row.hl{background:rgba(71,125,158,.1)}.ri{width:24px;text-align:center}.rt{flex:1;display:flex;flex-direction:column}.rt small,.card small{color:#6D7580;font-size:11px}.chev{color:#A5ABB3;font-size:18px}
.av{display:inline-grid;place-items:center;width:26px;height:26px;border-radius:50%%;background:#A9D9DB;color:#2C3A4B;font-size:10px;font-weight:600}
.chips{display:flex;flex-wrap:wrap;gap:6px}.chip{padding:5px 11px;border-radius:14px;border:1px solid #DADEE3;background:#fff;font-size:12px}.chip.on{background:#477D9E;border-color:#477D9E;color:#fff}
.tabs{display:flex;gap:2px;padding:3px;border-radius:10px;background:#EBEEF2;font-size:11px}.tabs span{flex:1;text-align:center;padding:6px 2px;border-radius:8px;color:#545D69}.tabs .on{background:#fff;color:#477D9E;font-weight:600}
.stepper{display:flex;gap:6px}.stepper span{flex:1;height:4px;border-radius:2px;background:#DADEE3}.stepper .done,.stepper .on{background:#477D9E}
.card{display:flex;flex-direction:column;gap:2px;padding:10px 12px;border-radius:12px;background:#fff;border:1px solid #EBEEF2}
.card.sel{border:1.5px solid #477D9E;background:rgba(71,125,158,.06)}.card.ok{border-color:#14B8A6;background:rgba(20,184,166,.06)}.card.live{border-color:#0EA5E9}
.two{display:flex;gap:8px}.two>*{flex:1}
.grid2{display:grid;grid-template-columns:1fr 1fr;gap:8px}.grid3{display:grid;grid-template-columns:repeat(3,1fr);gap:8px}.grid4{display:grid;grid-template-columns:repeat(4,1fr);gap:6px}
.num{font-size:20px;color:#477D9E}
.check{font-size:12px;color:#394452}
.hero{margin:70px 0 24px;text-align:center;font:800 34px/1 Roboto,sans-serif;color:#F2F7ED}.hero span{font-weight:300}
body.login{background:#477D9E}body.login .field{background:#fff}body.login .link{color:#F2F7ED}body.login .or{color:#F2F7ED}body.login .btn.filled{background:#2F536A}
.link{font-size:12px;color:#477D9E}.link.right{align-self:flex-end}.link.center{text-align:center;margin-top:8px}.or{text-align:center;font-size:12px;color:#6D7580}
.profile{display:flex;flex-direction:column;align-items:center;gap:2px;padding:6px 0}.profile small{color:#6D7580}
.bigavatar{position:relative;display:grid;place-items:center;width:72px;height:72px;border-radius:50%%;background:#477D9E;color:#fff;font-size:24px;font-weight:600}
.bigavatar span{position:absolute;right:-2px;bottom:-2px;display:grid;place-items:center;width:26px;height:26px;border-radius:50%%;background:#fff;font-size:12px;box-shadow:0 1px 3px rgba(0,0,0,.2)}
.photo{align-self:center;display:grid;place-items:center;width:88px;height:88px;border-radius:50%%;border:2px dashed #A5ABB3;background:#fff;font-size:22px}.photo small{font-size:10px;color:#6D7580}
.bars{display:flex;height:38px;border-radius:8px;overflow:hidden;font-size:10px;color:#fff}.bars span{display:grid;place-items:center}
.weeknav{display:flex;justify-content:space-between;align-items:center;padding:6px 10px;border-radius:10px;background:#fff}.weeknav span{color:#477D9E;font-size:18px}
.week{display:grid;grid-template-columns:repeat(7,1fr);gap:4px}.day{display:flex;flex-direction:column;align-items:center;padding:6px 0;border-radius:8px;background:#fff;border:1px solid #EBEEF2}.day.on{background:rgba(71,125,158,.12);border-color:#477D9E}.day small{font-size:10px;color:#545D69}
.prog{height:6px;border-radius:3px;background:#EBEEF2;margin-top:6px}.prog span{display:block;height:100%%;border-radius:3px;background:#477D9E}
.chart{display:flex;align-items:flex-end;gap:8px;height:70px;margin-top:8px}.chart span{flex:1;border-radius:4px 4px 0 0;background:#477D9E}
.pill{display:flex;flex-direction:column;align-items:center;padding:8px 2px;border-radius:10px;background:#fff}.pill b{font-size:18px}.pill small{font-size:10px}
.pill.g b{color:#16A34A}.pill.y b{color:#CA8A04}.pill.r b{color:#DC2626}.pill.n b{color:#858C94}
.seg{display:flex;gap:4px;margin:6px 0}.seg span{flex:1;text-align:center;padding:5px;border-radius:8px;background:#EBEEF2;font-size:12px}.seg .on{background:#477D9E;color:#fff}
.scale{padding:6px 10px;border-radius:10px;background:#fff}.scale label{font-size:12px;font-weight:600}.scale div{display:flex;gap:6px;margin-top:4px}
.scale span{flex:1;text-align:center;padding:4px 0;border-radius:6px;background:#EBEEF2;font-size:12px}.scale .on{background:#477D9E;color:#fff}
.timer{align-self:center;font:300 40px Roboto,sans-serif;color:#477D9E}
.swipe{display:flex;justify-content:space-between;margin-top:8px;padding:8px;border-radius:8px;background:#F4F6F9;font-size:11px}.swipe span:first-child{color:#DC2626}.swipe span:last-child{color:#16A34A}
.counter{display:flex;align-items:center;justify-content:center;gap:16px;padding:8px;border-radius:12px;background:#fff}.counter span{display:grid;place-items:center;width:34px;height:34px;border-radius:50%%;background:#477D9E;color:#fff;font-size:18px}.counter b{font-size:26px}.counter small{color:#6D7580}
.balls{display:grid;grid-template-columns:repeat(3,1fr);gap:8px}.ball{display:flex;flex-direction:column;align-items:center;padding:8px 4px;border-radius:12px;background:#fff;text-align:center}.ball b{font-size:11px}.ball small{font-size:10px;color:#6D7580}
.ball span{width:34px;height:34px;border-radius:50%%;margin-bottom:4px}.ball.red span{background:radial-gradient(circle at 35%% 35%%,#F87171,#B91C1C)}.ball.blue span{background:radial-gradient(circle at 35%% 35%%,#60A5FA,#1D4ED8)}
.p{font-size:12px;color:#394452}
.code{display:flex;gap:6px}.code span{flex:1;text-align:center;padding:8px;border-radius:8px;background:#fff;border:1px solid #DADEE3}
/* Números de los pasos (solo en la versión para el PDF) */
.num-on [data-m]{outline:2.5px solid #EAB308;outline-offset:2px;border-radius:10px}
.badge{position:absolute;z-index:5;display:grid;place-items:center;min-width:22px;height:22px;padding:0 6px;border-radius:11px;background:#EAB308;color:#09101D;font:700 12px Roboto,sans-serif;box-shadow:0 1px 3px rgba(0,0,0,.3)}
""" % (W, H)

BADGES_JS = """
() => {
  const wrap = document.querySelector('.wrap');
  const W = document.body.clientWidth, H = document.body.clientHeight;
  const out = {};
  document.querySelectorAll('[data-m]').forEach(el => {
    const r = el.getBoundingClientRect();
    for (const m of el.dataset.m.split(',')) {
      (out[m] ||= []).push([+(r.x / W).toFixed(4), +(r.y / H).toFixed(4), +(r.width / W).toFixed(4), +(r.height / H).toFixed(4)]);
    }
  });
  return out;
}
"""

ADD_BADGES_JS = """
() => {
  const seen = new Set();
  document.querySelectorAll('[data-m]').forEach(el => {
    const r = el.getBoundingClientRect();
    el.dataset.m.split(',').forEach((m, i) => {
      const key = m + ':' + Math.round(r.x) + ':' + Math.round(r.y);
      if (seen.has(key)) return; seen.add(key);
      const b = document.createElement('span');
      b.className = 'badge'; b.textContent = m;
      b.style.left = Math.min(document.body.clientWidth - 26, r.right - 12 + i * 24) + 'px';
      b.style.top = Math.max(2, r.top - 10) + 'px';
      document.body.appendChild(b);
    });
  });
}
"""


def main():
    chrome = sys.argv[sys.argv.index('--chrome') + 1] if '--chrome' in sys.argv else None
    guias = json.loads(GUIAS.read_text(encoding='utf-8'))
    ids = [f['id'] for f in guias['flujos']]
    missing = [i for i in ids if i not in P]
    if missing:
        sys.exit(f'Faltan pantallas para: {missing}')
    IMG.mkdir(parents=True, exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)
    marcas = {}
    with sync_playwright() as p:
        b = p.chromium.launch(executable_path=chrome, args=['--no-sandbox']) if chrome else p.chromium.launch()
        pg = b.new_page(viewport={'width': W, 'height': H}, device_scale_factor=2)
        for fid in ids:
            html, bg = P[fid]
            pg.set_content(f'<!doctype html><html lang="es"><head><meta charset="utf-8"><style>{CSS}</style></head>'
                           f'<body class="{bg}"><div class="wrap">{html}</div></body></html>')
            pg.wait_for_timeout(50)
            # Recorta el espacio vacío de abajo (mínimo 360 px de alto).
            h = int(pg.evaluate("Math.ceil(Math.max(...[...document.querySelectorAll('.wrap > *')].map(e => e.getBoundingClientRect().bottom)))"))
            h = max(360, min(H, h + 16))
            pg.evaluate(f"document.body.style.height = '{h}px'")
            marcas[fid] = {'alto': h, 'pasos': pg.evaluate(BADGES_JS)}
            clip = {'x': 0, 'y': 0, 'width': W, 'height': h}
            png = OUT / f'{fid}.png'
            pg.screenshot(path=str(png), clip=clip)
            Image.open(png).save(IMG / f'{fid}.webp', 'WEBP', quality=88, method=6)
            png.unlink()
            pg.evaluate("document.body.classList.add('num-on')")
            pg.evaluate(ADD_BADGES_JS)
            pg.screenshot(path=str(OUT / f'{fid}-numeros.png'), clip=clip)
        b.close()
    (ROOT / 'assets/help/marcas.json').write_text(
        json.dumps({'ancho': W, 'flujos': marcas}, ensure_ascii=False, separators=(',', ':')) + '\n', encoding='utf-8')
    print(f'{len(ids)} ilustraciones en {IMG.relative_to(ROOT)} y {OUT.relative_to(ROOT)}')


if __name__ == '__main__':
    main()
