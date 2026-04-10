# PRD: `resolver-tickets` — Automatización de respuestas en BA Colaborativa

## 1. Context

**Problema.** Hay 311+ tickets acumulados en BA Colaborativa (ticketera del Gobierno de la Ciudad), entrando 60-70/día, y la capacidad actual del equipo para responderlos es de ~20-30/día. El cuello de botella NO es generar la respuesta — el equipo de producto ya procesa respuestas con ChatGPT y las deja en un Excel. El cuello de botella es **el paso manual de copiar cada respuesta, entrar al backoffice de BA Colaborativa, buscar el ticket por número, pegar la respuesta y cambiar el estado del ticket**.

**Decisión (reunión Juan-Juli 2026-04-09, `../inputs/juan-juli-ticketera.md`).** Construir una skill de Claude Code que use `agent-browser` para automatizar ese paso final. Estrategia por bloques:

1. MVP: funciona manualmente contra un ticket, modo dry-run (no envía)
2. Skill reusable en `resolver-tickets/`
3. Paralelización con subagentes
4. (Futuro) Trigger automático desde el Excel cuando la respuesta final está OK

**Scope note.** El `CLAUDE.md` del proyecto dice "Trámite foco del MVP: DJ, nada más". Este componente es complementario: no documenta SINIGEP, automatiza el lado de respuesta de tickets. El usuario lo pidió explícitamente. Se registra la desviación.

**Skill `agent-browser` — estado.** Instalada vía `npm install -g agent-browser` (versión 0.25.3, binario en `/opt/homebrew/bin/agent-browser`). El `SKILL.md` global vive en `~/.claude/skills/agent-browser/SKILL.md` y tiene la referencia completa de comandos: `state save/load`, `--session` para paralelización, `snapshot -i`, `fill`, `click`, `screenshot --full`, `find role/text/label`, `--headed`.

## 2. Source of truth para el flujo BA Colaborativa

**Doc canónico (instructivo interno del equipo):**
`https://docs.google.com/document/d/1ljw6S5FGlWAvrdGv_zmXEnrbaOLOLD1kxi5x5sr9BJY/edit?tab=t.1p702vnavp3q`

### 2.1. URLs

| Qué | URL |
|---|---|
| Público (reportar tickets) | `https://bacolaborativa.buenosaires.gob.ar/categorias/545` |
| **Backoffice (responder tickets)** | `https://bacolaborativa-backoffice.buenosaires.gob.ar/contacto/bandeja` |
| Ejemplo de consulta individual | `https://bacolaborativa-backoffice.buenosaires.gob.ar/contacto/consulta/{ID}?rutaAnterior=contacto%2Fbandeja` |

### 2.2. Credenciales

El doc tiene dos usuarios con CUIT + clave en texto plano. **NO replicarlas en este PRD ni commitearlas.** Estrategia:

- Primera sesión: login manual con `--headed`, luego `agent-browser state save` (evita tocar las credenciales desde los scripts)
- El `state` guardado va en `~/.claude/state/ba-colab-auth.json`, **fuera del repo**
- Si hace falta parametrizar credenciales más adelante, usar variables de entorno (`BA_COLAB_USER` / `BA_COLAB_PASS`) leídas del shell, nunca hardcodeadas

### 2.3. Flujo de respuesta documentado (paso a paso desde el doc oficial)

1. Login en el backoffice (**puede fallar la primera vez** — reintentar)
2. **Contactos → Bandeja de entrada**
3. **Nuevo filtro de "número de contacto"** → pegar número del ticket → **Buscar**
4. Click en la presentación del ticket → **Ver detalles**
5. Revisar el cuestionario (detalle del reporte + archivos adjuntos si hay)
6. **Cambios de estado → "Cambio de estado" → "En GOPAP - EN PROCESO"**
7. Ruta A — **Finalizar (respuesta directa, no hace falta más info del usuario):**
   - "Cambiar estado" → **"FINALIZADO - EDUCACIÓN"**
   - Escribir la respuesta en **"Observaciones"**
8. Ruta B — **Solicitar correcciones (el usuario debe aportar más info):**
   - Botón **"SOLICITAR CORRECCIONES"**
   - Tildar **"Cuestionario"** → escribir la respuesta
   - Escribir también en el campo **"Observaciones"** arriba
   - ⚠️ **Bug conocido:** "ESTO VA A TIRAR ERROR YA ESTA REPORTADO ESO" — al usuario le llega igual, pero el script debe tolerar/ignorar el error visible

### 2.4. Casos típicos documentados (16+ plantillas de respuesta)

