# ClickFlow

Tu ratón en el Mac, con la soltura de un trackpad. App de barra de menús para macOS 13 o posterior (Apple Silicon e Intel).

**[Descargar la última versión](../../releases/latest)** · [Cómo instalar](docs/INSTALAR.md)

![Ajustes de botones](docs/screenshots/buttons.png)

## Qué hace

| Problema del ratón en Mac | Solución en ClickFlow |
|---|---|
| Los botones laterales casi no sirven | Clic, doble clic, mantener, arrastrar y rueda, configurables por botón |
| No hay gestos de tres dedos | Mantén un lateral y arrastra: escritorios, Mission Control y Exposé, siguiendo al ratón |
| "Atrás" no funciona en Safari o Finder | Atrás y adelante universales |
| Scroll a saltos | Desplazamiento suave |
| La dirección del scroll está atada al trackpad | Inversión independiente para el ratón |
| Los juegos y apps 3D chocan con las utilidades | Perfiles y desactivación por aplicación |

## Valores de fábrica

| | Lateral trasero | Lateral delantero |
|---|---|---|
| Clic | Atrás | Adelante |
| Mantener + arrastrar | Gesto de 3 dedos | Desplazar la página |
| Mantener + rueda | Volumen | Zoom |

## Limitaciones

- El gesto fluido usa eventos de macOS no documentados: una actualización del sistema puede romperlo.
  En *Gestos* se puede cambiar al modo de atajos.
- Si tienes Logi Options+ u otro software del fabricante, puede quedarse con los botones: ciérralo.
- La app no está notarizada (requiere una cuenta de desarrollador de Apple de pago).

## Compilar

`./scripts/build.sh` en un Mac con Xcode genera `dist/ClickFlow.dmg` y `dist/ClickFlow.zip`.
