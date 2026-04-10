# flow-map — selectores del backoffice de BA Colaborativa

> **Estado:** STUB. Se llena durante Fase 1 del PRD con output real de `agent-browser snapshot -i`.
>
> **Regenerar cuando:** el HTML del backoffice cambie y los selectores dejen de matchear.

## Cómo usar este documento

Cada sección describe una pantalla del flujo. Para cada elemento interactivo:

- **Locator preferido:** semántico (`find role`, `find text`, `find label`) — más robusto a cambios de HTML
- **Ref fallback:** `@eN` del último snapshot — válido solo mientras la página no recargue
- **Notas:** comportamiento raro, timing, errores conocidos

## URLs del flujo

| Paso | URL |
|---|---|
| Entry point (redirige al SSO si no hay sesión) | `https://bacolaborativa-backoffice.buenosaires.gob.ar/contacto/bandeja` |
| SSO federado (auth Gobierno CABA) | `https://identidad-gcaba.apps.buenosaires.gob.ar/realms/open-id/protocol/openid-connect/auth?...` |
| **Landing post-login (automático)** | `https://bacolaborativa-backoffice.buenosaires.gob.ar/contacto/creacion` |
| Bandeja (navegar explícitamente) | `https://bacolaborativa-backoffice.buenosaires.gob.ar/contacto/bandeja` |
| Detalle ticket | `https://bacolaborativa-backoffice.buenosaires.gob.ar/contacto/consulta/{ID}?rutaAnterior=contacto%2Fbandeja` |

**⚠️ Importante:** el SSO NO preserva la URL original. Aunque arranques apuntando a `/contacto/bandeja`, después del login el backoffice aterriza en `/contacto/creacion` (pantalla de creación de contactos). **Hay que navegar explícitamente a `/contacto/bandeja` después del login** para llegar a la bandeja de tickets.

## 1. Login

**⚠️ IMPORTANTE — Arquitectura de auth:**
El backoffice NO tiene login propio. Redirige automáticamente al **SSO federado del Gobierno de la Ciudad** (OpenID Connect):

```
https://identidad-gcaba.apps.buenosaires.gob.ar/realms/open-id/protocol/openid-connect/auth?...
```

Página de SSO con branding "BA Buenos Aires Ciudad". Mapeado el 2026-04-09:

- [x] Campo usuario (CUIL/CUIT)
  - Locator: `find role textbox --name "Usuario (CUIL/CUIT)"`
  - Ref (efímero): `@e4`
  - Tipo: `textbox` plano
- [x] Campo contraseña
  - Locator: `find role textbox --name "Contraseña"`
  - Ref (efímero): `@e2`
  - Tipo: `textbox` plano
- [x] Botón "Mostrar contraseña"
  - Locator: `find role button --name "Mostrar contraseña"`
  - Ref: `@e3`
  - Uso: opcional, solo para debug visual
- [x] Botón "Ingresar"
  - Locator: `find role button --name "Ingresar"`
  - Ref: `@e5`
- [x] Link "¡Olvidé mi contraseña!"
  - Locator: `find role link --name "¡Olvidé mi contraseña!"`
  - Ref: `@e6`
  - Uso: N/A para la automatización

### reCAPTCHA: no bloqueante (confirmado por Juli 2026-04-09)

El screenshot (`/tmp/resolver-tickets/login-screen.png`) muestra un reCAPTCHA al lado del formulario. **Pero el equipo reportó que el reCAPTCHA está roto en BA Colaborativa — siempre falla, el sistema lo deja pasar igual**. En la práctica actúa como un no-op.

**Implicaciones:**

1. **MVP (dry-run con `state save` manual):** no afecta. Juli se loguea a mano la primera vez.
2. **Futuro — automatizar login con env vars:** **técnicamente posible** porque el CAPTCHA no bloquea. Se puede agregar después si hace falta (F-2 opcional). Para el MVP, mantener login manual + `state save` es más simple y seguro.
3. **No instalar servicios de resolución de CAPTCHAs** — innecesario.

**Quirk conocido (del doc oficial):** el login puede fallar la primera vez — reintentar manualmente.

**URL post-login confirmada (2026-04-09):** `https://bacolaborativa-backoffice.buenosaires.gob.ar/contacto/creacion`. El SSO NO preserva la URL original, así que aunque arranques en `/contacto/bandeja`, aterrizás en `/contacto/creacion`. **Solución:** después de detectar que estás logueado, navegar explícitamente a `/contacto/bandeja`.