El doc tiene plantillas pre-escritas para: errores de migración, problemas de acceso, cuentas BUE, jardín anexo, claverramas múltiples, planes a validar, importador de alumnos, etc. Estas se cargan en el Excel de respuestas — **no** son parte del skill (el skill solo pega lo que recibe como input). Son relevantes solo como referencia de qué tipo de texto va a manejar (markdown plano, sin HTML, 1 a 15 líneas).

## 3. Users y user stories

**Usuaria primaria: Juli** — está reduciendo el backlog de tickets hoy. Necesita cerrar muchos rápido, sin romper nada.

**Usuario secundario: Claude Code de otra sesión** — la skill debe ser invocable de forma autónoma para paralelización futura.

### User stories MVP

- **US-1.** Como Juli, quiero loguearme una sola vez en BA Colaborativa y que Claude guarde la sesión, para no tener que pasarle credenciales cada vez.
- **US-2.** Como Juli, le paso a Claude un número de ticket + una respuesta, y él navega automáticamente al ticket, pega la respuesta y me muestra un screenshot **antes de enviar**.
- **US-3.** Como Juli, reviso el screenshot; si está bien, hago el click final manualmente en el navegador que quedó abierto.
- **US-4.** Como Juli, puedo repetir el flujo con un segundo ticket sin tener que re-loguearme.

### User stories futuras (NO-MVP, documentadas para contexto)

- **US-5.** Corre N tickets en paralelo con `--session ba-1`, `--session ba-2`, etc.
- **US-6.** El skill detecta filas "Respuesta final OK" en el Google Sheet del equipo y dispara respuestas en batch.
- **US-7.** Integración con Mintlify: ticket entra → respuesta tentativa auto-generada desde la doc → humano aprueba → skill envía.

## 4. Requirements

### Funcionales

- **F-1.** El skill acepta entrada: `(ticket_number, response_text_file, mode)` donde `mode ∈ {dry-run, live}`.
- **F-2.** `mode=dry-run` es **el default**. Pegar la respuesta y tomar screenshot `--full`. **NO** clickear "Cambiar estado a FINALIZADO".
- **F-3.** `mode=live` queda **no implementado** en el MVP. Documentado para versión 2. Bloqueado por doble confirmación humana.
- **F-4.** Debe tolerar el error conocido en "Solicitar correcciones" (capturarlo, loguearlo, no fallar).
- **F-5.** Debe ser invocable desde una conversación de Claude Code diciendo: "usá resolver-tickets con el ticket X y la respuesta en /path/a/respuesta.txt".

### No funcionales

- **NF-1.** No commitear credenciales ni URLs sensibles al repo. Auth state vive en `~/.claude/state/`.
- **NF-2.** Los screenshots van a `/tmp/resolver-tickets/{ticket_number}-{timestamp}.png` — ephemerales, no llenan el disco.
- **NF-3.** El skill debe funcionar en `--headed` (navegador visible) durante MVP para que Juli vea lo que está pasando.
- **NF-4.** Fallar rápido y ruidoso: si un selector no matchea, abortar con mensaje claro y screenshot del estado actual.

### Restricciones

- **R-1.** Ticket finalizado en BA Colaborativa **no se puede reabrir** (`../docs/fuentes.md:146`). Un error al pegar mal la respuesta es irrecuperable → razón principal del dry-run.
- **R-2.** El backoffice puede tener 2FA. Si lo hay, documentarlo y mantener login manual (no bypassear).
- **R-3.** Los repos `aprende-ba-api` y `aprende-ba-webapp` son **read-only** (CLAUDE.md). Este componente no los toca.

## 5. Arquitectura y estructura de archivos

**Directorio raíz:** `sinigep-doc/resolver-tickets/` (dentro del repo del proyecto, al lado de `docs/`, `inputs/`, `mintlify/`)

```
sinigep-doc/resolver-tickets/
├── PRD.md                       ← este documento
├── README.md                    ← quick-start para Juli
├── flow-map.md                  ← selectores mapeados en Fase 1 (stub al inicio)
├── scripts/
│   ├── setup-auth.sh            ← login manual + state save (one-shot)
│   └── dry-run.sh               ← flujo MVP (Fase 2)
└── templates/
    └── response-example.txt     ← ejemplo de formato de respuesta
```

**Archivos que viven FUERA del repo:**

- `~/.claude/state/ba-colab-auth.json` — sesión autenticada guardada por `agent-browser state save`
- `/tmp/resolver-tickets/*.png` — screenshots del dry-run

**Si se quiere exponer como skill globalmente invocable (Fase 3.5, opcional):** crear `~/.claude/skills/resolver-tickets/SKILL.md` que apunte a los scripts. Se decide luego, no es parte del MVP.

