<!-- Referencia extraída de README.es.md para que el README quede corto. -->

# Referencia de ajustes

Todos los ajustes viven en el KCM: *Preferencias del sistema → Efectos de
escritorio → Kube Effect*. Una tabla por pestaña, con el valor por defecto y
el rango de cada clave.

## Forma (Shape)

| Ajuste | Por defecto | Rango / opciones | Qué hace |
|---|---|---|---|
| Forma (`Shape`) | Polygon | Polygon, Cylinder | Polygon dibuja caras planas de N lados (el cubo clásico); Cylinder curva las mismas caras en un tambor liso. |
| Desplazamiento de caras (`CubeFaceDisplacement`) | 10 | -500 – 500 | Separación entre las caras en píxeles; negativa las solapa. |
| Distancia de cámara (`DistanceFactor`) | 1.75 | 0.5 – 5.0 | Zoom de la cámara: más alto es más lejos, más bajo es más cerca. |

## Fondo (Background)

| Ajuste | Por defecto | Rango / opciones | Qué hace |
|---|---|---|---|
| Modo de fondo (`Background`) | Image | Color, Image, Gradient, Video | Qué rellena el fondo del cubo: un color liso, una imagen, un degradado o un vídeo. |
| Color de fondo (`BackgroundColor`) | #1b3fd8 | — | Color liso usado cuando el modo es Color. |
| Imagen de fondo (`SkyBox`) | — | archivo local | Imagen de fondo. Una imagen 2:1 se trata como panorama 360°; una foto normal se dibuja plana. Vacío usa el panorama incluido. |
| Tipo de degradado (`BackgroundGradientType`) | Linear vertical | Linear vertical, Linear horizontal, Radial | Dirección del degradado. |
| Segundo color (`BackgroundColor2`) | #ff8a00 | — | Segundo color del degradado. |
| Posición del degradado (`BackgroundGradientStop`) | 50 | 0 – 100 | Dónde se sitúa el degradado, en porcentaje. |
| Orientación del fondo (`BackgroundGradientRotation`) | Fixed | Fixed, Follow cube, Follow cube (inverse) | Si el degradado queda fijo o se mueve con el cubo. |
| Vídeo de fondo (`BackgroundVideo`) | — | archivo local | Vídeo de fondo (MP4/WebM); un archivo 2:1 se trata como 360°. |
| Mapeado (`BackgroundImageLayout`) | Equirect (360) | Equirect (360), Flat | Cómo se mapea la imagen o el vídeo: envuelto en la escena, o una capa plana. |
| Ajuste del contenido plano (`BackgroundImageFit`) | Cover | Cover, Contain, Stretch | Cómo llena la pantalla el contenido plano. |
| Rotar con el centro (`BackgroundImageRotate`) | on | on / off | Rota la imagen o el vídeo 360° con el cubo (solo 360). |

## Apariencia (Appearance)

