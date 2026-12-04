# OmaDock

[English](../README.md)

Dock de aplicaciones configurable para **Omarchy Quattro**, de **ElMeGGa / OmaDesktop**. Abre y ancla aplicaciones, cambia entre sus ventanas y decide en qué modos de Hyprland aparece el dock.

![Portada de OmaDock con el dock, los ajustes y la lista de ventanas](../preview.png)

## Instalación

OmaDock es un servicio de Quickshell para Omarchy Quattro. Esta versión se probó en Omarchy 4.6.0rc2-1 con la API Lua de Hyprland. Usa Quickshell, Hyprland, UWSM y las herramientas de dock que incluye Omarchy.

```sh
omarchy plugin add https://github.com/megga-ernesto/omadock.git --enable --yes
```

Omarchy habilita OmaDock como reemplazo del dock integrado. Para abrir **Ajustes del dock**, haz clic derecho en la cuadrícula de aplicaciones. En una instalación nueva aparece en los tres modos: **Flotante**, **Mosaico** (Dwindle) y **Tiras** (Scrolling). También puedes abrir sus ajustes desde cualquier modo con `omarchy-shell omarchy.dock settings`.

```sh
omarchy plugin update elmegga.omadock --yes
omarchy plugin remove elmegga.omadock --yes
```

Si quieres volver al dock integrado y conservar OmaDock instalado, ejecuta `omarchy plugin disable elmegga.omadock` y luego `omarchy plugin enable omarchy.dock`.

## Funciones

- **Modos y posición.** Combina Flotante, Mosaico (Dwindle) y Tiras (Scrolling) con los mismos ajustes. Colócalo en cualquiera de los cuatro bordes.
- **Visibilidad.** Siempre visible reserva espacio para ventanas en mosaico y maximizadas y recoloca las flotantes que invaden la franja. Autoocultar libera la franja. Dinámico oculta el dock cuando una ventana lo cubre. Lleva el puntero al borde para recuperarlo. El dock se oculta en pantalla completa exclusiva.
- **Espacios e indicadores.** Muestra las ventanas de todos los espacios o solo las del activo en cada monitor. Los anclajes se conservan. Cada ventana visible en el filtro tiene su indicador y la enfocada se distingue con el acento del tema.
- **Aplicaciones.** Haz clic para abrir o cambiar, usa clic central para otra instancia cuando el lanzador lo permita y clic derecho para anclar. Arrastra para reordenar o anclar. La cuadrícula abre el buscador. OmaDock usa la familia activa de iconos y busca coincidencias locales por identificador, nombre o dominio.
- **Atajos opcionales.** Asigna Ctrl, Shift o Alt con clic izquierdo para abrir otra instancia, minimizar o cerrar. Empiezan desactivados. Minimizar y cerrar actúan sobre una ventana del espacio actual y dan prioridad a la enfocada.
- **Lista emergente.** Deja el puntero sobre el icono de una aplicación abierta y pulsa el título de una ventana para ir a ella. En **Comportamiento → Lista de ventanas** puedes desactivar la lista y los botones por separado. **Cerrar** viene activo y solicita un cierre normal. **Forzar cierre** viene desactivado, pide confirmación y termina el proceso, que puede tener varias ventanas.

![Lista compacta de ventanas con las acciones configuradas](windows.webp)

## Apariencia

Ajusta tamaño y separación de iconos, zoom, margen interior, distancia al borde, redondeo y grosor del borde. El zoom inicial es 38% y se desactiva al ponerlo en 0%. La transparencia sigue al **Tema activo** por defecto o se puede ajustar en **Manual**. Los iconos conservan los colores de la familia activa. Puedes restablecer cada parámetro o recuperar todos los valores de la pestaña Apariencia.

El tamaño de icono predeterminado es **28**, el margen interior es **2** y la distancia al borde es **1**. En modo Siempre visible, el dock más compacto ayuda a conservar la división arriba y abajo de Dwindle en pantallas pequeñas. Se conservan los ajustes personalizados.

[Ajustes de comportamiento](behavior.webp) · [Ajustes de apariencia](appearance.webp) · [Dock e indicadores](dock.webp) · [Confirmación de cierre forzado](force-confirmation.webp). Las capturas muestran ventanas y ajustes de ejemplo.

Los ajustes se guardan en `~/.config/omarchy/shell.json`. La posición y los anclajes se comparten con el dock integrado. La interfaz está disponible en español e inglés.

[Licencia MIT](../LICENSE). Basado en el dock integrado de Omarchy, de David Heinemeier Hansson.