## 6. Roadmap de ejecución

### Fase 0 — Setup inicial ✅

- [x] Crear la carpeta `sinigep-doc/resolver-tickets/` con la estructura de §5
- [x] Escribir este PRD
- [x] Escribir `README.md` con quick-start
- [x] `agent-browser --version` responde (0.25.3)

### Fase 1 — Mapeo manual del flujo ✅ (95% completo)

**Ejecutado 2026-04-09.** Ver `SESSION-LOG.md` para el paso-a-paso de la sesión.

**Hecho:**

- [x] `agent-browser` instalado vía `npm install -g agent-browser` (v0.25.3)
- [x] Navegador levanta automáticamente y redirige al SSO del Gobierno de la Ciudad (OpenID Connect en `identidad-gcaba.apps.buenosaires.gob.ar`)
- [x] Pantalla de login SSO mapeada — `flow-map.md` §1
- [x] **Confirmado que el reCAPTCHA del login NO es bloqueante** (está roto, el sistema deja pasar igual)
- [x] Sesión autenticada guardada en `~/.claude/state/ba-colab-auth.json` (7930 bytes) — usuario del equipo: "Cristian Ariel García"
- [x] Landing post-login confirmado: `/contacto/creacion` (NO `/contacto/bandeja`, el SSO no preserva la URL original)
- [x] **Bug del "loader raro" diagnosticado:** OAuth code viejo consumido + session contaminada. Solución: usar un session name nuevo o limpiar query params al navegar.
- [x] Navegación a la bandeja mapeada — `flow-map.md` §2 (dos caminos: dropdown "Contactos" o `open` directo)
- [x] Panel "Criterios de búsqueda" mapeado con todos sus botones — `flow-map.md` §3
- [x] Tabla de tickets de la bandeja con todas las 18 columnas mapeadas — `flow-map.md` §4 (484 tickets observados, formato `NNNNNNNN/YY`)
- [x] Selección de ticket por click en celda confirmada — habilita el botón "Cambiar estado" del toolbar
- [x] Apertura del detalle vía "Ver detalles" confirmada — URL: `/contacto/consulta/{INTERNAL_ID}` (⚠️ el ID interno NO es el número visible)
- [x] Detalle del ticket mapeado con los 5 acordeones expandibles — `flow-map.md` §5
- [x] Panel "Cambios de estado" expandido y mapeado — `flow-map.md` §6
- [x] **Modal "Cambio de estado" mapeado end-to-end** — `flow-map.md` §7
- [x] **HALLAZGO CRÍTICO:** el campo "Observaciones" es un `<textarea>` plano — `fill` funciona directo. **Mata el riesgo #3 del PRD** (rich text / iframe).
- [x] **HALLAZGO CRÍTICO:** el workflow fuerza la transición — desde "Iniciado - EDUCACIÓN" la ÚNICA opción es "GOPAP - En Proceso". El script puede simplemente abrir el dropdown y clickear la primera opción.
- [x] Probado end-to-end sin persistir: ticket `00455703/26` → detalle → modal → fill "test" → **Cancelar** (no guardó).

**Pendiente (queda para la próxima sesión):**

- [ ] **§3.3 — Filtro por número de contacto en la bandeja.** Las opciones del dropdown CAMPO no fueron exploradas. Sin esto, el `dry-run.sh` solo funciona si el ticket está en la primera página de la bandeja (ordenada por fecha).
- [ ] **§8 — Modal "Solicitar correcciones" (Ruta B).** Botón `@e7` identificado pero el modal no fue explorado. No bloquea el MVP (que solo cubre Ruta A).
- [ ] **Probar `dry-run.sh` end-to-end con un ticket real** — ejecutarlo desde cero, ver que el flujo actualizado funciona, tomar screenshot final.

**Exit criteria:** `agent-browser --session ba-colab-v2 state load ~/.claude/state/ba-colab-auth.json && agent-browser --session ba-colab-v2 open /contacto/bandeja` aterriza logueado directamente sin prompt ✅

### Fase 2 — MVP dry-run (pendiente)

**Objetivo:** un script reproducible que automatiza todo excepto el click final.

**Interfaz:**
```bash
./scripts/dry-run.sh <TICKET_NUMBER> <PATH_A_ARCHIVO_DE_RESPUESTA>
```

El script ya está creado con pseudocódigo y placeholders para selectores. Hay que editar los selectores reales después de Fase 1.

**Exit criteria:**

- Correrlo con un ticket real abierto + respuesta corta → screenshot muestra la respuesta pegada en el campo correcto.
- El ticket NO cambió de estado.
- Juli envía manualmente desde el navegador que quedó abierto y confirma que la respuesta llega al usuario final correctamente.

