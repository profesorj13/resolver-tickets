# resolver-tickets — quick-start

Skill de Claude Code para automatizar el **paso manual más lento** del flujo de soporte: pegar respuestas en el backoffice de **BA Colaborativa**.

> Lectura obligatoria antes de empezar: [PRD.md](./PRD.md)
>
> Documento canónico del flujo BA Colaborativa (credenciales ahí): <https://docs.google.com/document/d/1ljw6S5FGlWAvrdGv_zmXEnrbaOLOLD1kxi5x5sr9BJY/edit?tab=t.1p702vnavp3q>

## Qué hace

Dado un número de ticket y una respuesta (en un archivo de texto), `resolver-tickets`:

1. Entra al backoffice ya logueado (usando una sesión guardada)
2. Busca el ticket por su número
3. Abre el detalle
4. Pega la respuesta en el campo "Observaciones"
5. Toma un screenshot full-page
6. **SE DETIENE** — no cambia el estado del ticket, no envía

Juli revisa el screenshot y, si está OK, hace el último click manualmente en el navegador que quedó abierto.

## Qué NO hace (todavía)

- **No envía la respuesta.** El modo `--live` está documentado pero no implementado. Ver PRD §4 F-3.
- **No genera respuestas.** Solo pega texto que le das. La generación (ChatGPT o Mintlify) se hace por otro lado.
- **No gestiona tickets en paralelo.** Un ticket por invocación. La paralelización es Fase 4.
- **No funciona con tickets cerrados.** BA Colaborativa no permite reabrirlos.

## Requisitos

- `agent-browser` instalado (viene de `npm install -g agent-browser`). Verificar con `agent-browser --version`.
- Sesión autenticada guardada en `~/.claude/state/ba-colab-auth.json`. Se crea corriendo `./scripts/setup-auth.sh` una vez.
- Un archivo de texto con la respuesta (sin HTML — markdown plano o texto pelado).

## Uso (una vez que Fase 1 y 2 estén terminadas)

### Primera vez (setup)

```bash
./scripts/setup-auth.sh
# Abre el navegador. Loguearse manualmente con las credenciales del Google Doc.
# El script guarda la sesión y cierra el browser.
```

### Para cada ticket

```bash
# 1. Guardar la respuesta en un archivo
echo "Buenas tardes, la migración ya ha finalizado..." > /tmp/respuesta.txt

# 2. Correr el dry-run
./scripts/dry-run.sh 7237615 /tmp/respuesta.txt

# 3. Revisar el screenshot que imprime el script
open /tmp/resolver-tickets/7237615-*.png

# 4. Si está OK, ir al navegador que quedó abierto y clickear "Cambiar estado → FINALIZADO - EDUCACIÓN"
```

## Cuándo NO usarlo

- **Ticket ya cerrado** → BA Colaborativa no permite reabrir, no hay nada que hacer desde el backoffice.
- **Respuesta con formato rico** (tablas, imágenes inline, etc.) → el skill solo maneja texto plano en "Observaciones".
- **Necesitás pedir correcciones al usuario** (ruta B del flujo BA Colaborativa) → todavía no está implementada, el MVP solo cubre la ruta de finalización directa.
- **Hay un bug conocido de "SOLICITAR CORRECCIONES"** que tira error en pantalla pero igual manda el mensaje. Si vas por esa ruta, hacelo a mano hasta que el skill lo tolere.

## Troubleshooting

### El script dice "session expired" o me redirige al login

La sesión guardada caducó. Correr de nuevo `./scripts/setup-auth.sh` para re-loguearse.

### Un selector no matchea

Re-correr `agent-browser --session ba-colab snapshot -i` en la página que falló y actualizar `flow-map.md` con los nuevos refs. El HTML del backoffice puede cambiar entre despliegues.

### Quiero ver qué está pasando

El script corre en modo `--headed` por defecto — el navegador es visible. Si no ves nada, revisar que `DISPLAY` esté seteado (Linux) o que no haya otro proceso de Playwright colgado.

## Mantenimiento

- **Cuando la sesión expira (semanal/mensual?):** re-correr `setup-auth.sh`.
- **Cuando el backoffice cambia de UI:** re-correr `snapshot -i` y actualizar `flow-map.md` + los selectores dentro de `scripts/dry-run.sh`.
- **Cuando se acumulan screenshots en `/tmp/resolver-tickets/`:** borrar, son ephemerales.

## Archivos clave

- [`PRD.md`](./PRD.md) — documento de contexto, scope y decisiones
- [`flow-map.md`](./flow-map.md) — selectores mapeados del backoffice
- [`scripts/setup-auth.sh`](./scripts/setup-auth.sh) — login manual one-shot
- [`scripts/dry-run.sh`](./scripts/dry-run.sh) — flujo MVP (pegar respuesta + screenshot, sin enviar)
- [`templates/response-example.txt`](./templates/response-example.txt) — ejemplo de formato de respuesta

## Contexto del proyecto

Este componente nace de la reunión Juan-Juli del 2026-04-09 (ver `../inputs/juan-juli-ticketera.md`). Es complementario a la documentación Mintlify de SINIGEP que lleva Juan: la doc genera las respuestas tentativas, este skill las pega en BA Colaborativa.
