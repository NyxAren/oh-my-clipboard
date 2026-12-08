<p align="center">
  <img src="assets/logo.png" width="128" height="128" alt="icono de oh-my-clipboard">
</p>

<h1 align="center">oh-my-clipboard</h1>

<p align="center">
  Un gestor de portapapeles para macOS ligero, gratuito y de código abierto.<br>
  <a href="README.md">English</a> · <a href="README.zh-TW.md">繁體中文</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.ja.md">日本語</a> · <a href="README.ko.md">한국어</a> · <b>Español</b> · <a href="README.fr.md">Français</a> · <a href="README.de.md">Deutsch</a>
</p>

> Esta traducción se ha generado automáticamente. Si encuentras algo raro o incorrecto, avísanos con un issue o un pull request.

---

Pulsa ⇧⌘V para mostrar en la parte inferior de la pantalla todo lo que has copiado y elige una tarjeta para pegarla en la app que estabas usando. Tu historial se queda en tu Mac.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/shots/shelf-en-dark.jpg">
    <img src="docs/shots/shelf-en-light.jpg" width="860" alt="La fila de tarjetas en la parte inferior de la pantalla">
  </picture>
</p>

[Sitio web](https://nyxaren.github.io/oh-my-clipboard/)

## Menos es más

oh-my-clipboard hace una sola cosa: recuerda lo que copias y te deja volver a pegarlo. Tiene las funciones justas para usarlo a diario, y nada que nunca vayas a tocar.

- **Gratuito y de código abierto**: sin cuentas, sin suscripción, sin anuncios
- **Diminuto**: una descarga de unos 3 MB, hecha con los frameworks de Apple; el único componente de terceros es Sparkle, que se encarga de las actualizaciones
- **Privado**: sin sincronización en la nube ni analíticas; tu historial nunca sale de tu Mac

## Funciones

- **Bandeja de tarjetas** en la parte inferior de la pantalla, con el color de la app de la que copiaste
- **Tu propio atajo**: ⇧⌘V por omisión; graba cualquier otra combinación en Ajustes
- **Pega de vuelta** con ↩, como texto sin formato con ⇧↩, o las nueve primeras tarjetas con ⌘1–⌘9
- **Busca** mientras escribes, con filtros como `app:safari`, `type:image` (`text`, `rich`, `link`, `image`, `file`) y `date:today` (`yesterday`, `7d`, `30d`, `2026-05`)
- **Previsualiza** con la barra espaciadora; copia sin pegar con ⌘C; elimina con ⌫ y deshaz con ⌘Z
- **La privacidad primero**: ignora los gestores de contraseñas y el contenido marcado como oculto, te deja excluir cualquier app y borra las entradas automáticamente tras el período de conservación que elijas
- **Sonidos** al copiar y al pegar desde la bandeja (se pueden desactivar)
- **Actualizaciones automáticas**: muestra las novedades y descarga e instala con un clic; opcionalmente incluye versiones preliminares
- **Ocho idiomas**: English, 繁體中文, 简体中文, 日本語, 한국어, Español, Français y Deutsch. Sigue el idioma de tu Mac por omisión; elige otro en **Ajustes › General › Idioma**

## Requisitos

- macOS 26 o posterior
- Para compilar desde el código fuente: Command Line Tools (`xcode-select --install`); no hace falta Xcode completo

## Instalación

Elige **una sola** forma por Mac (consulta [No mezcles métodos de instalación](#mixing)).

### A. Descargar una versión publicada

1. Descarga el `.dmg` más reciente desde [Releases](https://github.com/NyxAren/oh-my-clipboard/releases) y arrastra oh-my-clipboard a Aplicaciones.
2. La app aún no está notarizada por Apple, así que Gatekeeper la bloquea la primera vez. Abre **Ajustes del Sistema › Privacidad y seguridad**, desplázate hacia abajo y haz clic en **Abrir igualmente**.

### B. Compilar desde el código fuente

```zsh
scripts/make-cert.sh   # crea un certificado de firma local (una vez por Mac)
scripts/bundle.sh      # compila, instala en ~/Applications y abre la app; vuelve a ejecutarlo tras descargar cambios
```

### Después de instalar

Activa oh-my-clipboard en **Ajustes del Sistema › Privacidad y seguridad › Accesibilidad**. Sin este permiso, al elegir una tarjeta no se puede pegar en la app que estabas usando.

## Actualizaciones

Una vez al día la app comprueba si hay una versión nueva. Si la hay, una ventana muestra las novedades; haz clic en **Instalar actualización** y la app la descarga, se reemplaza y se vuelve a abrir. Tu historial y tus ajustes se conservan. También puedes elegir **Buscar actualizaciones…** en el menú de la barra de menús en cualquier momento.

Para probar versiones preliminares, activa **Incluir versiones preliminares** en **Ajustes › Acerca de**.

Las actualizaciones se distribuyen con [Sparkle](https://sparkle-project.org) y cada una se verifica con una firma antes de instalarse. La comprobación descarga la lista de actualizaciones desde `nyxaren.github.io` y la actualización desde GitHub, y no envía nada más que el nombre y la versión de la app. Ningún contenido del portapapeles ni dato personal sale de tu Mac. Puedes desactivar **Buscar actualizaciones automáticamente** en el mismo lugar.

<a id="mixing"></a>
## No mezcles métodos de instalación

- El permiso de Accesibilidad está ligado al **certificado de firma** de la app, no a su nombre. Las versiones publicadas y las que compilas tú se firman con certificados distintos.
- Si pasas de una versión publicada a tu propia compilación (o al revés), macOS la trata como otra app: el interruptor de Accesibilidad puede parecer activado, pero no pegará.
- `bundle.sh` instala en `~/Applications`, mientras que el `.dmg` va a `/Applications`. Si existen ambas, puede que la que se abra al iniciar sesión sea la más antigua.
- Si cambias de método: **elimina** oh-my-clipboard de Accesibilidad, vuelve a añadirla y borra la app de la otra ubicación.

## Mover el historial y los ajustes a otro Mac

1. Sal de oh-my-clipboard desde la barra de menús en ambos Mac.
2. Historial: copia la carpeta completa `~/Library/Application Support/OhMyClipboard/` (`clips.sqlite`, `clips.sqlite-wal` y `clips.sqlite-shm` deben moverse juntos).
3. Ajustes:

   ```zsh
   defaults export com.ohmyclipboard.OhMyClipboard ~/Desktop/omc.plist   # en el Mac antiguo
   defaults import com.ohmyclipboard.OhMyClipboard ~/Desktop/omc.plist   # en el Mac nuevo
   ```

Tu historial puede contener contraseñas. Transfiérelo con AirDrop o una memoria USB en lugar de un almacenamiento en la nube, y borra los archivos intermedios después.

## Contribuir

Los informes de errores y las ideas son bienvenidos en [Issues](https://github.com/NyxAren/oh-my-clipboard/issues). Antes de abrir un pull request:

- Para cualquier cosa más grande que un arreglo pequeño, abre primero un issue para acordar el enfoque.
- Añade o actualiza pruebas para el comportamiento que cambies y comprueba que `scripts/test.sh` pasa.
- Limita cada pull request a un solo cambio y describe qué hace y cómo lo has comprobado.
- Para cambios de interfaz, incluye capturas de antes y después en modo claro y oscuro (`scripts/shelf-snapshot.sh` las genera en todos los idiomas).
- Las traducciones distintas del inglés y el chino tradicional, en la app y en los README, se han generado automáticamente. Las correcciones de hablantes nativos son muy bienvenidas.

## Desarrollo

```zsh
scripts/test.sh                        # pruebas unitarias (añade --filter <nombre> para ejecutar algunas)
scripts/e2e-capture.sh                 # prueba de extremo a extremo con un portapapeles privado y una base de datos temporal
scripts/shelf-snapshot.sh <carpeta>    # dibuja la bandeja y la ventana de Ajustes con datos de ejemplo, en todos los idiomas
```

Los textos de la interfaz se escriben en inglés en el código; las traducciones están en `Sources/ClipMac/Resources/<idioma>.lproj/`. Cuando añadas o cambies un texto, actualiza también `Localizable.strings` en todas las carpetas de idioma; las pruebas comprueban que cada texto esté traducido a todos los idiomas. Si no puedes traducir alguno, abre el pull request igualmente e indícalo, y lo completaremos nosotros.

Si el binario de la app se ejecuta con `--watch-pasteboard`, se niega a arrancar a menos que también indiques un `--db` temporal, para que las pruebas nunca escriban en tu historial real.

## Licencia

[MIT](LICENSE). Las actualizaciones usan [Sparkle](https://sparkle-project.org), también con licencia MIT.