### Fase 3 — Endurecer y documentar (pendiente)

- [ ] Manejo de errores: si un selector falla, screenshot `error-{timestamp}.png` + exit 1 con mensaje claro
- [ ] Documentar en `README.md` cómo re-loguearse cuando la sesión expire
- [ ] Documentar quirks encontrados en `flow-map.md`
- [ ] Añadir ejemplos más ricos en `templates/`

**Exit criteria:** otra persona del equipo puede ejecutar el dry-run siguiendo el README sin ayuda.

### Fase 4 — Futuro (NO ejecutar ahora, dejar documentado)

- **Modo `--live`**: agregar el cambio de estado automático ("EN PROCESO" → "FINALIZADO - EDUCACIÓN") tras confirmación doble.
- **Paralelización**: probar 7-8 sesiones concurrentes con `--session ba-colab-N`.
- **Trigger desde Excel/Sheets**: polling cada N minutos de la columna "Respuesta final OK" en el Sheet del equipo.
- **Integración Mintlify**: cuando la doc esté madura, conectar el pipeline completo: ticket entrante → doc genera respuesta tentativa → humano revisa → skill envía.

## 7. Archivos de referencia

- `../inputs/juan-juli-ticketera.md` — transcripción fuente. Líneas clave: 141-161 (flujo propuesto), 277-297 (plan skill), 465-497 (paralelización), 533-545 (trigger automático)
- Google Doc instructivo BA Colaborativa: `https://docs.google.com/document/d/1ljw6S5FGlWAvrdGv_zmXEnrbaOLOLD1kxi5x5sr9BJY/edit?tab=t.1p702vnavp3q`
- `/Users/ivi/.claude/skills/agent-browser/SKILL.md` — referencia de comandos. Relevante: `state save/load` (272-286), `find role/text/label` (139-151), `--session` (288-294), `screenshot --full` (101)
- `../docs/fuentes.md:138-145` — datos de BA Colaborativa como fuente (ticket cerrado no se puede reabrir, volumen, acceso)

## 8. Riesgos y mitigaciones

| # | Riesgo | Mitigación |
|---|---|---|
| 1 | Ticket cerrado = no reabrible. Error al pegar respuesta es irrecuperable. | Dry-run default. Click final manual. Screenshot obligatorio antes de enviar. |
| 2 | Login puede tener 2FA | Login manual en Fase 1. No bypassear. |
| 3 | Campo "Observaciones" puede ser rich text / iframe | Fase 1 lo detecta con `snapshot -i`. Fallback: `type` carácter a carácter, o `eval` con JS. |
| 4 | Sesión expira | `state save` no es eterno. Documentar re-login como mantenimiento. Detectar redirect a login como señal de expiración. |
| 5 | Bug conocido de "SOLICITAR CORRECCIONES" que tira error | Capturar + loguear + continuar. No romper el flujo. |
| 6 | Credenciales en texto plano en el Google Doc | NO replicarlas en el repo. NO hardcodearlas en scripts. Auth state guardado en `~/.claude/state/` (fuera del repo). |
| 7 | Scope creep: tentación de hacer Fase 4 antes de validar Fase 2 | Este PRD fija el MVP. No tocar Fase 4 hasta que Juli use el dry-run con ≥5 tickets reales. |

## 9. Preguntas abiertas para próxima sesión

- ¿Cuál es el formato exacto del Excel/Sheet de respuestas que se está usando hoy? (columna con ticket number, columna con respuesta final, columna de status). Necesario para Fase 4 (trigger automático). No bloquea MVP.
- ¿Hay un segundo skill complementario que genere la respuesta desde la doc Mintlify, o eso lo maneja Juan por otro lado? Afecta Fase 4, no MVP.

## 10. Verificación end-to-end al finalizar el MVP

**El MVP se considera entregado cuando:**

1. La carpeta `sinigep-doc/resolver-tickets/` existe con la estructura de §5 ✅
2. `./scripts/setup-auth.sh` corre y deja `~/.claude/state/ba-colab-auth.json` válido
3. `./scripts/dry-run.sh <TICKET_REAL> /tmp/test-response.txt` ejecuta sin errores
4. El screenshot en `/tmp/resolver-tickets/` muestra la respuesta efectivamente pegada en Observaciones
5. El ticket NO fue cambiado de estado por el script
6. Juli puede enviar manualmente desde el navegador y el usuario final recibe la respuesta
7. Juli repite el flujo con un segundo ticket en la misma sesión sin tener que re-loguearse
8. El `README.md` es suficiente para que otra persona corra el dry-run por primera vez
