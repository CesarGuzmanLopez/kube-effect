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
| ![Tres escritorios: prisma triangular con el mismo acuario](docs/screenshots/05-triangle-three-desktops.jpg) | ![Sólido sin interior: ambas tapas activas y el tapete del suelo visible](docs/screenshots/06-solid-without-aquarium.jpg) |
| ![Hoja plana de dos caras con 1-2 escritorios y su espejo de suelo](docs/screenshots/04-flat-sheet.jpg) | |

## Instalación

1. Descarga `kube-effect.tar.gz` de la última release.
2. Instálalo desde *Preferencias del sistema → Efectos de escritorio →
   Instalar desde archivo*, o
   `kpackagetool6 --type KWin/Effect --install kube-effect.tar.gz`.
3. Activa «Kube Effect» y desactiva el «Cube» integrado. Pulsa **Meta+C**.

> **Los dos efectos registran Meta+C.** Si dejas activo el Cube integrado,
> KWin da la tecla a uno solo; el KCM muestra el mismo aviso en *Avanzado*.

Los modelos incluidos (los peces del acuario, el zorro, el pez payaso) se
animan sin configurar nada: sus datos de animación viajan embebidos en el
paquete. Un modelo **tuyo** se lee con `XMLHttpRequest`, que Qt bloquea para
`file://` salvo que la sesión lleve `QML_XHR_ALLOW_FILE_READ=1`. Ejecuta esto una vez y vuelve a
iniciar sesión — el mismo comando aparece listo para copiar en
*Avanzado → Acerca de*:

```sh
mkdir -p ~/.config/environment.d && \
  echo QML_XHR_ALLOW_FILE_READ=1 > ~/.config/environment.d/kube-effect.conf
```

Nada puede hacerlo por ti: un KPackage es solo datos (los efectos de KWin no
tienen hooks de instalación) y KWin lee la variable al arrancar el
compositor. Sin ella los modelos cargan pero se quedan en su pose de reposo;
el resto del efecto no se ve afectado.

## Requisitos

KWin / Plasma 6.0+ en Wayland (6.6+ recomendado) y el módulo QtQuick3D de Qt 6.
Todas las distribuciones lo traen, con otro nombre:

| Distribución | Necesario | Opcional |
|---|---|---|
| Arch / Manjaro | `qt6-quick3d` (+ `qt6-declarative`) | `qt6-multimedia` |
| KDE Neon | `qml6-module-qtquick3d` (+ `qml6-module-qtquick`) | `qml6-module-qtmultimedia` |
| Debian 13+ / Ubuntu 24.04+ | `qml6-module-qtquick3d`, `qml6-module-qtquick3d-helpers`, `qml6-module-qtquick3d-assetutils`, `qml6-module-qtquick-shapes` | `qml6-module-qtmultimedia` |
| Fedora 41+ | `qt6-qtquick3d` | `qt6-qtmultimedia` |
| openSUSE | `qt6-quick3d` | `qt6-multimedia-imports` |

Instálalos con tu gestor de paquetes (*Descubrir* o *GNOME Software* muestran
los mismos nombres), o:

```sh
sudo pacman -S qt6-quick3d qt6-declarative qt6-multimedia      # Arch
sudo apt install qml6-module-qtquick3d qml6-module-qtquick3d-helpers \
     qml6-module-qtquick3d-assetutils qml6-module-qtquick-shapes \
     qml6-module-qtmultimedia                                  # Neon / Debian / Ubuntu
sudo dnf install qt6-qtquick3d qt6-qtmultimedia                # Fedora
```

Qué cuesta un módulo que falte: `qt6-multimedia` solo desactiva el fondo de
vídeo 360°; los helpers de Quick3D solo las tapas y el preset de toro;
`assetutils` solo los peces y modelos incluidos; `qtquick-shapes` solo el
degradado radial (pasa a lineal). El cubo, las capas de ventana, el acuario,
la bola de nieve y el espejo siguen funcionando. Sirve cualquier GPU que
QtQuick3D soporte (Mesa en Intel/AMD, el driver propietario de NVIDIA en
Wayland).

## Qué trae

- Sólidos polígono, cilindro y hoja plana, con tapas superior e inferior
  independientes (color, degradado o imagen).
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

El código es **CC0-1.0** (dedicación al dominio público), © Cesar Gerardo
Guzman Lopez: úsalo, modifícalo y distribúyelo, comercial o no, sin necesidad
de atribución. Los ocho archivos QML basados en el ejemplo de efecto QML de
KDE conservan el copyright de Vlad Zahorodnii y la misma licencia CC0-1.0.

Los assets incluidos conservan sus licencias (CC0-1.0 o CC BY 4.0) y están
acreditados en [docs/ATTRIBUTIONS.md](docs/ATTRIBUTIONS.md): modelos de Poly
Pizza de Alex Safayan, Quaternius, jeremy, Chris Lee, J-Toastie, Matt Connors,
CreativeTrio, ParfaitUwU, Jarlan Perez, MiniPoly y Jeff Larson; las texturas de
nieve y arena de Poly Haven (CC0); los peces de Vinish.dev (CC BY 4.0); los
packs de Vuena y tevy (CC0); y el zorro de ejemplo de Khronos (CC BY 4.0). El
sprite del copo y las cáusticas del agua son trabajo propio (CC0).
