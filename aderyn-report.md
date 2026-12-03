# Informe de auditoría - Aderyn

## Estado de la herramienta

No fue posible ejecutar el análisis con Aderyn.

Durante el intento de instalación mediante npm, el paquete
@cyfrin/aderyn devolvió un error 404.

También se intentó utilizar el instalador oficial de GitHub,
que informó que Aderyn había sido retirado y que sus descargas
oficiales de instalación y actualización ya no estaban disponibles.

Por este motivo, no se generaron resultados de análisis con Aderyn.
No se atribuyen hallazgos ni resultados a esta herramienta.

## Alternativa utilizada

Se realizó el análisis estático con Slither.

Comando:
slither . --filter-paths "lib|test|script"

Resumen:
- High: 0
- Medium: 0
- Low: 0
- Informational: 1
- Optimization: 0

El informe detallado se encuentra en slither.json.
