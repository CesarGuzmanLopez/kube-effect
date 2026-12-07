# Kube Effect

Tus escritorios virtuales envueltos en un cubo que giras con un atajo — el
clásico cubo de KDE, rehecho para KWin 6 / Plasma 6 en QML puro con
QtQuick3D. Nada que compilar, sin módulo nativo, solo Wayland.

[Repositorio](https://github.com/CesarGuzmanLopez/kube-effect) ·
[Releases](https://github.com/CesarGuzmanLopez/kube-effect/releases) ·
[Issues](https://github.com/CesarGuzmanLopez/kube-effect/issues)

| | |
|---|---|
| ![Cubo polígono: cuatro escritorios, el acuario dentro y capas de ventana 3D en las caras](docs/screenshots/01-polygon-cube.jpg) | ![Forma de cilindro con el mismo contenido](docs/screenshots/02-cylinder.jpg) |
| ![Tapa superior personalizada: contenido de flecha en un color propio](docs/screenshots/03-top-cap.jpg) | ![Tres escritorios: prisma triangular con el mismo acuario](docs/screenshots/05-triangle-three-desktops.jpg) |
| ![Sólido sin interior: ambas tapas activas y el tapete del suelo visible](docs/screenshots/06-solid-without-aquarium.jpg) | ![Hoja plana de dos caras con 1-2 escritorios y su espejo de suelo](docs/screenshots/04-flat-sheet.jpg) |

## Instalación

1. Descarga `kube-effect.tar.gz` de la última release.
2. Instálalo desde *Preferencias del sistema → Efectos de escritorio →
   Instalar desde archivo*, o
   `kpackagetool6 --type KWin/Effect --install kube-effect.tar.gz`.
3. Activa «Kube Effect» y desactiva el «Cube» integrado (usa el mismo atajo).
   Pulsa **Meta+C**.

Para modelos `.glb` animados añade `QML_XHR_ALLOW_FILE_READ=1` en
`~/.config/environment.d/kube-effect.conf` y vuelve a iniciar sesión; sin
ella los modelos cargan pero se quedan en su pose de reposo.

## Requisitos

KWin / Plasma 6.0+ en Wayland (6.6+ recomendado) y el módulo QtQuick3D de Qt 6
(`qt6-quick3d` en Arch, `qt6-qtquick3d` en Fedora,
`qml6-module-qtquick3d` en Debian/Ubuntu, `qt6-quick3d` en openSUSE).
`qt6-multimedia` es opcional (fondo de vídeo 360°). Sirve cualquier GPU que
QtQuick3D soporte (Mesa en Intel/AMD, el driver propietario de NVIDIA en
Wayland).

## Qué trae

- Sólidos polígono, cilindro y hoja plana, con tapas superior e inferior
  independientes (color, degradado, imagen o flecha).
- Capas de ventana 3D, un quad plano por ventana, activas por defecto.
- Interiores: el acuario Atlantis (9 especies, agua, suelo, flora, burbujas,
  saltos, disturbio por giro), la bola de nieve navideña (árbol decorado,
  pinos nevados, regalos, muñeco, Papá Noel, luces multicolor con cuatro
  patrones, nieve que se acumula y ventisca al agitar), el zorro incluido, tu
  propio `.glb`/`.gltf`/`.obj`, una imagen 2D y un toro.
- Espejo geométrico en el suelo, dibujo por pantalla y LOD para el cardumen,
  el reflejo y las capas de ventana.
- 101 ajustes, traducidos a 6 idiomas (es fr zh_CN ja de pt_BR).

## Ajustes

Todo vive en el KCM: *Preferencias del sistema → Efectos de escritorio → Kube
Effect*, una pestaña por área. El atajo está en *Preferencias del sistema →
Atajos → KWin → Toggle Kube Effect* (Meta+C por defecto).

## Créditos y licencia

GPL-2.0-or-later, © Cesar Gerardo Guzman Lopez.

Los assets incluidos son CC0 o CC BY 4.0, descargados de Poly Pizza y Poly
Haven: modelos de Alex Safayan, Quaternius, jeremy, Chris Lee, J-Toastie, Matt
Connors, CreativeTrio, ParfaitUwU, Jarlan Perez, MiniPoly y Jeff Larson
(CC BY 4.0 salvo los marcados CC0 — Quaternius, CreativeTrio); la textura de
nieve es de Poly Haven (CC0); el pez payaso y el caballito de mar de
Vinish.dev, los packs de peces de Vuena y tevy y el zorro de ejemplo de
Khronos conservan sus autores y licencias (CC BY 4.0 / CC0). El sprite del
copo y las cáusticas del agua son trabajo propio (CC0).
