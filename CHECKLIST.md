# Checklist de verificación

Cada línea es una comprobación manual en la sesión real (o en el anidado con `scripts/kwin-nested-test.sh`).
Marca `[x]` cuando pase; si falla, anota el síntoma y el journal.

## Arranque

- [ ] Instalar/actualizar el tar (`kpackagetool6 --type KWin/Effect --upgrade …`) y reiniciar el compositor.
- [ ] Activar el efecto, desactivar el Cube integrado, abrir con **Meta+C**.
- [ ] La apertura anima desde el escritorio, sin frame de fondo maximizado.
- [ ] Cerrar con Meta+C vuelve al escritorio; reabrir rápido no deja el cubo colgado.

## Forma

- [ ] Polígono (3, 4 y 6 escritorios), cilindro y hoja plana (1–2).
- [ ] `Face displacement` separa/une las caras.
- [ ] `Camera distance` acerca y aleja sin recortar el sólido.

## Tapas

- [ ] Superior e inferior: Color, Gradient, Image y Opacity por lado.
- [ ] Una imagen rota degrada al color sin parpadeo.

## Fondo

- [ ] Image con el HDRI incluido (loft, `.exr`) se ve como 360; el plugin EXR de Qt está instalado.
- [ ] Equirect vs Flat, Fit (Cover/Contain/Stretch), rotación con el cubo.
- [ ] Color y Gradient; vídeo 360 si `qt6-multimedia` está.

## Capas de ventana

- [ ] Activadas: cada ventana flota plana delante de su cara.
- [ ] Gap, sombra, velo y opacidad de giro responden.
- [ ] Desactivadas: cubo clásico.

## Interior — Image 2D  ⚠️ EN FALLO

- [ ] `Interior → Source = 2D image` con un PNG del disco pinta la imagen en el centro.
- [ ] Un JPG también.
- [ ] Ruta con espacios (`%20`) funciona.
- [ ] Archivo inexistente: aviso en el journal y cubo vacío sin crash.
- [ ] `Facing` Billboard vs Rigid y `Side` cambian la orientación.

## Interior — Model

- [ ] Ejemplo incluido (Fox) con `LowQuality` off: anima.
- [ ] `.glb` propio con `QML_XHR_ALLOW_FILE_READ=1`: anima; sin la variable, pose de reposo.
- [ ] `InteriorSource=Model` + `ModelExample=None` usa el archivo manual.

## Interior — Acuario

- [ ] `LowQuality` on: peces sprite PNG nadando, espejo con lo mismo y ninguno sale del sólido en ningún ángulo.
- [ ] `LowQuality` off: 9 especies `.glb` animadas (necesita `assimp`).
- [ ] Sin `assimp`: no crash; el journal nombra la causa.
- [ ] Agitar el cubo: pánico, salpicaduras, burbujas.

## Interior — Bola de nieve

- [ ] `LowQuality` on: árbol con tronco + conos, estrella, pinos, regalos, muñeco.
- [ ] `LowQuality` off: props `.glb` reales.
- [ ] Nieve cae, se posa y se relanza al agitar.
- [ ] Luces y patrones (Steady/Blink/Chase/Twinkle).

## Espejo

- [ ] Fuerza (`FloorIOR`), tapete (`FloorOpacity`), reflejo de ventanas e interior.
- [ ] El reflejo nunca mezcla calidad (sprite vs `.glb`).

## Pantallas y entrada

- [ ] `CursorScreenOnly`: solo la pantalla del puntero pinta el cubo.
- [ ] Click en otra pantalla cierra el cubo.
- [ ] Arrastrar gira, rueda hace zoom, flechas y Enter/Espacio funcionan.
- [ ] Bordes configurados abren el cubo.

## KCM

- [ ] 6 pestañas: **General** (Shape, Geometry, Quality, Activation, Keyboard shortcut), **Background**, **Appearance** (faces, caps, floor/reflection), **Windows**, **Interior**, **Advanced** (dim, screen, diagnostics, install/dependencies, animated models env command, About).
- [ ] Los comandos de Arch/Fedora/Debian/openSUSE se pueden seleccionar y copiar (en **Advanced → Install and dependencies**).
- [ ] **About**: versión, autor, enlace y licencias (en **Advanced**).
- [ ] Cambiar idioma (es/fr/de/pt_BR/zh_CN/ja) traduce la pestaña y los nuevos hints (sin mezclar idiomas).
- [ ] Los campos de tapas, suelo, capas, dim, breach y patrón de luces se ocultan al apagar su switch.
- [ ] El reflejo muestra lo mismo que el tanque en `LowQuality` (sprite, nunca `.glb`).
- [ ] Papá Noel aparece en `LowQuality`.

## Diagnóstico

- [ ] `DebugOverlay`: tres líneas (escena con `lq=`/`int=`, acuario, modelo).
- [ ] Journal sin `kube-effect:` inesperados tras abrir/cerrar varias veces.

## Empaquetado

- [ ] `scripts/verify.sh` verde.
- [ ] `scripts/build-release.sh` produce el tar reproducible e instalable.