| Ajuste | Por defecto | Rango / opciones | Qué hace |
|---|---|---|---|
| Opacidad en reposo (`FaceOpacity`) | 0.75 | 0.1 – 1 | Opacidad de las caras de escritorio en reposo. |
| Opacidad al girar (`FaceRotationOpacity`) | 0.5 | 0.1 – 1 | Opacidad de las caras mientras el cubo gira. |
| Fundido (`FaceFadeMs`) | 120 | 0 – 1000 | Cuánto tardan las caras en fundirse a la opacidad de giro, en milisegundos. |
| Tapa superior (`CapTop`) | off | on / off | Muestra la tapa superior, que cierra el sólido por arriba. |
| Tapa inferior (`CapBottom`) | off | on / off | Muestra la tapa inferior. |
| Contenido de la tapa superior (`CapTopContent`) | Arrow | Color, Gradient, Image, Arrow | Qué muestra la tapa superior: color, degradado, imagen o la flecha de orientación. |
| Color de la tapa superior (`CapTopColor`) | #1b3fd8 | — | Color de la tapa superior. |
| Tipo de degradado (`CapTopGradientType`) | Linear vertical | Linear vertical, Linear horizontal, Radial | Dirección del degradado de la tapa superior. |
| Segundo color (`CapTopColor2`) | #0a1a5e | — | Segundo color del degradado de la tapa superior. |
| Posición del tope (`CapTopGradientStop`) | 50 | 0 – 100 | Dónde se sitúa el degradado de la tapa superior, en porcentaje. |
| Imagen de la tapa superior (`CapTopImage`) | — | archivo local | Imagen de la tapa superior. |
| Ajuste de la imagen (`CapTopImageFit`) | Cover | Cover, Contain, Stretch | Cómo se ajusta la imagen de la tapa superior. |
| Opacidad de la tapa (`CapTopOpacity`) | 80 | 0 – 100 | Opacidad de la tapa superior, en porcentaje. |
| Contenido de la tapa inferior (`CapBottomContent`) | Arrow | Color, Gradient, Image, Arrow | Qué muestra la tapa inferior. |
| Color de la tapa inferior (`CapBottomColor`) | #1b3fd8 | — | Color de la tapa inferior. |
| Tipo de degradado (`CapBottomGradientType`) | Linear vertical | Linear vertical, Linear horizontal, Radial | Dirección del degradado de la tapa inferior. |
| Segundo color (`CapBottomColor2`) | #0a1a5e | — | Segundo color del degradado de la tapa inferior. |
| Posición del tope (`CapBottomGradientStop`) | 50 | 0 – 100 | Dónde se sitúa el degradado de la tapa inferior, en porcentaje. |
| Imagen de la tapa inferior (`CapBottomImage`) | — | archivo local | Imagen de la tapa inferior. |
| Ajuste de la imagen (`CapBottomImageFit`) | Cover | Cover, Contain, Stretch | Cómo se ajusta la imagen de la tapa inferior. |
| Opacidad de la tapa (`CapBottomOpacity`) | 80 | 0 – 100 | Opacidad de la tapa inferior, en porcentaje. |

## Ventanas (Windows)

| Ajuste | Por defecto | Rango / opciones | Qué hace |
|---|---|---|---|
| Dar a cada ventana su propia capa 3D (`WindowLayering`) | on | on / off | Hace flotar cada ventana como una capa plana delante de su cara. Apagado deja el aspecto clásico del cubo. |
| Paso de capa (`WindowLayerGap`) | 30 | 0 – 600 | Separación de profundidad entre capas de ventana consecutivas, en píxeles. |
| Opacidad de capa al girar (`WindowLayerRotationOpacity`) | 0.5 | 0 – 1 | Opacidad de las capas de ventana mientras el cubo gira. |
| Opacidad del velo de huecos (`WindowLayerPlateOpacity`) | 0 | 0 – 1 | Velo oscuro detrás de las caras que tapa los huecos entre ventanas; 0 lo apaga. |
| Banda de sombra (`WindowLayerShadow`) | 0 | 0 – 120 | Recorta la sombra propia de la ventana, en píxeles, para que cada capa empiece en la ventana visible. |
| Caras con capas (`WindowLayerLodFaces`) | 1 | 0 – 8 | Cuántos anillos alrededor de la cara del escritorio actual reciben capas de ventana (0 = todas; N=1 paga la cara actual, la izquierda y la derecha, hasta 2N+1). |

## Interior

