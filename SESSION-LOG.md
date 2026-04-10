# Session Log — resolver-tickets

> Bitácora de sesiones de trabajo. La entrada más reciente arriba. Leer antes de retomar.

---

## 2026-04-09 — Fase 0 completa + Fase 1 al 95%

### Qué se hizo

1. **Fase 0 completa:**
   - `npm install -g agent-browser` (v0.25.3, binario en `/opt/homebrew/bin/agent-browser`)
   - Estructura de carpetas creada: `resolver-tickets/` con `PRD.md`, `README.md`, `flow-map.md`, `scripts/`, `templates/`
   - Scripts iniciales: `setup-auth.sh` y `dry-run.sh` con placeholders

2. **Fase 1 ejecutada interactivamente:**
   - Navegador levantado con `agent-browser --session ba-colab --headed open https://bacolaborativa-backoffice.buenosaires.gob.ar/contacto/bandeja`
   - **Redirect confirmado al SSO** del Gobierno de la Ciudad (OpenID Connect en `identidad-gcaba.apps.buenosaires.gob.ar`)
   - Login form mapeado (pero no se necesitó loguearse — cookies del SSO ya estaban en el profile)
   - **Bug del "loader raro" diagnosticado**: OAuth code consumido previamente + session contaminada. Solución: usar un session name nuevo (`ba-colab-v2`) → el profile mantiene las cookies SSO pero el URL queda limpio
   - Entramos autenticados como "Cristian Ariel García" (el usuario del equipo que ya estaba en el profile)
   - **State guardado** en `~/.claude/state/ba-colab-auth.json` (7930 bytes)
   - Landing confirmado: `/contacto/creacion`
   - Navegación a `/contacto/bandeja` — **484 tickets** en la bandeja (coincide con el briefing)
   - Mapeo completo del panel "Criterios de búsqueda" y la tabla de tickets
   - **Flujo end-to-end ejecutado** con el ticket `00455703/26`:
     - Click en la celda → seleccionó la fila
     - Click en "Ver detalles" → navegó a `/contacto/consulta/7268900`
     - Expandí panel "Cambios de estado"
     - Click en botón "Cambiar estado" → abrió modal
     - Click en combobox de estado → listbox mostró UNA sola opción: "GOPAP - En Proceso" (pre-selected)
     - Click en la opción → seleccionada
     - `fill @e28 "test"` → funcionó directo (confirmado `<textarea>` plano)
     - Screenshot del modal lleno
     - Click en "Cancelar" → modal cerrado sin persistir
   - Navegador cerrado limpiamente

3. **Documentación actualizada:**
   - `flow-map.md` §1-§9 completo con todos los refs y locators reales
   - `PRD.md` Fase 1 marcada como 95% completa
   - `scripts/dry-run.sh` reescrito con el flujo real (locators semánticos, ya no placeholders)

### Screenshots capturados

- `/tmp/resolver-tickets/login-screen.png` — pantalla de login del SSO (con reCAPTCHA visible)
- `/tmp/resolver-tickets/post-callback.png` — el "loader raro" (para documentación del bug)
- `/tmp/resolver-tickets/post-login-v2.png` — aterrizaje en `/contacto/creacion`
- `/tmp/resolver-tickets/bandeja-real.png` — bandeja con los 484 tickets
- `/tmp/resolver-tickets/criterios.png` — panel de criterios de búsqueda expandido
- `/tmp/resolver-tickets/detalle-ticket.png` — detalle del ticket `00455703/26`
- `/tmp/resolver-tickets/cambio-estado.png` — modal de cambio de estado apenas abierto
- `/tmp/resolver-tickets/form-lleno.png` — modal con "test" en Observaciones, antes de cancelar

> ⚠️ `/tmp/resolver-tickets/` es ephemero. Si necesitás revisarlos en otra sesión, copialos a otro lugar antes de que el sistema los borre.

### Hallazgos críticos (para que no se pierdan)

1. **reCAPTCHA NO bloqueante** — está roto en BA Colaborativa, el sistema deja pasar igual.

2. **Cookies SSO persisten entre sessions de `agent-browser`** — los session names no aíslan el profile del browser. Usar `--session X` vs `--session Y` comparte cookies del mismo user data dir. Esto es un feature útil para `state save/load`: una vez logueado, no hace falta re-loguearse al cambiar el session name.

3. **OAuth callback se "quema"** — si el browser se reabre con el mismo query string del callback anterior, el backend rechaza el code y el frontend se queda colgado. Para evitarlo: (a) usar session name nuevo, o (b) navegar directo a una URL sin query params.

4. **Landing post-login = `/contacto/creacion`**, NO la bandeja. El SSO no preserva la URL original. El script tiene que navegar explícitamente a `/contacto/bandeja` después del login.

5. **El ID interno del ticket (en la URL `/contacto/consulta/{ID}`) NO es el número visible.**
   Ejemplo: visible `00455703/26` → interno `7268900`. No hay mapeo directo, hay que ir por el flujo de bandeja.

6. **Campo "Observaciones" es `<textarea>` plano** — `agent-browser fill` funciona directo. **Mata el riesgo #3 del PRD** (no es rich text, no es iframe).

