#!/usr/bin/env bash
# setup-auth.sh — login manual one-shot + guardado de sesión
#
# Uso: ./scripts/setup-auth.sh
#
# Qué hace:
#   1. Abre el navegador (--headed) apuntando al backoffice de BA Colaborativa
#   2. Espera a que loguées manualmente (las credenciales están en el Google Doc del equipo)
#   3. Cuando confirmás que ya entraste, guarda el estado en ~/.claude/state/ba-colab-auth.json
#   4. Cierra el navegador
#
# Credenciales: ver doc interno del equipo
#   https://docs.google.com/document/d/1ljw6S5FGlWAvrdGv_zmXEnrbaOLOLD1kxi5x5sr9BJY/edit?tab=t.1p702vnavp3q

set -euo pipefail

SESSION="ba-colab"
STATE_DIR="$HOME/.claude/state"
STATE_FILE="$STATE_DIR/ba-colab-auth.json"
BACKOFFICE_URL="https://bacolaborativa-backoffice.buenosaires.gob.ar/contacto/bandeja"

# Verificar que agent-browser está instalado
if ! command -v agent-browser &> /dev/null; then
  echo "ERROR: agent-browser no está instalado."
  echo "Instalar con: npm install -g agent-browser"
  exit 1
fi

# Crear directorio de state si no existe
mkdir -p "$STATE_DIR"

echo ""
echo "========================================="
echo " Setup de sesión BA Colaborativa"
echo "========================================="
echo ""
echo "Voy a abrir el navegador apuntando al backoffice."
echo "Loguéate manualmente con las credenciales del Google Doc del equipo."
echo ""
echo "URL: $BACKOFFICE_URL"
echo ""
echo "Presiona ENTER para abrir el navegador..."
read -r

# Abrir navegador con sesión persistente
agent-browser --session "$SESSION" --headed open "$BACKOFFICE_URL"

echo ""
echo "El navegador debería estar abierto en el SSO del Gobierno de la Ciudad."
echo ""
echo "1. Loguéate con las credenciales del Google Doc (CUIL/CUIT + contraseña)"
echo "   - Si el login falla la primera vez, reintentar — bug conocido"
echo "   - El reCAPTCHA está roto: ignoralo / ciérralo, el sistema lo deja pasar igual"
echo "2. Después del login aterrizás en 'Contactos > Nuevo contacto' (/contacto/creacion)"
echo "   Eso es normal — el SSO no preserva la URL original."
echo "3. (Opcional) Navegá manualmente a 'Bandeja de entrada' para verificar que funciona."
echo "4. Volvé a esta terminal y presioná ENTER para guardar la sesión"
echo ""
read -r

# Guardar estado de la sesión
echo "Guardando estado en $STATE_FILE..."
agent-browser --session "$SESSION" state save "$STATE_FILE"

# Verificar que se creó el archivo
if [[ -f "$STATE_FILE" ]]; then
  echo "✔ Estado guardado correctamente."
  echo "  Tamaño: $(wc -c < "$STATE_FILE") bytes"
else
  echo "✘ ERROR: el archivo de estado no se creó."
  exit 1
fi

# Cerrar navegador
echo ""
echo "Cerrando navegador..."
agent-browser --session "$SESSION" close || true

echo ""
echo "========================================="
echo " ✔ Setup completo."
echo "========================================="
echo ""
echo "Ahora podés usar ./scripts/dry-run.sh para probar con un ticket."
echo ""
echo "Para verificar que la sesión funciona sin re-loguearte:"
echo "  agent-browser --session $SESSION state load $STATE_FILE"
echo "  agent-browser --session $SESSION open $BACKOFFICE_URL"
