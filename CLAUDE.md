# Instrucciones para Claude

## Ramas del repo (desde el 2026-12-30)

- **`development`: pre-producción.** Es la rama de integración: de acá salen
  nuestras ramas, acá se integran (por PR) y es la que se revisa cada día.
- **`master`: producción.** No se toca desde acá.
- **`main`:** la rama de integración hasta el 2026-12-29 (ramas 1 a 23). Ya
  no se usa para integrar.

## Convención de nombres de ramas

- Crear siempre las ramas nuevas a partir de `development`.
- Formato: `feature/<n>-<resumen-corto>`
  - `<n>`: número consecutivo de cambio (1, 2, 3...). Antes de crear una rama,
    revisar las ramas existentes (`git ls-remote --heads origin`) y usar el
    siguiente número.
  - `<resumen-corto>`: pocas palabras en kebab-case, sin tildes ni ñ, que
    describan lo que se va a trabajar (p. ej. `feature/1-onboarding-nuevos-pasos`).
- Añadir también un pequeño resumen del trabajo de la rama en su descripción
  (`git branch --edit-description`) y en el primer commit / PR.

## Proceso de trabajo (acordado con Jesica)

1. **Todo se trabaja en local, en la rama `demo-local`.** Se parte de
   `origin/development` y encima van, en commits separados:
   - herramientas del modo demo (`lib/demo/`, `demo-tools/`, este CLAUDE.md);
   - un commit (o varios) por cada cambio en curso, con un mensaje que diga
     claramente qué cambio es.
   Nada de esto se sube como rama de cambios ni a `development`.