| Ajuste | Por defecto | Rango / opciones | Qué hace |
|---|---|---|---|
| Fuente (`InteriorSource`) | Aquarium (Atlantis) | Off, 3D model, 2D image, Built-in shape, Aquarium (Atlantis), Christmas snow globe | El único objeto dentro del cubo. |
| Fuente del modelo (`ModelExample`) | Fox (.glb, animated) | Custom file (None), Melatonin (.glb), Clownfish (.glb), Fox (.glb, animated) | Un modelo de ejemplo incluido, o tu propio archivo. |
| Modelo 3D (`ModelFile`) | — | archivo local | Ruta a tu propio modelo `.glb` / `.gltf` / `.obj`. |
| Clip de animación (`ModelClip`) | 0 | 0 – 99 | Clip a reproducir de la animación del modelo (0 = primero). |
| Imagen 2D (`InteriorImage`) | — | archivo local | Ruta a una imagen 2D (PNG, JPG o WEBP). |
| Forma integrada (`InteriorObject`) | Off | Off, Torus | La forma integrada (Torus), o ninguna. |
| Color de la forma (`InteriorColor`) | #7FD4FF | — | Color de la forma integrada. |
| Activar peces (`AtlantisFishOn`) | on | on / off | Muestra el cardumen de peces. |
| Número de peces (`AtlantisFishCount`) | 6 | 1 – 40 | Cuántos peces nadan en el acuario. |
| Velocidad de nado (`AtlantisFishSpeed`) | 1.0 | 0.0 – 5.0 | Qué rápido nadan los peces. |
| Tamaño del pez (`AtlantisFishSize`) | 9 | 4 – 60 | Tamaño del pez como porcentaje de la altura interior. |
| Semilla de colocación (`AtlantisSeed`) | 0 | 0 – 999999 | Baraja el cardumen, el deambular y las burbujas; cámbiala para volver a sortear. |
| Saltos de brecha aleatorios (`AtlantisBreachOn`) | on | on / off | Deja que los peces salten fuera del agua al azar. |
| Tasa de brecha (`AtlantisBreachRate`) | 70 | 0 – 100 | Con qué frecuencia saltan los peces: 0 = nunca, 100 = a menudo. |
| Activar agua (`AtlantisWaterOn`) | on | on / off | Muestra la superficie del agua. |
| Nivel del agua (`AtlantisWaterLevel`) | 80 | 0 – 100 | A qué altura queda el agua, en porcentaje. |
| Opacidad del agua (`AtlantisWaterOpacity`) | 45 | 0 – 100 | Qué transparente es el agua, en porcentaje. |
| Altura de ola (`AtlantisWaveAmplitude`) | 0 | 0 – 30 | Altura de las olas del agua, en porcentaje. |
| Velocidad de ola (`AtlantisWaveSpeed`) | 0.65 | 0.0 – 2.0 | Qué rápido se mueven las olas (0 las congela). |
| Calidad del agua (`AtlantisWaterQuality`) | 1 | 0 – 2 | Detalle de la superficie del agua: 0 grueso, 1 automático, 2 fino. |
| Lecho marino (`AtlantisSeabedOn`) | on | on / off | Muestra el lecho de arena con plantas y corales. |
| Burbujas (`AtlantisBubblesOn`) | on | on / off | Muestra las burbujas ascendentes. |
| Escala del objeto (`ModelScale`) | 0.8 | 0.05 – 50 | Multiplicador de tamaño del objeto (modelo, imagen o forma); 1 = autoajuste. |
| Autorrotación (`InteriorSpin`) | off | on / off | Gira lentamente el objeto por sí solo (una vuelta cada 12 s). |
| Marco (`InteriorFrame`) | Solid (rotates with the cube) | Solid (rotates with the cube), View (fixed to the viewer), Fixed (completely still) | Cómo se mueve el objeto respecto al cubo. |
| Ancla horizontal (`InteriorAnchorX`) | Center | Center, Left, Right | Ancla horizontal del objeto. |
| Ancla vertical (`InteriorAnchorY`) | Center | Center, Floor (bottom face), Ceiling (top face) | Ancla vertical del objeto. |
| Desplazamiento X (`InteriorOffsetX`) | 0 | -500 – 500 | Desplazamiento horizontal desde el ancla. |
| Unidades de X (`InteriorOffsetXUnits`) | Percent | Percent, Pixels | Unidad del desplazamiento horizontal. |
| Desplazamiento Y (`InteriorOffsetY`) | 0 | -500 – 500 | Desplazamiento vertical desde el ancla. |
| Unidades de Y (`InteriorOffsetYUnits`) | Percent | Percent, Pixels | Unidad del desplazamiento vertical. |
| Lado del objeto (`InteriorSide`) | Auto | Auto, Behind, Front | Qué lado del objeto te mira. |
| Orientar imagen 2D (`InteriorImageFacing`) | Billboard (always facing front) | Billboard (always facing front), Rigid (fixed plane) | Si la imagen 2D te mira siempre o queda fija. |
| Azimut (`InteriorLightYaw`) | 20 | -180 – 180 | Dirección horizontal de la luz que ilumina formas y modelos. |
| Árboles navideños (`ChristmasTrees`) | 4 | 0 – 12 | Árboles de la bola de nieve: el árbol central decorado con su estrella más esta cantidad de pinos nevados (0 = sin árbol). |
| Regalos navideños (`ChristmasGifts`) | 5 | 0 – 12 | Regalos repartidos alrededor de la base del árbol central. |
| Nieve navideña (`ChristmasSnow`) | 60 | 0 – 100 | Densidad de la nieve, en porcentaje. |
| Muñeco de nieve (`ChristmasSnowman`) | on | on / off | Muestra un muñeco de nieve en el borde de la bola. |
| Papá Noel (`ChristmasSanta`) | off | on / off | Muestra a Papá Noel en el borde de la bola. |
| Luces navideñas (`ChristmasLights`) | on | on / off | Guirnalda de luces alrededor del árbol central. |
| Patrón de luces (`ChristmasLightMode`) | Persecución | Fijo, Parpadeo, Persecución, Centelleo | Cómo parpadea la cadena de luces. |
| Suelo nevado (`ChristmasGround`) | on | on / off | Suelo de nieve bajo toda la escena. |
| Semilla navideña (`ChristmasSeed`) | 0 | 0 – 999999 | Baraja la colocación de la bola; cámbiala para volver a sortear. |
| Elevación (`InteriorLightPitch`) | -35 | -90 – 90 | Dirección vertical de la luz interior. |

