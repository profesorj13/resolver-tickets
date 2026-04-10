#!/usr/bin/env bash
# dry-run.sh — pegar respuesta en un ticket de BA Colaborativa SIN enviar
#
# Uso: ./scripts/dry-run.sh <TICKET_NUMBER> <PATH_A_ARCHIVO_DE_RESPUESTA>
#
# Ejemplo:
#   echo "Buenas tardes, la migración finalizó..." > /tmp/respuesta.txt
#   ./scripts/dry-run.sh 00455703/26 /tmp/respuesta.txt
#
# Qué hace:
#   1. Carga la sesión autenticada guardada por setup-auth.sh
#   2. Navega a la bandeja
#   3. Filtra por número de ticket        ← PENDIENTE DE MAPEAR (ver §3.3 de flow-map.md)
#   4. Selecciona el ticket y abre el detalle ("Ver detalles")
#   5. Expande el panel "Cambios de estado" y clickea "Cambiar estado"
#   6. En el modal: elige la primera opción del dropdown de estado
#      (desde "Iniciado - EDUCACIÓN" la única opción es "GOPAP - En Proceso")
#   7. Pega la respuesta en "Observaciones" (textbox plano, `fill` funciona directo)
#   8. Toma un screenshot full-page del modal lleno
#   9. SE DETIENE — no clickea "Cambiar estado" final, no guarda
#
# Tu turno: revisar el screenshot y clickear manualmente "Cambiar estado" del modal
#           en el navegador que quedó abierto.
#
# ⚠️ IMPORTANTE: el paso 3 (filtrar por número) NO está mapeado todavía.
# Por ahora, el script asume que el ticket está en la primera página de la bandeja.
# Si no lo está, fallará al buscar la fila. Ver TODO más abajo.

set -euo pipefail

# ========== Validación de argumentos ==========