## 1.1. Landing post-login — `/contacto/creacion` (pantalla "Nuevo contacto")

Mapeado 2026-04-09. Elementos del header (persisten en todas las pantallas del backoffice):

- [x] Header brand: heading "BA Colaborativa" (level=3)
  - Locator: `find role heading --name "BA Colaborativa"`
- [x] Botón dropdown "Contactos" (menú principal)
  - Locator: `find role button --name "Contactos"`
  - Ref: `@e3`
  - Estado: `expanded=false` por default, `expanded=true` al abrir
- [x] Link "Ciudadanos" (menú principal)
  - Locator: `find role link --name "Ciudadanos"`
- [x] Botón usuario logueado (dropdown de perfil)
  - Locator: `find role button --name "Cristian Ariel García"` *(el nombre depende del usuario)*
  - Genérico: `find role button` último del header
  - Uso: confirmar que hay sesión activa (si no aparece, estás en login)

## 2. Navegación a bandeja

**Flujo:** click en dropdown "Contactos" → click en "Bandeja de entrada".

Mapeado 2026-04-09:

- [x] Botón dropdown "Contactos"
  - Locator: `find role button --name "Contactos"`
  - Ref: `@e3`
- [x] Link submenú "Bandeja de entrada" (aparece después de abrir el dropdown)
  - Locator: `find role link --name "Bandeja de entrada"`
  - Ref (después de abrir dropdown): `@e9`
- [x] Link submenú "Búsqueda"
  - Locator: `find role link --name "Búsqueda"`
- [x] Link submenú "Nuevo contacto"
  - Locator: `find role link --name "Nuevo contacto"`

**Alternativa más simple:** navegar directo con `open https://bacolaborativa-backoffice.buenosaires.gob.ar/contacto/bandeja`. Funciona si ya hay sesión activa.

## 3. Bandeja de entrada — panel "Criterios de búsqueda"

**URL:** `/contacto/bandeja`
**Volumen observado:** 484 tickets totales, paginados 10 por página (2026-04-09). Incluye tickets SINIGEP: "Educación - Plataformas y sistemas - Inconvenientes técnicos con SINIGEP - ...".

### 3.1. Layout del panel de filtros

El panel "Criterios de búsqueda" está en la parte superior, expandible/colapsable con chevron. Por default viene con UN filtro aplicado: `Estado general del contacto = Abierto`.

Estructura de cada fila de filtro: **CAMPO** (combobox) + **OPERADOR** (combobox, ej "es", "contiene") + **VALOR** (combobox o textbox) + botón `[+]` verde para agregar fila.

### 3.2. Elementos mapeados (2026-04-09)

- [x] Heading del panel
  - Locator: `find role heading --name "Criterios de búsqueda"`
- [x] Botón toggle colapsar/expandir panel
  - Locator: `find role button --name "Criterios de búsqueda"`
  - Ref: `@e15`
  - Estado: `expanded=true` muestra los filtros
- [x] Dropdown "Filtros guardados"
  - Locator: primer `combobox` en la toolbar superior del panel
  - Ref: `@e38` (disabled por default)
- [x] Botón "Cargar" (filtros guardados)
  - Locator: `find role button --name "Cargar"`
  - Ref: `@e19` (disabled si no hay filtro seleccionado)
- [x] Botón "Guardar"
  - Locator: `find role button --name "Guardar"`
  - Ref: `@e20` (disabled si no hay cambios)
- [x] Botón "Guardar como"
  - Locator: `find role button --name "Guardar como"`
  - Ref: `@e21`
- [x] Botón "Eliminar" (filtro guardado)
  - Locator: `find role button --name "Eliminar"`
  - Ref: `@e22`
- [x] **Fila de filtro por default (Estado general = Abierto):**
  - Combobox del CAMPO: `@e224` (valor actual: "Estado general del contacto")
  - Combobox del OPERADOR: `@e225` (valor: "es")
  - Combobox del VALOR: `@e226` (valor: "Abierto")
  - Botón `[+]` agregar fila: `@e39` (sin label visible)
- [x] **Botón "Limpiar"** (vaciar todos los filtros)
  - Locator: `find role button --name "Limpiar"`
  - Ref: `@e16`
