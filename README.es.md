# Kube Effect

Un efecto de cubo de escritorios para KWin 6 en Plasma 6: tus escritorios
virtuales se envuelven en un cubo que giras con un atajo, un clon del clásico
cubo de KDE. Está escrito en QML puro con QtQuick3D — nada que compilar, sin
módulo nativo — y funciona solo en Wayland.

## Capturas

![El cubo polígono: cuatro escritorios, el acuario dentro y cajas de ventana 3D en las caras](docs/screenshots/01-polygon-cube.jpg)

![La forma de cilindro con el mismo contenido](docs/screenshots/02-cylinder.jpg)

![Una tapa superior personalizada: contenido de flecha en un color personalizado](docs/screenshots/03-top-cap.jpg)

![Tres escritorios: prisma triangular con el mismo acuario](docs/screenshots/05-triangle-three-desktops.jpg)

![Un sólido sin interior: ambas tapas activas y el tapete del suelo visible](docs/screenshots/06-solid-without-aquarium.jpg)

![La hoja plana de dos caras usada con 1–2 escritorios, con su espejo de suelo](docs/screenshots/04-flat-sheet.jpg)

## Características

- **Polígono, cilindro u hoja plana** — un cubo de N lados, las mismas caras
  dobladas en un cilindro o (con 1–2 escritorios) una hoja plana de dos caras.
- **Tapas superior e inferior independientes** — cada lado tiene su propio
  contenido (flecha de orientación, color, degradado o imagen) además de su
  color, degradado y opacidad.
- **Capas de ventana 3D** — cada ventana flota como un quad plano delante de su
  cara, activadas por defecto.
- **Interior decorativo** — un objeto en el centro del cubo, elegido de una
  única fuente: el acuario Atlantis, un ejemplo incluido (el zorro, por
  defecto), tu propio modelo `.glb`/`.gltf`/`.obj`, una imagen 2D o el
  preset toro.
- **Acuario Atlantis** — un cardumen de peces de un grupo de 9 especies con
  animación esquelética, bajo una lámina de agua, sobre arena con flora
  estática y burbujas ascendentes. Los peces saltan con reentrada en diagonal,
  descansan en la arena y reciben ráfagas de velocidad aleatorias, y la
  perturbación solo aparece al girar el cubo rápido.
- **Un espejo de suelo real** — una reflexión geométrica (copia volteada),
  exacta en cualquier ángulo, sin pases de postprocesado.
- **Dibujo por pantalla, activado de fábrica** — con varios monitores el cubo
  se abre solo en la salida donde está el puntero y el resto conserva su
  escritorio (`CursorScreenOnly`; desactívalo para dibujar en todas). Actívalo
  por borde de pantalla o con un atajo: Meta+C (la misma tecla del cubo clásico
  de KDE, al que este efecto sustituye) o Meta+Mayús+C, un respaldo que nunca
  colisiona (el cubo integrado registra Meta+C; otro efecto o aplicación puede
  quedarse con ella aunque el cubo esté desactivado). Cualquiera de los dos
  atajos puede cambiarse en Preferencias del sistema → Atajos de teclado.

## Requisitos

KWin / Plasma 6.0+ en Wayland (6.6+ recomendado). Los paquetes a instalar
varían según la distribución:

| Distribución | Requerido | Opcional |
|---|---|---|
| Arch | `qt6-quick3d` (más la base `qt6-declarative`) | `qt6-multimedia` |
| Fedora | `qt6-qtquick3d` (+ `qt6-qtdeclarative`) | `qt6-qtmultimedia` |
| Debian / Ubuntu | `qml6-module-qtquick3d`, `qml6-module-qtquick3d-helpers`, `qml6-module-qtquick3d-assetutils`, `qml6-module-qtquick-shapes` (+ `qml6-module-qtquick`) | `qml6-module-qtmultimedia` |
| openSUSE | `qt6-quick3d` (+ el paquete QML/imports de Qt6 para Qt Quick) | `qt6-multimedia-imports` |

Los módulos opcionales o extra que falten nunca rompen el efecto: solo
desactivan la función que los necesita. El efecto es exclusivo de KWin
(Wayland), portable entre distribuciones, y necesita cualquier GPU compatible
con QtQuick3D (Mesa en Intel/AMD, el controlador propietario de NVIDIA en
Wayland).

## Instalación

1. Descarga `kube-effect-store.tar.gz` de la última release.
2. Instálalo desde *Preferencias del sistema → Gestión de ventanas → Efectos de
   escritorio → Instalar desde archivo*, o:

   ```sh
   kpackagetool6 --type KWin/Effect --install kube-effect-store.tar.gz
   ```

3. Activa «Kube Effect» en la lista de efectos de escritorio, desactiva el
   efecto «Cube» integrado y pulsa Meta+C o Meta+Mayús+C (el respaldo que nunca
   colisiona).

**Modelos animados (configuración única).** El reproductor glTF interno lee el
`.glb` con `XMLHttpRequest`, que Qt bloquea para `file://` salvo que
`QML_XHR_ALLOW_FILE_READ=1` esté en el entorno de la sesión. Crea
`~/.config/environment.d/kube-effect.conf` con esa variable y vuelve a
iniciar sesión; sin ella, los modelos cargan pero se quedan en su pose de
reposo.

## Configuración

92 ajustes en el KCM (Preferencias del sistema → Gestión de ventanas → Efectos
de escritorio → Kube Effect), traducido a 6 idiomas: es, fr, zh_CN, ja, de,
pt_BR.

## Empaquetado y publicación

Nada que compilar. `scripts/verify.sh` ejecuta la batería completa — qmllint,
qmlformat, xmllint, el contrato del esquema, la comprobación de paquete
store-only, 379 tests e i18n. `scripts/build-release.sh` genera
`dist/kube-effect-store.tar.gz` (con la carpeta `kube-effect/` dentro) y el
flujo de GitHub publica ese tarball en la release `v<Version>` con un push a
`main`.

## Créditos

- Autor: Cesar Gerardo Guzman Lopez.
- Licencia: GPL-2.0-or-later.
- Assets incluidos: el pez payaso y el caballito de mar de Vinish.dev
  (CC-BY 4.0), los packs de peces de Vuena y tevy (CC0), el zorro de muestra de
  Khronos (CC-BY 4.0) y las texturas de Poly Haven (CC0).

Si te gusta, deja una estrella en el repositorio.