if [[ $# -ne 2 ]]; then
  echo "Uso: $0 <TICKET_NUMBER> <PATH_A_ARCHIVO_DE_RESPUESTA>"
  echo ""
  echo "Ejemplo:"
  echo "  $0 00455703/26 /tmp/respuesta.txt"
  exit 1
fi

TICKET="$1"
RESPONSE_FILE="$2"

if [[ ! -f "$RESPONSE_FILE" ]]; then
  echo "ERROR: no existe el archivo de respuesta: $RESPONSE_FILE"
  exit 1
fi

# Formato esperado del ticket: NNNNNNNN/YY (ej. 00455703/26)
if [[ ! "$TICKET" =~ ^[0-9]+/[0-9]+$ ]]; then
  echo "ERROR: el número de ticket debe tener formato NNNNNNNN/YY (ej. 00455703/26)"
  echo "Recibí: $TICKET"
  exit 1
fi

# ========== Configuración ==========

SESSION="ba-colab-v2"
STATE_FILE="$HOME/.claude/state/ba-colab-auth.json"
SCREENSHOT_DIR="/tmp/resolver-tickets"
TIMESTAMP=$(date +%Y%m%d-%H%M%S)
# Sanitizar el número del ticket para el nombre de archivo (quitar /)
TICKET_SAFE="${TICKET//\//-}"
SCREENSHOT="$SCREENSHOT_DIR/${TICKET_SAFE}-${TIMESTAMP}-dry-run.png"
BANDEJA_URL="https://bacolaborativa-backoffice.buenosaires.gob.ar/contacto/bandeja"
SSO_HOST="identidad-gcaba.apps.buenosaires.gob.ar"

mkdir -p "$SCREENSHOT_DIR"

# ========== Verificaciones ==========

if ! command -v agent-browser &> /dev/null; then
  echo "ERROR: agent-browser no está instalado. Correr: npm install -g agent-browser"
  exit 1
fi

if [[ ! -f "$STATE_FILE" ]]; then
  echo "ERROR: no existe la sesión guardada en $STATE_FILE"
  echo "Correr primero: ./scripts/setup-auth.sh"
  exit 1
fi

RESPONSE_TEXT=$(cat "$RESPONSE_FILE")
if [[ -z "$RESPONSE_TEXT" ]]; then
  echo "ERROR: el archivo de respuesta está vacío."
  exit 1
fi

# ========== Helpers ==========

log() {
  echo "[$(date +%H:%M:%S)] $*"
}

on_error() {
  local err_screenshot="$SCREENSHOT_DIR/${TICKET_SAFE}-${TIMESTAMP}-ERROR.png"
  log "✘ FALLO — intentando screenshot del estado actual..."
  agent-browser --session "$SESSION" screenshot "$err_screenshot" --full 2>/dev/null || true
  log "  Screenshot: $err_screenshot"
  log "  Navegador abierto: inspeccionalo y corre 'agent-browser --session $SESSION close' al terminar."
  exit 1
}
trap on_error ERR

# ========== Flujo principal ==========

log "Cargando sesión autenticada..."
agent-browser --session "$SESSION" state load "$STATE_FILE"

log "Abriendo bandeja..."
agent-browser --session "$SESSION" --headed open "$BANDEJA_URL"
agent-browser --session "$SESSION" wait --load networkidle
# Pausa extra — el backoffice tarda en renderizar la tabla
agent-browser --session "$SESSION" wait 2000

# Detectar sesión expirada — redirect al SSO del gobierno
CURRENT_URL=$(agent-browser --session "$SESSION" get url)
if [[ "$CURRENT_URL" == *"$SSO_HOST"* ]]; then
  log "✘ Sesión expirada (redirect al SSO: $CURRENT_URL)"
  log "  Correr: ./scripts/setup-auth.sh para re-loguearte"
  exit 2
fi

# Verificar que aterrizamos en la bandeja y no en /contacto/creacion
if [[ "$CURRENT_URL" != *"/contacto/bandeja"* ]]; then
  log "⚠️  URL inesperada: $CURRENT_URL"
  log "  Intentando navegar de nuevo a la bandeja..."
  agent-browser --session "$SESSION" open "$BANDEJA_URL"
  agent-browser --session "$SESSION" wait --load networkidle
  agent-browser --session "$SESSION" wait 2000
fi

# ==========================================================
# TODO — Paso 3: Filtrar por número de ticket
# ==========================================================
# PENDIENTE DE MAPEAR. Ver flow-map.md §3.3
#
# El panel "Criterios de búsqueda" tiene un filtro default por "Estado general del
# contacto = Abierto". Para filtrar por número hay que:
#   1. Cambiar el combobox CAMPO de "Estado general del contacto" a "Número de contacto"
#      (o agregar una nueva fila de filtro con el botón [+] verde)
#   2. Meter el número del ticket en el combobox/textbox del VALOR
#   3. Click en "Buscar"
#
# Por ahora, el script asume que el ticket está visible en la primera página
# (ordenada por fecha más reciente). Si no lo está, el paso de selección fallará.
#
# WORKAROUND TEMPORAL: si el ticket no aparece, abrirlo manualmente desde la UI
# y después correr solo el fragmento post-navegación.
log "⚠️  PENDIENTE: filtrado por número (ver TODO en el script)"
log "  Asumiendo que el ticket $TICKET está en la primera página de la bandeja..."

# ==========================================================
# Paso 4: Seleccionar el ticket de la tabla y abrir "Ver detalles"
# ==========================================================

log "Seleccionando el ticket $TICKET en la tabla..."
# Click en la celda que contiene el número del ticket.
# Esto habilita el botón "Ver detalles" del toolbar superior.
agent-browser --session "$SESSION" find text "$TICKET" click
agent-browser --session "$SESSION" wait 500

log "Click en 'Ver detalles'..."
agent-browser --session "$SESSION" find role link --name "Ver detalles" click
agent-browser --session "$SESSION" wait --load networkidle
agent-browser --session "$SESSION" wait 1500

# Verificar que estamos en el detalle
DETAIL_URL=$(agent-browser --session "$SESSION" get url)
if [[ "$DETAIL_URL" != *"/contacto/consulta/"* ]]; then
  log "✘ No se pudo abrir el detalle del ticket. URL actual: $DETAIL_URL"
  exit 3
fi
log "  Detalle abierto: $DETAIL_URL"

# ==========================================================
# Paso 5: Expandir el panel "Cambios de estado" y clickear "Cambiar estado"
# ==========================================================

log "Expandiendo panel 'Cambios de estado'..."
# El heading es un <button> toggle. Click en él expande el acordeón.
agent-browser --session "$SESSION" find role button --name "Cambios de estado" click
agent-browser --session "$SESSION" wait 500

log "Click en 'Cambiar estado' (dentro del panel)..."
# Hay varias ocurrencias de "Cambiar estado" en el DOM (una en el panel, otra en el
# modal una vez abierto). La primera es la del panel.
agent-browser --session "$SESSION" find role button --name "Cambiar estado" click
agent-browser --session "$SESSION" wait 1500

# ==========================================================
# Paso 6: En el modal, elegir estado y pegar observaciones
# ==========================================================

log "Abriendo dropdown de estado..."
# El primer combobox dentro del modal es "Cambiar a estado".
# Desde "Iniciado - EDUCACIÓN" la única opción disponible es "GOPAP - En Proceso"
# (workflow forzado). Click en el combobox despliega la listbox.
#
# NOTA: agent-browser no tiene un selector directo para "el primer combobox del modal".
# Usamos snapshot + ref. Alternativa: find role combobox (primer match).
#
# Aquí usamos el patrón: abrir dropdown → clickear primera opción.
# Si el workflow cambia y hay múltiples estados, hay que parametrizar esto.
agent-browser --session "$SESSION" find role combobox click
agent-browser --session "$SESSION" wait 500

log "Seleccionando primera opción del dropdown de estado..."
# Click en la primera opción de la listbox abierta.
# Para "Iniciado - EDUCACIÓN" esto siempre será "GOPAP - En Proceso".
agent-browser --session "$SESSION" find role option click

log "Pegando respuesta en 'Observaciones'..."
# El campo Observaciones es un <textarea> plano (confirmado 2026-04-09).
# `fill` funciona directo, no hace falta type/eval.
agent-browser --session "$SESSION" find role textbox fill "$RESPONSE_TEXT"

log "Tomando screenshot del modal lleno..."
agent-browser --session "$SESSION" screenshot "$SCREENSHOT" --full

# ========== Salida ==========

echo ""
echo "========================================="
echo " ✔ Dry-run completado para ticket $TICKET"
echo "========================================="
echo ""
echo "  Screenshot: $SCREENSHOT"
echo ""
echo "Próximos pasos:"
echo "  1. Revisar el screenshot:  open '$SCREENSHOT'"
echo "  2. Si la respuesta se ve bien en el campo Observaciones del modal:"
echo "     a. Ir al navegador que quedó abierto"
echo "     b. Clickear el botón 'Cambiar estado' del MODAL (el de abajo)"
echo "     c. El estado pasará a 'GOPAP - En Proceso' y el texto se enviará al usuario"
echo "  3. Si algo se ve mal: clickear 'Cancelar' en el modal — no se guarda nada"
echo ""
echo "El navegador sigue abierto. Cuando termines, correr:"
echo "  agent-browser --session $SESSION close"