- [x] **Botón "Buscar"** (aplicar filtros)
  - Locator: `find role button --name "Buscar"`
  - Ref: `@e17`

### 3.3. TODO: filtrar por número de contacto (PENDIENTE)

Para filtrar por número de ticket, hay que:

1. **Cambiar el combobox del CAMPO** de "Estado general del contacto" a "Número de contacto" — falta verificar el texto exacto de la opción
2. **Elegir operador** ("es" debería funcionar — verificar si existe "contiene" para búsqueda parcial)
3. **Meter el número** en el combobox/textbox del VALOR
4. **Click "Buscar"** `@e17`

**Pendiente mapear:**
- Lista completa de opciones del dropdown CAMPO (click en `@e224` y ver qué aparece)
- Tipo del input del VALOR para "Número de contacto" (¿es textbox libre o dropdown con autocomplete?)
- Formato del número: los tickets en la tabla muestran formato `NNNNNNNN/YY` (ej. `00455703/26`) — verificar si el filtro acepta con o sin el `/26`

## 4. Tabla de resultados

Columnas observadas (2026-04-09):

| Columna | Ejemplo | Nota |
|---|---|---|
| Número | `00455703/26` | Formato `NNNNNNNN/YY` |
| Asignado a | "No asignado" | |
| Prestación | "Educación - Plataformas y sistemas - Inconvenientes técnicos con SINIGEP - ..." | |
| Prioridad | (vacío) | |
| Etiqueta | (vacío) | |
| Tipo de prestación | "Solicitud" | |
| Estado general | "Abierto" | |
| Estado de esquema | "Iniciado - EDUCACIÓN" | |
| Ubicación | (vacío) | |
| Espacio público | (vacío) | |
| Ciudadano | "Karina Lorena Bossio Robledo" | |
| Documento | "DNI 24752793" | |
| Fecha de inicio | "09/04/2026, 17:42:36" | |
| Fecha de última modificación | "09/04/2026, 17:42:36" | |
| Temática | "EDUCACIÓN" | |
| Responsable | "GOPAP" | |
| Comuna | (vacío) | |
| Canal | "GCS Web - Ciudadano" | |

**Elementos de acción sobre la tabla:**

- [x] Botón "Exportar" (toolbar)
  - Locator: `find role button --name "Exportar"`
  - Ref: `@e9`
- [x] Botón "Cambiar estado" (toolbar, disabled hasta seleccionar una fila)
  - Locator: `find role button --name "Cambiar estado"`
  - Ref: `@e10`
- [x] **Link "Ver detalles"** (toolbar, abre el ticket seleccionado)
  - Locator: `find role link --name "Ver detalles"`
  - Ref: `@e11`
- [x] **Cómo seleccionar una fila:** click en cualquier celda del ticket (confirmado 2026-04-09)
  - Locator por celda del número: `find text "{TICKET_NUMBER}"` (ej. `00455703/26`)
  - Row group (fila entera): `find role rowgroup` (uno por ticket, `[tabindex]` y `focusable`)
  - **Verificación:** después del click, el botón "Cambiar estado" `@e10` deja de estar `disabled`

## 5. Detalle del ticket (`/contacto/consulta/{ID}`)

**URL pattern:** `https://bacolaborativa-backoffice.buenosaires.gob.ar/contacto/consulta/{INTERNAL_ID}?rutaAnterior=contacto%2Fbandeja`

**⚠️ Nota importante:** el `{INTERNAL_ID}` (ej. `7268900`) **NO es el mismo** que el número visible del ticket (`00455703/26`). No existe un mapeo directo desde el número visible — hay que llegar al detalle por el flujo de bandeja + click en "Ver detalles", NO por URL construida.

**Mapeado 2026-04-09 con el ticket `00455703/26` (ID interno 7268900):**

### 5.1. Header del detalle

- [x] Heading del ticket
  - Locator: `find role heading --name "Contacto: {TICKET_NUMBER}"` (ej. "Contacto: 00455703/26")
  - Ref: `@e6`
- [x] Botón "Etiqueta" (genérica clickable)
  - Ref: `@e13`
- [x] Botón "Asignaciones"
  - Locator: `find role button --name "Asignaciones"`
  - Ref: `@e15`
- [x] Botón "Imprimir"
  - Locator: `find role button --name "Imprimir"`
  - Ref: `@e16`