2. **Se prueba en el demo del artefacto** (https://claude.ai/artifact/UDpEk7CNziZvTjMfQZNnJC):
   `demo-tools/build_demo.sh` compila `lib/demo/demo_main.dart` (API simulada,
   usuarios con datos `coach@demo.com` / `atleta@demo.com` y usuarios nuevos sin
   datos `coach.nuevo@demo.com` / `atleta.nuevo@demo.com`, institución deportiva
   `entidad@demo.com` y equipo biomédico `biomedico@demo.com`, contraseña `demo1234`) y se
   republica el artefacto. El visor tiene escritorio 1440, iPad y móvil.
3. **Respaldo:** después de cada avance, subir `demo-local` a la rama privada
   del mismo nombre (`git push --force-with-lease origin demo-local`). Es la
   única rama que se sube sin aprobación; no es una rama de cambios.
   - **Cambios descartados:** cuando Jesica descarte un cambio, quitar sus
     commits de `demo-local` (rebase eliminándolos, no un revert), revisar que
     no quede rastro (archivos, datos de demo), recompilar y republicar el
     demo, y subir `demo-local` con `--force-with-lease` para que la rama
     privada tampoco lo conserve.
4. **Cada día (8:00 hora Colombia) revisar `development`:** `git fetch --depth=50
   origin development` y `git log --oneline demo-local..origin/development`. Si Oscar subió
   cambios: rebase de `demo-local` sobre `origin/development`, recompilar y
   republicar el demo, y avisar a Jesica qué cambió.
   - **Siempre** que entren cambios de Oscar, pasarles los cambios de color
     del tema claro/oscuro antes de compilar: guardar el demo-local previo
     (`git tag -f pre-rebase demo-local`), hacer el rebase (en conflictos,
     quedarse con el lado de development: `python3 demo-tools/tema/takehead.py <archivo>`),
     y después `demo-tools/tema/aplicar_tema.sh pre-rebase` (tokens, nombres
     nuevos, botones con radio 12, radios/sombras/elevación con
     `demo-tools/diseno/formas.py`, limpieza de `const`, escalas y AppButton con
     `demo-tools/diseno/escalas.py` y `botones.py` en los archivos nuevos).
   - **Unificar colores con los tokens (pedido de Jesica):** cada color escrito
     a mano que Oscar agregue y que entre en un token que ya tenemos se cambia
     por ese token. `aplicar_tema.sh` lo hace con `unificar_hex.py` (cambia solo
     lo que no rompe el modo oscuro; los degradados, los pares fondo/texto y las
     constantes con nombre quedan listados en `build/unificar_hex.log`) y pasa a
     getters los `final` con AppColors (`getters.py`). Revisar a mano los pares
     y «parecidos» del log: si el par entra en tokens (p. ej. `chart2Bg` +
     `chart2Text`, `successContainer` + `success`), cambiar los dos juntos.
     Probar en claro y oscuro.
     Commitear como «Cambio tema: tokens en …» y contarle a Jesica qué pantallas
     se tokenizaron. Si alguno de esos cambios
   toca pantallas en las que estamos trabajando, decirle cuál es el cambio y
   conservar nuestros cambios al resolver conflictos.
5. **Solo cuando Jesica diga que un cambio está aprobado:** revisar `development`,
   crear la rama `feature/<n>-<resumen>` desde `origin/development`, llevar solo los
   commits de ese cambio (nunca `lib/demo/`, `demo-tools/` ni las
   herramientas), subirla, abrir un PR hacia `development` (como hace Oscar)
   y mergearlo cuando pase el CI. Después, rearmar `demo-local` sin esos
   commits y anotar la rama en el registro.

## Reglas de diseño en toda la app (pedido de Jesica)

- **Mismo concepto, mismo componente.** Un estado, etiqueta o chip que
  aparece en varios lugares (lista, detalle, inicio, notificaciones) usa
  el mismo widget y se ve igual en todos: p. ej. el estado del macrociclo es
  siempre `MacroStatusTag`. Antes de crear un chip nuevo, buscar si ya hay
  uno para ese concepto y reutilizarlo; al tocar una pantalla, revisar que
  sus chips coincidan con los de las otras.
- **Menús desplegables: siempre `AppMenu`** (`lib/shared/widgets/app_menu.dart`),
  nunca `PopupMenuButton` a mano. Ícono, descripción, marca de elegido y
  encabezado son opcionales; las opciones peligrosas van con
  `destructive: true` (rojo, al final, separadas). `aplicar_tema.sh` avisa si
  entra un `PopupMenuButton` nuevo.
- **Sin mayúsculas forzadas** en chips, etiquetas y botones («En curso», no
  «EN CURSO»). Las mayúsculas quedan solo para las sobrelíneas de sección
  (los títulos chiquitos tipo «ETAPA», «MESOCICLO»).
- **Textos traducidos** (nada escrito a mano como `'ARCHIVADO'`) y **colores
  que se lean en claro y oscuro** (texto con `AppColors.onTint` sobre su
  fondo teñido).
- **Íconos: Material Symbols Rounded** (`Symbols.<nombre>_rounded`, paquete
  `material_symbols_icons`) en toda la app, de contorno; relleno (`fill: 1`)
  solo para marcar un estado (activo, elegido, hecho). Nada de `Icons.…`.
  `aplicar_tema.sh` convierte lo nuevo con `demo-tools/diseno/simbolos.py`;
  si avisa de un ícono que no existe en Symbols, consultarlo con Jesica.
- Aplicarlo también a lo que suba Oscar al pasarle el tema.

## Antes de subir cambios a GitHub

- Siempre, antes de cada `git push`, revisar si `development` tiene cambios nuevos
  (por ejemplo, de Oscar):
  1. `git fetch --depth=50 origin development`
  2. `git log --oneline HEAD..origin/development` para ver los commits nuevos.
  3. Si hay cambios, informar a Jesica qué cambió y traerlos a la rama
     (rebase sobre `origin/development`), resolviendo conflictos antes de subir.
- Antes de subir, mostrar los cambios a Jesica en la vista previa (artefacto)
  y esperar su aprobación.

## Registro de ramas

| # | Rama | Resumen |
|---|------|---------|
| 1 | `feature/1-onboarding-redisenio` | Rediseño del onboarding: márgenes y jerarquía, fotos por paso, contenido por rol, primeros pasos, atleta nuevo ve la bienvenida antes del cuestionario, accesibilidad. Aprobado 2026-12-07; en main. |
| 2 | `feature/2-registro-salud` | Registro de salud: preguntas extra tras el bienestar, mapa corporal (giro, tamaño fijo, lado por zona), intensidad general con nota opcional y alertas para el coach. Aprobado 2026-12-07; en main. |
| 3 | `feature/3-escala-mclean` | Escala McLean con el diseño de Figma en el cuestionario de bienestar (barra de calor, caritas, opción elegida en texto) y accesibilidad. Aprobado 2026-12-07; en main. |
| 4 | `feature/4-disponibilidad-visual` | Disponibilidad: resultado del bienestar visual y breve para el atleta, sin puntaje, y bloque «Hoy no entrenes». Aprobado 2026-12-07; en main. |
| 5 | `feature/5-tema-diseno-accesibilidad` | Tema claro/oscuro con tokens y selector, sistema de diseño (escalas, AppButton, radios/sombras, fuente Inter, escala de puntaje) y accesibilidad (contraste, lectores de pantalla, áreas de 44 px). Aprobado 2026-12-18; en main (PR bocciacoaching-ux/app-bocciacoaching#8). |
| 6 | `feature/6-navbar-notificaciones` | Navbar y notificaciones: selector de equipo con «Equipo activo», bandera y modo compacto; panel Cambiar equipo; menú de perfil bajo el avatar; notificaciones en hoja (móvil) o panel flotante bajo la campana (iPad/escritorio). Aprobado 2026-12-18; en main. Estado anterior de main: `ec046f4`. |
| 7 | `feature/7-login-ipad-vertical` | Login en iPad con el diseño vertical, como en móvil. Aprobado 2026-12-18; en main. |
| 8 | `feature/8-menu-sin-mapa-corporal` | Mapa corporal fuera del menú lateral. Aprobado 2026-12-18; en main. |
| 9 | `feature/9-comunidad-botones-movil` | Comunidad: botones de la publicación en una línea en móvil. Aprobado 2026-12-18; en main. |
| 10 | `feature/10-racha-entrenar` | Entrenar: la tarjeta de racha toma el color de la racha. Aprobado 2026-12-18; en main. Estado anterior de main: `733b8be`. |
| 11 | `feature/11-inicio-atleta-layout` | Inicio del atleta: layout ordenado en iPad y escritorio, racha dentro del encabezado con los colores de móvil. Aprobado 2026-12-18; en main. |
| 12 | `feature/12-bienestar-equipo-orden` | Bienestar del equipo: lo de hoy primero y tarjetas alineadas. Aprobado 2026-12-18; en main. Estado anterior de main: `c967926`. |
| 13 | `feature/13-inicio-usuarios-nuevos` | Inicio de usuarios nuevos y progreso de cuenta: bienvenida con el estilo del inicio nuevo, tarjeta «Tu perfil» de Figma con progreso que guía, selector «Crear equipo / Unirte a un equipo» sin equipo. Aprobado 2026-12-18; en main. Estado anterior de main: `18363cc`. |
| 14 | `feature/14-botones-dialogos` | Botones de las pruebas y diálogos: Anterior/Siguiente con aire y el secundario del componente (fuerza, dirección, SAREMAS+), textos de botones sin mayúsculas forzadas, el diálogo compartido apila los botones si el texto no entra, «Volver» en Cancelar evaluación. Aprobado 2026-12-18; en main. Estado anterior de main: `763bb36`. |
| 15 | `feature/15-recorridos-pantallas` | Recorridos del onboarding: bienvenida en el Inicio (coach, atleta y usuarios nuevos; móvil y escritorio) y recorridos por pantalla en Evaluaciones, Estadísticas y Bienestar, con pasos según lo que hay en pantalla y el plan. Aprobado 2026-12-22; en main. Estado anterior de main: `d45862d`. |
| 16 | `feature/16-competencias-saludo-botones` | Competencias: «Próximas competencias» debajo del saludo y «Registrar resultados» en una línea (se apilan en pantallas angostas). Aprobado 2026-12-22; en main. |
| 17 | `feature/17-recorridos-traducciones` | Recorridos en español, inglés y portugués (bienvenida del Inicio, recorridos por pantalla y botones), con sus textos en `lib/core/i18n/tour_translations.dart`. Aprobado 2026-12-22; en main. Estado anterior de main: `8b78c92`. |
| 18 | `feature/18-tema-pantallas-nuevas` | Tema en las pantallas nuevas de Oscar: tokens, escalas y AppButton en Mis equipos, Entrenadores del equipo, historial de evaluaciones, competencias, pago del plan, entidad, equipo biomédico, ranking y resultados, selector de idioma y registro. Aprobado 2026-12-26; en main. Estado anterior de main: `8a7d75b3`. |
| 19 | `feature/19-macrociclos-ux` | Macrociclos más claros: nombre en la barra fija, pestañas fijas, «Dónde estamos hoy» primero, quién edita en una línea, barra superior como el resto de la app, compartir y chat como íconos; mismo chip de estado; chips y botones sin mayúsculas forzadas en toda la app. Aprobado 2026-12-26; en main. |
| 20 | `feature/20-iconos-material-symbols` | Material Symbols Rounded en toda la app (copia del paquete solo con Rounded en `packages/material_symbols_icons`). Aprobado 2026-12-26; en main. |
| 21 | `feature/21-macrociclos-lista-mapa-semanas` | Macrociclos: ocultar la lista, zoom en el mapa y Semanas agrupadas por mesociclo. Aprobado 2026-12-26; en main. |
| 22 | `feature/22-arreglo-analisis-macrociclos` | Quita dos imports sin usar en Macrociclos (el análisis del CI fallaba tras integrar 19-21). Aprobado 2026-12-26; en main. |
| 23 | `feature/23-docker-paquete-iconos` | Docker: copia `packages/` antes del pub get (el despliegue en Render fallaba desde los íconos) y quita `--no-tree-shake-icons` (la web baja ~1 MB de íconos en vez de 15 MB). Aprobado 2026-12-26; en main. |
