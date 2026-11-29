# TODO — kube-effect

Pendiente real, sin historia. Cada item se implementa **después** de actualizar
doc/requerimientos.md y se cierra con `make lint` en verde + prueba visual del
usuario en el anidado. Estado de features: package/contents/config/features.json.

## Features pendientes

1. **Interior del cubo** (`interior`, ADR-029 — única feature `planned`).
   Claves `ModelFile` (Url) y `ModelScale` (Double): el usuario elige su glTF
   local y se carga con `RuntimeLoader` (`QtQuick3D.AssetUtils`) tal cual, sin
   compilar ni convertir; si falta o no abre, avisar y caer al interior vacío.
   Pasar a `stable` en el catálogo cuando esté verificado.

## Descartado (no reabrir sin evidencia nueva)

- `grabToImage` en runtime sobre un `Texture.sourceItem`: nunca completa y
  perturba la textura (campo 2026-11-28).
- Canto por `ShaderEffect` con GLSL en línea: Qt 6 exige `.qsb` precompilado
  → añadiría un paso de compilación; se quitó.
- Pila hacia dentro (`-z`): dejaba ver el interior por los huecos.
- Modelo de capas de `../kwin-effect-kkube/`: diseño descartado (ADR-028).