- [x] **Botón "Solicitar correcciones"** (acceso directo a Ruta B, ver §8)
  - Locator: `find role button --name "Solicitar correcciones"`
  - Ref: `@e7`

### 5.2. Paneles/acordeones del detalle (todos `expanded=false` por default)

| Panel | Heading locator | Ref del botón toggle |
|---|---|---|
| Interacciones | `find role heading --name "Interacciones"` | `@e17` |
| **Cambios de estado** | `find role heading --name "Cambios de estado"` | **`@e18`** |
| Archivos del contacto | `find role heading --name "Archivos del contacto"` | `@e19` |
| Cuestionario | `find role heading --name "Cuestionario"` | `@e20` |
| Información adicional del contacto | `find role heading --name "Información adicional del contacto"` | `@e21` |

### 5.3. Botones de navegación al pie

- [x] Botón "Volver"
  - Locator: `find role button --name "Volver"`
  - Ref: `@e22`
- [x] Botón "Ir al inicio"
  - Locator: `find role button --name "Ir al inicio"`
  - Ref: `@e23`

## 6. Panel "Cambios de estado" (`@e18` expandido)

Al expandir el acordeón `@e18`, aparecen:

- [x] **Botón "Cambiar estado"** (abre el modal de §7)
  - Locator: `find role button --name "Cambiar estado"` (primera ocurrencia, dentro del panel)
  - Ref: `@e24` (o `@e25` después de otras interacciones)
- [x] Botón "Derivar contacto"
  - Locator: `find role button --name "Derivar contacto"`
  - Ref: `@e25` (o `@e26`)
- [x] Botón "Ver detalle" (disabled por default, se habilita al seleccionar una fila del historial)
  - Ref: `@e26` (o `@e31`)
- [x] **Tabla de historial** con columnas:
  - Fecha | Tipo de acción | Estado | Responsable | Prestación | Usuario
- [x] Ejemplo de fila inicial (estado "Alta"):
  - Fecha: `09/04/2026, 17:42:36`
  - Tipo de acción: `Alta`
  - Estado: `Iniciado - EDUCACIÓN` ← **estado inicial del ticket**
  - Responsable: `GOPAP`
  - Prestación: `Educación - Plataformas y sistemas - ...`
  - Usuario: `GCS Web`

**⚠️ Ref del botón "Cambiar estado" es inestable** — cambia con cada interacción (vimos `@e24` y luego `@e25`). Usar **siempre** el locator semántico `find role button --name "Cambiar estado"` (primera ocurrencia en el DOM, la del panel).

## 7. Modal "Cambio de estado" (Ruta A — finalización con respuesta)

**Cómo se abre:** click en §6 botón "Cambiar estado" → aparece un modal centrado encima del detalle.

**⚠️⚠️ HALLAZGO CRÍTICO (2026-04-09):** el modal muestra:
- **"Estado actual: Iniciado - EDUCACIÓN"** (label informativo)
- **"Cambiar a estado *"** (dropdown obligatorio) → desde "Iniciado - EDUCACIÓN" la **única opción disponible** es `GOPAP - En Proceso` (ya pre-selected). Esto significa que el workflow del sistema FUERZA la transición siguiente. No hay ambigüedad para el script.
- **"Motivo"** (dropdown) → queda con "Sin motivos disponibles" y `disabled` cuando elegís En Proceso. No aplica para esta transición.
- **"Información adicional"** (sección) con:
  - Label "Observaciones"
  - **Textbox plano `<textarea>`** ← AQUÍ va el texto de la respuesta
- **"Adjuntos interno:"** con botón "Agregar" (file upload, opcional)
- **"Adjuntos ciudadano:"** con botón "Agregar" (file upload, opcional)
- Botones al pie: **Cancelar** / **Cambiar estado** (el segundo confirma)

### 7.1. Elementos mapeados

- [x] Heading del modal
  - Locator: `find role heading --name "Cambio de estado"` (level=3)
  - Ref: `@e24` (sí, colisión con el botón — cambió después de expandir el panel)
- [x] **Dropdown "Cambiar a estado"**
  - Locator: primer `combobox` dentro del modal
  - Ref: `@e37`
  - Comportamiento: al hacer click, aparece un `listbox "Options List"` con UNA opción `[selected]`: **"GOPAP - En Proceso"** (ref `@e39`)
