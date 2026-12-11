# TITAN / Zett

[![CI](https://github.com/alexsndersoto04-source/aio/actions/workflows/ci.yml/badge.svg)](https://github.com/alexsndersoto04-source/aio/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/alexsndersoto04-source/aio?label=release\&color=brightgreen)](https://github.com/alexsndersoto04-source/aio/releases/latest)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

**TITAN** es un lenguaje de programación compilado y con tipos comprobados antes de ejecutar. El compilador, el runtime y la biblioteca estándar están escritos en Titan; el repositorio no contiene código Rust (Titan nació como un prototipo en Rust, que sigue en el historial de git, etiqueta `ultimo-con-rust`). Los programas usan la extensión **`.titan`** y se compilan a ejecutables nativos (o a WebAssembly). **Zett** es el nombre con el que se distribuyó antes, sobre todo en Android/Termux.

> Matiz sobre «sin Rust»: en [`selfhost/fuentes/`](selfhost/fuentes) hay archivos `.crate` vendidos con las **fuentes originales de crates.io** de las bibliotecas que el runtime en Titan reproduce (regex, compresión, imágenes…). Son material de referencia, no código del proyecto ni del compilador, y la CI verifica que coinciden byte a byte con crates.io ([`selfhost/fuentes/lista.txt`](selfhost/fuentes/lista.txt) y `SHA256SUMS.txt`).

> **Estado (octubre de 2026).** Plataformas con ejecutable probado: **Linux x86-64** y **Linux ARM64 (Termux)**. En ARM64 el ejecutable se probó en un servidor ARM64 real (GitHub Actions), no en un teléfono. macOS y Windows todavía no tienen ejecutable. Las releases desde [v1.1.0](https://github.com/alexsndersoto04-source/aio/releases) se construyen con el compilador escrito en Titan (sin Rust); las anteriores (hasta v1.0.26) son del prototipo antiguo en Rust y no se actualizan. Lo que está verificado y lo que no, con detalle: [`selfhost/ESTADO.md`](selfhost/ESTADO.md).

```text
código fuente (.titan)
   → lexer → parser → comprobación de tipos → bytecode → optimizador
   → generador de código:  x86-64 directo   |   LLVM (x86-64 y ARM64)   |   WebAssembly
   → ejecutable nativo (sin máquina virtual al ejecutar)
```

## Qué incluye

- **Lenguaje:** funciones, closures, structs, enums con datos, genéricos `<T>` (en funciones, structs, enums, alias e `impl<T>`), `match`, traits, módulos e imports, constantes, alias de tipos, arrays, mapas, rangos, interpolación de strings, `Option` / `Result` y el operador `?`.
- **Ejecutables nativos:** `titan run` y `titan compile` generan código de máquina. El backend propio produce x86-64; el backend LLVM (necesita `clang` y `lld`) produce x86-64 o ARM64 (`--target aarch64`).
- **Concurrencia:** `spawn`, `join`, canales, `select` y timeouts, sobre fibras cooperativas (no hilos del sistema). Ver [`docs/CONCURRENCY.md`](docs/CONCURRENCY.md).
- **WebAssembly:** `titan wasm` genera módulos con memoria lineal, strings, arrays, mapas, structs y enums, más un host JavaScript para DOM, eventos, `fetch`, WebSocket y Canvas.
- **Herramientas:** CLI `titan`, REPL, proyectos con `Titan.toml`, servidor LSP, servidor DAP y depurador interactivo.
- **Gestor de paquetes: Zett.** `zett add`, `zett fetch`, `zett update`, `zett pack`, `zett publish`: dependencias remotas verificadas con SHA-256 y firmas Ed25519. Ver [`docs/ZETT.md`](docs/ZETT.md).
- **Biblioteca estándar:** 813 funciones en 73 espacios de nombres `std::*`, escritas en Titan (ver abajo).

## Descargas e instalación

### Opción A: paquete `zett` con el gestor del sistema (Debian/Ubuntu y Termux)

Cada release publica paquetes `.deb` con el nombre **`zett`** (dentro va el compilador `titan` y, con ese
nombre, el gestor de paquetes de Titan) más un repositorio apt propio:

```bash
# Debian / Ubuntu (x86-64, ARM64 o ARM de 32 bits)
wget https://github.com/alexsndersoto04-source/aio/releases/latest/download/zett_amd64.deb
sudo apt install ./zett_amd64.deb      # deja titan y zett en el PATH
titan version && zett version

# Termux (Android: x86_64, aarch64, arm) — usa pkg, que es apt con su prefijo
pkg install ./zett_aarch64.termux.deb

# Repositorio apt (rama zett-repo), para actualizar con apt en vez de a mano:
#   deb [trusted=yes] https://raw.githubusercontent.com/alexsndersoto04-source/aio/zett-repo/sistema ./
#   deb [trusted=yes] https://raw.githubusercontent.com/alexsndersoto04-source/aio/zett-repo/termux ./
#
# Si la release publica `Release.gpg` (la CI firma el Release cuando el repositorio
# tiene el secret APT_GPG_PRIVATE_KEY), es preferible verificar la firma en vez de
# confiar a ciegas: la clave pública está en selfhost/titan-repo.gpg.asc (huella
# A32D F693 9F17 0A99 7B8F D2FD 383A 1AF9 6B79 EBCF). Guárdala en el llavero de
# apt y usa «signed-by» en su lugar, por ejemplo:
#   curl -fsSL https://raw.githubusercontent.com/alexsndersoto04-source/aio/main/selfhost/titan-repo.gpg.asc | gpg --dearmor | sudo tee /etc/apt/keyrings/titan.gpg > /dev/null
#   deb [signed-by=/etc/apt/keyrings/titan.gpg] https://raw.githubusercontent.com/alexsndersoto04-source/aio/zett-repo/sistema ./
```

Los paquetes los construye la CI (`selfhost/empaquetar_deb.sh`, `selfhost/repo_apt.sh`), que además prueba el
de x86-64 en la propia CI y el de ARM64 en una máquina ARM64 real; el de ARM de 32 bits y los de Termux se
comprueban con el emulador de ARM32 y extrayéndolos en un prefijo. Detalles y resultados en
[`selfhost/ESTADO.md`](selfhost/ESTADO.md), «Paquetes oficiales `zett`».

### Opción B: Paquetes precompilados (Linux x86-64 y ARM64)

En [GitHub Releases](https://github.com/alexsndersoto04-source/aio/releases/latest) se publican paquetes precompilados para ambas arquitecturas de Linux, con el ejecutable `titan`, el gestor de paquetes `zett` y el runtime nativo (`native/`):

- **Linux x86-64:** [`titan-linux-x86_64.tar.gz`](https://github.com/alexsndersoto04-source/aio/releases/latest/download/titan-linux-x86_64.tar.gz)
- **Linux ARM64 (`aarch64` / Termux):** [`titan-linux-aarch64.tar.gz`](https://github.com/alexsndersoto04-source/aio/releases/latest/download/titan-linux-aarch64.tar.gz)
- **Sumas de verificación:** [`SHA256SUMS.txt`](https://github.com/alexsndersoto04-source/aio/releases/latest/download/SHA256SUMS.txt)

### Opción C: Construir desde las fuentes (Linux x86-64)

Titan se construye desde las fuentes en **Linux x86-64**, con `bash` y `gzip`. El repositorio incluye una **semilla**: el compilador ya compilado (7,7 MB, `selfhost/semilla/`) que compila el compilador escrito en Titan. Después el compilador se compila a sí mismo dos veces y se comprueba que el resultado sea idéntico byte a byte (punto fijo). Tarda unos 2–3 minutos.

```bash
git clone https://github.com/alexsndersoto04-source/aio.git
cd aio
bash selfhost/bootstrap.sh      # construye selfhost/titan
selfhost/titan version
```

Para usarlo desde cualquier carpeta, enlaza el ejecutable (necesita su carpeta `native/` al lado; un enlace simbólico funciona):

```bash
ln -s "$PWD/selfhost/titan" ~/.local/bin/titan
```

### ARM64 y Termux

> **ARM de 32 bits.** Desde el 2026-10-12 hay paquete `armhf`/`arm` (Debian/Termux) con el compilador
> compilado para ARM de 32 bits, comprobado con el emulador de ARM32; en un aparato de 32 bits de verdad no se
> ha probado todavía. Un Termux de 32 bits (`uname -m` dice `armv7l` o `armv8l`) en un teléfono con núcleo de
> 64 bits **sí puede usar el paquete de 64 bits** (el binario aarch64 corre; caso probado: Redmi 9C).
> Ver [`docs/GUIA_TERMUX.md`](docs/GUIA_TERMUX.md).

El flujo `Linux ARM64 (Termux)` de GitHub Actions construye `titan-linux-aarch64.tar.gz` y lo verifica en una máquina ARM64 real: 95 programas dan la misma salida que con x86-64. En ARM64, `titan` requiere `clang` y `lld` instalados. Guía e instrucciones detalladas: [`docs/GUIA_TERMUX.md`](docs/GUIA_TERMUX.md); instalador automático: [`selfhost/instalar-termux.sh`](selfhost/instalar-termux.sh).

### Cruzar de arquitectura

```bash
titan compile programa.titan --target aarch64   # desde x86-64 a ARM64 (usa LLVM)
```

## Primer programa

```titan
fn factorial(n: int) -> int {
    if n <= 1 { return 1 }
    n * factorial(n - 1)
}

fn main() {
    let mut total = 0
    for i in 1..=5 {
        total += factorial(i)
    }
    print("total = {total}")
}
```

```bash
titan run hola.titan
```

Para crear un proyecto: `titan new mi_app && cd mi_app && titan run`.

¿Primera vez con Titan? La [**guía rápida**](docs/GUIA_RAPIDA.md) recorre el lenguaje en 20 minutos con programas que se ejecutan y su salida real (están en [`examples/guia/`](examples/guia)).

## Biblioteca estándar

813 funciones en 73 espacios de nombres, todas con cuerpo en Titan (se mide con `bash selfhost/native/cobertura.sh -v`). Las limitaciones de cada pieza están declaradas en [`selfhost/ESTADO.md`](selfhost/ESTADO.md). Referencia: [`docs/STDLIB.md`](docs/STDLIB.md).

| Área | Incluye |
|---|---|
| Texto y formatos | Unicode, regex, encoding, bytes, checksum, JSON, CSV, YAML, XML, URL, UUID, gzip/zstd, TAR/ZIP |
| Criptografía | SHA-2, SHA-3, BLAKE3, HMAC, ChaCha20-Poly1305, AES-GCM, Argon2id, bcrypt, JWT |
| Red | HTTP/HTTPS, TLS 1.2/1.3 con validación X.509, DNS, SMTP, WebSocket, servidor HTTP con router |
| Datos | SQLite (motor SQL propio), PostgreSQL, MySQL, migraciones, pools, Redis |
| Sistema | Archivos, procesos, señales, vigilancia de archivos, variables de entorno, procfs |
| Terminal y multimedia | TUI, imágenes PNG/JPEG/WebP/BMP/GIF, QR, gráficos SVG, audio WAV/FLAC/Vorbis |
| IA local | Tokenizadores HuggingFace, ONNX propio, BERT (modelos pequeños), vectores |
| Interfaz y dispositivos | Motor 2D, GUI con rasterizador por software, ventana en Wayland, Termux:API |
| Web | WebAssembly con host JavaScript: DOM, eventos, `fetch`, Canvas 2D, WebGL2 |

Limitaciones conocidas que conviene saber antes de usarla:

- No hay sistema de permisos ni `--sandbox` en los ejecutables nativos: un programa puede usar archivos, procesos y red.
- Audio: no decodifica MP3, Opus, AAC, AIFF ni CAF; la salida a altavoces va por un reproductor del sistema y no se ha probado en hardware real.
- SQLite: sin FTS, RTREE, ATTACH, EXPLAIN ni tablas temporales; `VACUUM` y `ANALYZE` no hacen nada.
- `std::web` y `std::wasm` solo funcionan con un host JavaScript (fuera de él devuelven error).
- La memoria no se puede limitar por tarea (`spawn_quota` no existe en nativo).

## Comandos de la CLI

```text
titan new <directorio> [--path DIR]  Crear un proyecto (con --path, en DIR/<nombre>)
titan check [archivo|proyecto]       Comprobar sintaxis y tipos
titan run [archivo|proyecto]         Compilar y ejecutar
titan compile <archivo> [-o salida] [--target x86_64|aarch64|armv7]
titan build / exec                   Escribir y ejecutar bytecode .tbc validado
titan wasm [archivo|proyecto]        Generar WebAssembly
titan test [proyecto]                Ejecutar cada tests/*.titan (los auxiliares sin `main` se omiten)
titan debug [ruta] -b archivo:línea  Depurador interactivo
titan repl                           REPL: cada línea es un programa independiente, no guarda estado
titan add / fetch / update           Dependencias remotas (igual que `zett`, ver abajo)
titan keygen / pack / publish        Paquetes .tpkg firmados con Ed25519 (igual que `zett`)
titan lsp / dap                      Servidores para editores
titan version
```

### Zett, el gestor de paquetes

`zett` es el gestor de paquetes de Titan. Es el mismo ejecutable que `titan`, con otro nombre (el paquete trae el enlace `zett → titan`):

```text
zett add <paquete> [requisito]     Añadir una dependencia a Titan.toml
zett fetch  (o install)            Descargar, verificar (SHA-256 y firma Ed25519) e instalar
zett update                        Actualizar dependencias
zett keygen / pack / publish       Crear, firmar y publicar un paquete .tpkg
```

Detalle, qué comprueba antes de instalar y qué está probado: [`docs/ZETT.md`](docs/ZETT.md). Importante: este repositorio incluye el cliente, no un servidor de registro.

Un proyecto tiene `Titan.toml`, `src/main.titan` y opcionalmente `tests/*.titan`. Los imports se canonicalizan, se detectan ciclos y no pueden salir del árbol de fuentes. Ver [`docs/PROJECTS.md`](docs/PROJECTS.md).

## Estructura del repositorio

```text
selfhost/          el compilador, el runtime y la biblioteca estándar, todo en Titan
  native/            runtime y las 813 funciones std::* (más backends x86-64, LLVM y WebAssembly)
  semilla/           compilador ya compilado para arrancar (bootstrap.sh)
  tests/             pruebas del compilador, del runtime, del depurador y de ARM64 y ARM de 32 bits
  ESTADO.md          estado verificado, pruebas y limitaciones
docs/              documentación (el índice, ordenado por objetivo, es docs/README.md)
examples/          programas de ejemplo
stdlib/            módulos de la biblioteca estándar que viven en archivos .titan
projects/moon/     Moon, una aplicación completa (API en Titan + interfaz web)
site/              página oficial (generada desde site-src/)
.github/workflows/ CI: pruebas, ARM64 real, comprobaciones de Moon y página
Dockerfile, render.yaml, wrangler.jsonc   despliegue de Moon
```

## Ejemplos y proyectos

La carpeta [`examples/`](examples) tiene más de 50 programas (todos pasan `titan check`): lenguaje, servidor web, bases de datos, criptografía, tokenizador, ONNX, gráficos, TUI, etc. Algunos necesitan recursos externos (internet, un servidor de base de datos, una pantalla, un modelo ONNX).

```bash
titan run examples/hello.titan
titan run examples/webserver.titan
titan run examples/tokenizer.titan
```

[`projects/moon`](projects/moon) es Moon, una red social completa: cuentas, publicaciones, mensajes en tiempo real y moderación, sobre PostgreSQL. Incluye el backend escrito en Titan (17 módulos que pasan `titan check`; la CI lo comprueba) y una interfaz web en React. El servidor que se prueba de punta a punta en su carpeta es el de Node (`projects/moon/server`); ver [`projects/moon/LEEME.md`](projects/moon/LEEME.md).

## Desarrollo y validación

```bash
bash selfhost/verify_fixpoint.sh       # el compilador se compila a sí mismo: etapas 1, 2 y 3 idénticas
bash selfhost/native/cobertura.sh -v   # funciones std:: con cuerpo en Titan
bash selfhost/tests/arm64_diff.sh      # diferencial x86-64 / ARM64 (en CI de ARM64)
bash selfhost/tests/arm32_diff.sh      # diferencial x86-64 / ARM de 32 bits (aquí, con el ejecutor)
bash selfhost/tests/vm_diff.sh         # diferencial nativo / VM de bytecode del propio compilador (sin `zett`)
bash selfhost/native/verify_native.sh  # corpus completo: nativo vs la VM del port (VM=zett para la de Rust)
bash selfhost/native/verify_json.sh    # std::json::parse: nativo vs la VM del port en 97 casos
```

`--target armv7` produce un ELF32 estático para ARMv7 y `selfhost/native/arm32/correr.py` lo ejecuta con un
procesador ARMv7 real (unicorn) y las llamadas al sistema de Linux servidas desde Python: se puede compilar y
probar ARM de 32 bits desde x86-64 sin ningún dispositivo. Detalles, pruebas y límites en
[`selfhost/ESTADO.md`](selfhost/ESTADO.md), «ARM de 32 bits».

Las pruebas de `selfhost/tests/` se escribieron comparando contra la implementación original en Rust; ese oráculo ya no está en el repositorio. Varias de ellas ya comparan el port consigo mismo (el código nativo contra la VM de bytecode: `vm_diff.sh`, `verify_native.sh` en su modo por omisión y `verify_json.sh`); las que todavía necesitan el `zett` de Rust están en [`selfhost/tests/LEEME.md`](selfhost/tests/LEEME.md), que explica cómo reconstruirlo (`git checkout ultimo-con-rust`).

## Documentación

Índice completo, ordenado por objetivo: [`docs/README.md`](docs/README.md). También está publicada, con menú y buscador, en la [página oficial](https://alexsndersoto04-source.github.io/aio/).

- [Guía rápida (20 minutos)](docs/GUIA_RAPIDA.md)
- [Zett, el gestor de paquetes](docs/ZETT.md)
- [Mapa de `selfhost/` (cómo está hecho y cómo se construye)](selfhost/README.md)
- [Ejemplos](examples/README.md)
- [Estado verificado y limitaciones](selfhost/ESTADO.md)
- [Arquitectura](docs/ARCHITECTURE.md)
- [Especificación del lenguaje](docs/SPEC.md) y [sintaxis](docs/TITAN_SYNTAX.md)
- [Biblioteca estándar](docs/STDLIB.md) y [extras](docs/EXTRAS.md)
- [Proyectos, módulos y tests](docs/PROJECTS.md)
- [Concurrencia](docs/CONCURRENCY.md)
- [WebAssembly](docs/WASM.md)
- [Red, HTTP, TLS y WebSocket](docs/NETWORKING.md)
- [Bases de datos](docs/DATABASE_API.md)
- [Paquetes](docs/PACKAGE_REGISTRY.md)
- [LSP](docs/LSP.md), [DAP](docs/DAP.md) y [depurador](docs/DEBUGGER.md)
- [Guía de Termux](docs/GUIA_TERMUX.md)
- [Historial de cambios](CHANGELOG.md)

## Contribuir

Las contribuciones al compilador, la biblioteca estándar, las herramientas y la documentación son bienvenidas. Consulta la [`Guía de Contribución (CONTRIBUTING.md)`](CONTRIBUTING.md) para conocer la configuración del entorno de desarrollo, la suite de pruebas y el proceso para enviar un Pull Request.

## Licencia

TITAN se distribuye bajo la licencia [MIT](LICENSE).