7. **Workflow de estados forzado** — desde "Iniciado - EDUCACIÓN" la única transición disponible es "GOPAP - En Proceso". El `dry-run.sh` puede simplemente abrir el dropdown y clickear la primera opción sin preocuparse por el texto.

8. **Refs de `agent-browser` cambian con cada interacción** — los `@eN` no son estables. Usar siempre locators semánticos (`find role button --name "..."`) en los scripts finales. Los refs solo sirven para mapeo interactivo.

9. **"Cambiar estado" aparece 2-3 veces en el DOM** — una en el panel (para abrir el modal), otra en el modal (para confirmar). Al usar `find role button --name "Cambiar estado"` agarra la primera del DOM. Si hay que ser específico del modal, habrá que usar refs o scope por contenedor.

### Bugs del sistema (no nuestros)

- **"Loader raro"**: callback OAuth con code consumido → POST `/auth/login/openid` queda colgado sin responder. Frontend entra en loop infinito de spinner. Mitigación: abrir browser fresh.

- **reCAPTCHA roto**: siempre falla pero el sistema lo deja pasar. No afecta el flujo pero es un código muerto en la UI.

- **Login SSO falla la primera vez** (del doc oficial) — reintentar.

- **"Solicitar correcciones" tira error visible pero igual manda el mensaje** (del doc oficial) — no mapeado todavía, pero documentado en §8 de `flow-map.md`.

### Estado del sistema al cerrar sesión

- Navegador: **cerrado** (ambas sessions `ba-colab` y `ba-colab-v2`)
- State file: `~/.claude/state/ba-colab-auth.json` presente (7930 bytes)
- Branch de git: N/A (este proyecto no usa git todavía)
- Tickets en BA Colaborativa: **ninguno modificado** (el "test" fue cancelado)

---

## Próxima sesión — cómo retomar

### 1. Verificar que nada se rompió desde la última vez

```bash
# agent-browser sigue instalado?
agent-browser --version    # esperado: 0.25.3+

# state file existe?
ls -la ~/.claude/state/ba-colab-auth.json

# ¿la sesión sigue válida? (prueba no-destructiva)
agent-browser --session ba-colab-v2 state load ~/.claude/state/ba-colab-auth.json
agent-browser --session ba-colab-v2 --headed open https://bacolaborativa-backoffice.buenosaires.gob.ar/contacto/bandeja
agent-browser --session ba-colab-v2 wait 3000
agent-browser --session ba-colab-v2 get url
# Si la URL contiene 'identidad-gcaba' → sesión expirada, correr setup-auth.sh
# Si contiene 'contacto/bandeja' o 'contacto/creacion' → sigue logueado ✓
```

### 2. Lo que falta mapear (en orden de prioridad)

**Prioridad ALTA (necesario para que `dry-run.sh` funcione con cualquier ticket):**

1. **Filtro por número de contacto en la bandeja** — `flow-map.md` §3.3
   - Click en el combobox CAMPO (el que dice "Estado general del contacto")
   - Ver las opciones del listbox que aparece — necesitamos el texto exacto de "Número de contacto" (o como se llame)
   - Probar con un número real (`00455703/26` o similar) — ver si acepta con/sin `/26`
   - Click en "Buscar" y verificar que filtra bien
   - Actualizar `dry-run.sh` paso 3 (actualmente tiene un TODO bloqueando)

**Prioridad MEDIA:**

2. **Probar `dry-run.sh` end-to-end** con un ticket real — una vez mapeado el filtro
   - Crear un `/tmp/test-response.txt` con una respuesta de prueba
   - Correr `./scripts/dry-run.sh 00455703/26 /tmp/test-response.txt`
   - Verificar que llega al modal con la respuesta pegada
   - Clickear Cancelar manualmente
   - Si algo falla, debugear con screenshots

**Prioridad BAJA (post-MVP):**

3. **Mapear Ruta B — "Solicitar correcciones"** — `flow-map.md` §8
4. **Mapear el flujo de finalización completa** (click en "Cambiar estado" del modal) — Ruta A full
5. **Agregar modo `--live`** al script con doble confirmación

### 3. Comando único para retomar la exploración

```bash
cd /Users/ivi/Desktop/repos-educabot/sinigep-doc/resolver-tickets

# Levantar navegador con sesión ya autenticada (si el state sigue válido)
agent-browser --session ba-colab-v2 state load ~/.claude/state/ba-colab-auth.json
agent-browser --session ba-colab-v2 --headed open https://bacolaborativa-backoffice.buenosaires.gob.ar/contacto/bandeja
agent-browser --session ba-colab-v2 wait --load networkidle
agent-browser --session ba-colab-v2 wait 3000

# Ya en la bandeja: expandir panel de criterios si está colapsado
agent-browser --session ba-colab-v2 find role button --name "Criterios de búsqueda" click

# Click en el primer combobox (el del CAMPO) para ver las opciones de filtro
agent-browser --session ba-colab-v2 find role combobox click
agent-browser --session ba-colab-v2 snapshot -i | grep -A1 option
```