- [x] Dropdown "Motivo"
  - Ref: `@e38`
  - Comportamiento: se habilita o no según el estado elegido. Para "GOPAP - En Proceso" queda `disabled` con texto "Sin motivos disponibles".
- [x] **Campo "Observaciones"** ← el que pega la respuesta
  - Locator: `find role textbox` dentro de la sección "Información adicional"
  - Ref: `@e28`
  - **Tipo: `<textarea>` plano — `fill` funciona directo** ✅
  - **Verificación:** `agent-browser fill @e28 "test"` + `get value @e28` → devolvió `"test"`
  - **Esto mata el riesgo #3 del PRD (rich text / iframe).** El MVP puede usar `fill` sin fallback.
- [x] Heading "Adjuntos interno:"
  - Ref: `@e32`
  - Botón "Agregar" al lado: `@e33`
- [x] Heading "Adjuntos ciudadano:"
  - Ref: `@e34`
  - Botón "Agregar" al lado: `@e35`
- [x] **Botón "Cancelar"** (descarta cambios y cierra modal)
  - Locator: `find role button --name "Cancelar"`
  - Ref: `@e29`
- [x] **Botón "Cambiar estado" (confirmar y guardar)**
  - Locator: `find role button --name "Cambiar estado"` (ÚLTIMA ocurrencia en DOM, dentro del modal)
  - Ref: `@e30`
  - **⚠️ NO clickear en dry-run.** Este es el botón que efectivamente persiste el cambio en el ticket y envía la respuesta al usuario.

### 7.2. Verificación del cancel (2026-04-09)

Probamos el flujo end-to-end hasta llenar el textbox con `"test"` + click en Cancelar → el modal se cierra y el ticket queda intacto (estado sigue en "Iniciado - EDUCACIÓN", la fila de historial "Alta" es la única). Confirmado que **el modal solo persiste al clickear el "Cambiar estado" final, no en el cancelar**.

## 8. Ruta B — Solicitar correcciones (PENDIENTE MAPEAR)

**Acceso directo:** botón "Solicitar correcciones" en el header del detalle (§5.1, ref `@e7`).

**Flujo según el doc oficial** (NO mapeado todavía):
1. Click en "Solicitar correcciones" `@e7`
2. Aparece un form/modal con checkbox "Cuestionario"
3. Tildar "Cuestionario" → habilita textbox de respuesta
4. Escribir la respuesta en el textbox
5. Escribir también en "Observaciones" (campo arriba)
6. Confirmar

⚠️ **Bug conocido (del doc oficial):** al enviar tira error visible en pantalla. El mensaje llega al usuario igual. El script debe:
1. Intentar el flujo
2. Detectar el error (diálogo, toast, etc.)
3. Loguear que ocurrió
4. Asumir que el mensaje se mandó (NO reintentar — podría duplicar)

**Lo que queda por mapear:** los refs del modal de solicitar correcciones, el checkbox Cuestionario, el textbox de respuesta, y el comportamiento exacto del error conocido. **No es bloqueante para el MVP** (que solo cubre Ruta A / finalización directa).

## 9. Detección de sesión expirada

**Hallazgo 2026-04-09:**

- El backoffice NO tiene una URL `/login` propia. Redirige al SSO federado del Gobierno.
- Cuando la sesión expira, las URLs del backoffice redirigen a `https://identidad-gcaba.apps.buenosaires.gob.ar/realms/open-id/protocol/openid-connect/auth?...`
- **Señal a detectar:** `get url` después de navegar contiene el host `identidad-gcaba.apps.buenosaires.gob.ar`
- **Acción:** correr `setup-auth.sh` para re-loguearse manualmente

**Señal secundaria:** si el callback OAuth retorna con un `code` ya consumido, el backoffice se queda colgado en un loader spinner — ese es el "loader raro" que el equipo reporta. **Solución:** cerrar la sesión de `agent-browser` y volver a abrir (los cookies del SSO se preservan en el profile, pero el URL queda limpio sin query params stale).

## Notas generales

- El backoffice puede ser lento — usar `wait --load networkidle` después de cada navegación.
- La primera carga de la bandeja puede tardar (hay muchos tickets). Considerar `wait 3000` antes de `snapshot`.
- Si el `snapshot -i` devuelve demasiados elementos, scopearlo con `-s "#contenedor-principal"`.
