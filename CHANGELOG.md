# Changelog

Formato basado en [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/).
La versión corresponde a `version:` de `pubspec.yaml`.

## [1.1.0] - 2026-12-30

### Añadido
- Logo de la app: ícono en el celular (adaptable y con soporte de íconos temáticos de Android 13),
  pantalla de acceso y página de descarga.

### Corregido
- Los recordatorios usan un ícono propio, legible en la barra de notificaciones.

## [1.0.0] - 2026-12-29

### Añadido
- Acceso con correo, invitaciones y recuperación de contraseña con códigos de un solo uso.
- Calendario de misas, detalle de cada misa y gestión para administradores.
- Horario semanal: borradores, disponibilidad de los acólitos y días litúrgicos.
- Asistencia: historial propio, lista por misa y correcciones del administrador.
- Eventos personales con recordatorios locales.
- Avisos del grupo y notificaciones en tiempo real.
- Perfil con estadísticas y foto, y panel de administración.
- Página de descarga para Android y publicación automática del APK al subir una etiqueta.
- Aviso dentro de la app cuando hay una versión nueva (Android).

### Cambiado
- Paleta en blanco y negro, inspirada en el hábito dominico de San Juan Macías.
- Flutter 3.50, Gradle 9.5 y Android Gradle Plugin 9.1.

### Corregido
- Permiso `INTERNET` en Android: sin él, la versión release no tenía conexión.
- Íconos de la barra de estado ilegibles sobre la cabecera oscura.
- El detalle de misa no cargaba y las misas borradas seguían en pantalla.
- Los errores de carga ahora se muestran en vez de dejar un indicador girando sin fin.
- Las hojas inferiores quedaban bajo la barra de pestañas.

### Seguridad
- Las funciones de administración ya no se pueden ejecutar sin iniciar sesión.