## Reflexión (Reflection)

| Ajuste | Por defecto | Rango / opciones | Qué hace |
|---|---|---|---|
| Suelo bajo el cubo con reflexión (`Floor`) | on | on / off | Dibuja el suelo con la reflexión del cubo debajo. |
| Distancia al suelo (`FloorDistance`) | 120 | 0 – 500 | Distancia del cubo al suelo, en píxeles. |
| Tamaño del suelo (`FloorSize`) | 150 | 100 – 600 | Tamaño del suelo, como porcentaje del cubo. |
| Opacidad del suelo (`FloorOpacity`) | 0 | 0 – 100 | Opacidad del tapete del suelo (0 = espejo puro). |
| Color del suelo (`FloorColor`) | #101418 | — | Color del tapete del suelo. |
| Fuerza de reflexión (`FloorIOR`) | 1.5 | 1 – 3 | Fuerza de la reflexión: 1 = ninguna, 3 = espejo completo. |
| Reflejar las ventanas en capas (`FloorReflectWindows`) | on | on / off | Refleja también las capas de ventana. |
| Reflejar el objeto interior (`FloorReflectInterior`) | on | on / off | Refleja también el objeto interior. |

## Entrada (Input)

| Ajuste | Por defecto | Rango / opciones | Qué hace |
|---|---|---|---|
| Bordes, puntero (`BorderActivate`) | — | números 1 – 8, separados por comas | Bordes de pantalla que abren el cubo con el puntero (1 = arriba, 5 = abajo, etc.). |
| Bordes, táctil (`TouchBorderActivate`) | — | números 1 – 8, separados por comas | Bordes de pantalla que abren el cubo por tacto. |
| Invertir eje X del ratón (`MouseInvertedX`) | off | on / off | Invierte el eje X del ratón al arrastrar. |
| Invertir eje Y del ratón (`MouseInvertedY`) | off | on / off | Invierte el eje Y del ratón al arrastrar. |

Los números de borde corren en el sentido horario desde arriba: 1 arriba,
2 arriba-derecha, 3 derecha, 4 abajo-derecha, 5 abajo, 6 abajo-izquierda,
7 izquierda, 8 arriba-izquierda. El atajo se configura aparte en
*Preferencias del sistema → Atajos de teclado → KWin → Alternar Kube Effect*
(Meta+C por defecto).

## Avanzado (Advanced)

| Ajuste | Por defecto | Rango / opciones | Qué hace |
|---|---|---|---|
| Atenuar el fondo al girar (`DimWhileRotating`) | off | on / off | Oscurece el fondo mientras el cubo gira para que resalten las ventanas. |
| Intensidad de atenuación (`DimWhileRotatingAmount`) | 40 | 0 – 100 | Qué oscura queda la atenuación, en porcentaje. |
| Mostrar el cubo solo en la pantalla del puntero (`CursorScreenOnly`) | on | on / off | Abre el cubo solo en la salida bajo el puntero; las demás pantallas conservan su escritorio. |
| Mostrar el estado interno en pantalla (`DebugOverlay`) | off | on / off | Muestra información de diagnóstico en pantalla para resolver problemas. |
