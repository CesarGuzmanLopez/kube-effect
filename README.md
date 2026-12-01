# Kube Effect

Cubo de escritorios para KWin (clon del cubo virgen de KDE) en **QML puro**:
nada que compilar, todo en runtime con QtQuick3D. Requiere **Plasma 6 /
KWin 6.8+ en Wayland**.

## Qué hace

- Escribe los escritorios virtuales en un cubo: polígono N-gono o cilindro
  isométrico; con 1-2 escritorios usa la hoja plana o el tambor de tres
  posiciones.
- Casco configurable: color, degradado (lineal/radial, fijo o girando con el
  centro), imagen 360 equirectangular (SkyBox) o vídeo de fondo.
- Tapas superior e inferior con marcador de orientación (flecha + cuadrante).
- Capas de ventana 3D opt-in: cada ventana flota delante de su cara según su
  orden de apilado, con hueco exacto en el grab, grosor (losa con canto
  iluminado) y presupuesto de coste por caras (LOD).
- Interior decorativo: un solo objeto — tu modelo 3D (.glb/.gltf/.obj local),
  una imagen 2D (PNG con alpha) o formas de fábrica procedurales — con
  anclas, offsets con signo (porcentaje o píxeles), marco
  Sólido/Vista/Quieto, rotación propia y luz orientable.
- Suelo espejo configurable: tapete semitransparente bajo el cubo con reflejo
  geométrico real (copia volteada, exacta a cualquier ángulo, sin pases post).
  El casco se refleja siempre; las ventanas-capa y el objeto interior son
  opcionales (pestaña Reflejo). Las ventanas comparten las texturas ya
  capturadas (cero capturas extra); el interior carga una segunda copia de su
  fuente mientras el suelo se ve.

## Usar

- Atajo: **Meta+K** (se cambia en Preferencias del sistema → Atajos de
  teclado → KWin → «Toggle Kube Effect»).
- Activación por bordes de pantalla (configurable).
- Ajustes: engranaje del efecto en Preferencias del sistema → Gestión de
  ventanas → Efectos de escritorio → Kube Effect (pestañas Shape,
  Background, Appearance, Windows, Interior, Reflejo, Input, Advanced).

## Instalar

Desde la tienda: Preferencias del sistema → Gestión de ventanas → Efectos de
escritorio → «Obtener nuevos efectos…» → **Kube Effect**.

Manual (desarrollo o prueba):

```sh
kpackagetool6 --type KWin/Effect --upgrade package/    # o --install
./scripts/kwin-nested-test.sh                          # sesión anidada de prueba
```

Cambiar el QML exige reiniciar KWin (el compositor cachea los scripts, bug
#514131).

## Desarrollo

El repo es el paquete `package/` más tres herramientas:
`scripts/verify.sh` (batería: qmllint/qmlformat/xmllint/JSON/contrato KCM),
`scripts/check-schema.py` (contrato `main.xml ↔ config.ui ↔ constants.js`)
y `scripts/kwin-nested-test.sh` (anidado para la prueba visual). Nada se
compila: todo el efecto es QML/JS en runtime.

## Licencia

GPL-2.0-or-later (SPDX en `LICENSES/`; los ficheros aceptan también
GPL-3.0-only y LicenseRef-KDE-Accepted-GPL). El código QML parte del efecto
cube oficial de KDE (Vlad Zahorodnii y contribuidores).
