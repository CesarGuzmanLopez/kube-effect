# AGENTS.md — kube-effect

Cubo de escritorios para KWin en **QML puro**, clon del cubo virgen de KDE que
crece feature a feature. Id `kube-effect`. Un cambio por vez, verificado antes
de pasar al siguiente. Docs en español; código y comentarios en inglés.

## Reglas

- Solo QML en `package/`. La única excepción es `package/contents/native/`,
  copia de `native/` (Kube Effect Plus) para compilar desde la copia instalada;
  KWin **no la carga**. `native/` es la fuente de verdad: `make sync-package-native`
  copia y `make check` falla si divergen.
- **Solo Wayland**. Nada de X11/Xwayland ni rutas de compatibilidad. El arnés
  arranca el anidado sin `--xwayland` (Xwayland + `MediaPlayer` bloqueaba KWin).
- **Las pruebas las hace el usuario** en el anidado. El agente no saca capturas
  salvo que se pidan explícitamente.
- Cada asset lleva origen y licencia. Antes de implementar, actualizar
  `doc/requerimientos.md`; al terminar, `make lint` en verde.
- Sin commit sin la verificación visual del usuario cuando cambie el render.

## Dónde está cada cosa

- `package/` — el efecto que se publica en KDE Store (QML + copia de `native/`).
- `native/` — C++/CMake opcional: `make native` (prefijo privado, sin root),
  `make native-install` (/usr), `make native-status`. Solo lo usa Kube Effect Plus.
- `scripts/` — checks (`make check`) y arnés `kwin-nested-test.sh`.
- `doc/` — `requerimientos.md` (keys/reglas vigentes), `ARQUITECTURA.md`
  (cómo se aplica), `trucos-aprendidos.md` (trampas de QML/render), `ADR.md`
  (29 decisiones en una línea + reglas vigentes), `Estado-del-arte.md`
  (referencias de cubos). **TODO.md** en la raíz: features y mejoras pendientes.
- Referencias vivas: `../kdeplasma-addons/kwin/effects/cube/` (cubo oficial) y
  `../kwin-effects-cube/` (geometría C++). `../kwin-effect-kkube/` es solo nota
  histórica (diseño descartado), no referencia.

## Verificación

```sh
make check              # qmllint + qmlformat + esquema/json/yaml + gates + sync natives
make lint               # lo anterior + SonarQube local (make sonar-up si está caído)
ruff check scripts/ && ruff format --check scripts/
./scripts/kwin-nested-test.sh --no-follow   # anidado limpio; pid y logs se imprimen
```

`make check` es rápido; los gates de píxeles se retiraron por coste. La
orientación se comprueba a ojo con `CapContent=Arrow` y el wallpaper direccional.
Quality gate: `curl -u "$(cat .sonar-token):" \
  http://localhost:9000/api/qualitygates/project_status?projectKey=kube-effect`.
Token Sonar en `.sonar-token` (600, gitignored): tratarlo como opaco.

## Arnés anidado (esencial)

- Bus D-Bus, `XDG_CONFIG_HOME` y `XDG_DATA_HOME` propios; raíz privada
  `${TMPDIR:-/tmp}/kube-effect-nested-$UID` (0700, dueño verificado, sin symlinks).
- Arranca con kwinrc **de fábrica**: solo se hereda `[Effect-kube-effect]`.
  3 escritorios, una app por cara, plasmashell + wallpaper direccional y ventanas
  `E1/E2/E3` maximizadas (Plasma 6.8 no da wallpaper por escritorio).
- Atajo dentro del anidado: `Meta+Shift+K` (`KUBE_NESTED_SHORTCUT`); `Meta+K`
  lo captura el host. Alternativa: borde superior con puntero capturado.
- `--no-follow` deja el anidado vivo; `Ctrl+C` en modo follow lo para y limpia
  la raíz. `--no-native` prueba la experiencia sin compilar nada.

## Trampas que ya costaron tiempo

- **KWin cachea el QML en memoria** (bug #514131): `unloadEffect`/`loadEffect`
  y `reconfigureEffect` NO recargan. Cambios de QML ⇒ reiniciar o usar anidado.
- **KConfigXT**: enum = entero en kwinrc (`Background=0`, `Shape=2`); strings
  rompen el entorno (`GL_FRAMEBUFFER_INCOMPLETE_ATTACHMENT`). Grupo
  `[Effect-kube-effect]`.
- **Runtime nunca llama `grabToImage`** sobre un `Texture.sourceItem`: no
  completa y mueve los quads. El rect visible se deriva por fórmula.
- El ladder (orden por rank) es incondicional: la calibración/canto nunca
  decide profundidad. `bb=pending` no debe aplanar las capas.
