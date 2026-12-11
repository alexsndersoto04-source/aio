# Zett / TITAN — Changelog

> Las entradas con número `1.x.0` de más abajo (hasta 1.3.0) usan la numeración interna del prototipo en Rust y no coinciden con las
> etiquetas de las releases de GitHub (`v1.0.x` del prototipo; `v1.1.0` y posteriores, con Titan). Esas entradas describen el prototipo escrito en Rust, que se reemplazó por el compilador escrito en
> Titan. Varias cosas que mencionan ya no existen (por ejemplo `std::audio::cloud_*`, `--sandbox`, `spawn_quota`, la VM).
> El estado real y vigente está en `selfhost/ESTADO.md`.

## Sin publicar — 2026-10-12 (f) — ARM de 32 bits: los ayudantes de la RTABI, con la ABI de clang

**El lenguaje no cambia.** Cambia lo que el backend escribe en el `.ll` para ARM de 32 bits, y una prueba
nueva en la CI. Los dos fallos solo se veían con clang y lld de verdad: con el clang de zig (destino
`arm-linux-none`, coma flotante por software) la ABI del módulo *es* la base de ARM y el `compiler-rt` de zig
aporta lo que faltaba.

- **Faltaban tres nombres de la ABI de ARM.** El backend escribe en el `.ll` sus propios ayudantes para lo
  que en 32 bits no es una instrucción. Estaban los de toda la vida (`__udivsi3`, `__floatdidf`,
  `__fixdfdi`…) y los de la RTABI para la división (`__aeabi_uidiv`, `__aeabi_idivmod`…), pero no
  `__aeabi_l2d` (entero de 64 → double), `__aeabi_ul2d`, `__aeabi_d2lz` (double → entero de 64),
  `__aeabi_d2ulz`, `__aeabi_uldivmod` ni `__aeabi_ldivmod`. Los pide clang al bajar `sitofp i64 → double`,
  `fptosi double → i64` y las divisiones de 64 bits, así que el enlazado moría con
  `ld.lld: error: undefined symbol: __aeabi_l2d`.
- **Y los que tocaban `double` llevaban la ABI del módulo, no la base de ARM.** La RTABI dice que los
  ayudantes `__aeabi_*` pasan y devuelven los `double` por los registros normales (`r0`/`r1`); en un módulo
  con coma flotante por hardware (`armv7-linux-gnueabihf`, lo que enlaza la CI) la ABI del módulo los
  devuelve en `d0`. Ahora esas cuatro funciones llevan `arm_aapcscc` y el llamante encuentra el número donde
  lo busca. Sin esto el enlazado **no se queja** y los números salen mal: `parse_float("1")` devolvía
  `5e-324` (los bits del entero, sin convertir) en vez de `1`.
- **La memoria que clang se inventa él solo.** Con el enlazado ya resuelto salió el siguiente:
  `ld.lld: error: undefined symbol: memset`. Al optimizar, LLVM cambia un bucle que rellena o copia bytes
  por una llamada a `memset`, `memcpy` o `bcmp` (lo hace el paso que reconoce bucles, no el programa), y sin
  libc no hay a quién llamar: el compilador, que tiene bucles así dentro, no enlazaba. Ahora el backend
  escribe también esas funciones en el `.ll` para ARM de 32 bits: `memset`, `memcpy`, `memmove`, `memcmp` y
  `bcmp`, más los nombres de la RTABI (`__aeabi_memset` —con la longitud antes del byte—, `__aeabi_memclr`,
  `__aeabi_memcpy`, `__aeabi_memmove`). Comprobadas bajo el emulador llamándolas de verdad, con solapes
  incluidos: las siete comprobaciones dan `si`.
- **Prueba nueva en la CI**: `selfhost/tests/arm32_diff.sh decimales.titan basico.titan` compila esos
  programas para ARM de 32 bits con el camino real (clang + lld) y compara byte a byte su salida con la del
  mismo programa en x86-64, ya dentro del emulador de ARM32. Aquí, en esta máquina, la muestra corta entera
  por ese camino da **20 idénticos, 0 distintos**.

## Sin publicar — 2026-10-12 (e) — paquetes oficiales `zett` para Debian/Ubuntu y Termux

**El lenguaje y el compilador no cambian** (nada del compilador: solo herramientas de empaquetado y pruebas).
Detalle y resultados, en [`selfhost/ESTADO.md`](selfhost/ESTADO.md), «Paquetes oficiales `zett` para los tres
binarios».

- **Nuevo `selfhost/empaquetar_deb.sh`**: arma el paquete con el nombre **`zett`** (dentro, `titan` y el enlace
  `zett`) para Debian/Ubuntu (`amd64`, `arm64`, `armhf`) y para Termux (`x86_64`, `aarch64`, `arm`), con el
  runtime `native/` incluido y el `control` completo (`Provides: titan`, `Depends: clang, lld` en ARM).
  Determinista (fecha del último commit).
- **Nuevo `selfhost/repo_apt.sh`**: escribe `Packages`, `Packages.gz` y `Release` (con sus hashes y tamaños) y
  comprueba con el `apt` de verdad que el repositorio se lee; firma el `Release` si se le da `GPG_KEY`.
- **Nuevo `selfhost/probar_paquetes.sh`**: prueba los seis paquetes de una vez. En esta máquina: **pasan 24,
  fallan 0**, y los 2 que no se pueden probar aquí (ejecutar el paquete de ARM64) los prueba la CI en una
  máquina ARM64 real. Se instaló con `apt` desde el repositorio, y el paquete instalado compiló y ejecutó un
  programa, generó su clave y firmó un `.tpkg`.
- **ARM de 32 bits ya tiene paquete**: `titan` compilado para `armv7` (7,7 MB) dentro de `zett_…_armhf.deb` y
  `zett_…_arm.termux.deb`. El binario del paquete responde bajo el emulador de ARM32 y, con los dos fallos del
  emulador corregidos, **compiló de verdad un programa** ahí dentro (39m56s bajo emulación): dejó un ejecutable
  que imprime `respuesta 42`. En un aparato de 32 bits de verdad no se ha probado todavía, y así queda escrito.
- **Dos fallos corregidos en el emulador de ARM32** (`native/arm32/correr.py`): se tragaba los argumentos del
  programa que empezaran por `--` (así `titan compile x --target armv7` perdía el `--target`) y contestaba
  `/proc/self/exe` con la ruta del intérprete (el compilador creía ser Python y buscaba el runtime al lado de
  Python). Ahora solo `--codigo` y `--max-passos N` son del ejecutor, y `/proc/self/exe` (y `/proc/<pid>/exe`)
  es el programa emulado, como con qemu-user.
- **CI** (`.github/workflows/arm64.yml`): construye los seis paquetes y los dos índices, prueba el de x86-64 en
  la CI, el de ARM64 en la máquina ARM64 real y el de ARM de 32 bits con el emulador; al etiquetar una versión
  sube los `.deb` a la release y publica el repositorio en la rama `zett-repo` (`sistema/` y `termux/`).
- **El binario de ARM de 32 bits también va en la página oficial:** `selfhost/empaquetar.sh` acepta `armv7` y
  la release publica `titan-linux-armv7.tar.gz` además de los `.deb` (y copias sin versión,
  `zett_amd64.deb` y compañía, para que las direcciones del README y de la web no envejezcan). La página
  (`site-src/plantillas/inicio.html`) enseña las tres arquitecturas, la instalación con `apt`/`pkg` y el
  repositorio apt; regenerada y con los 121 enlaces comprobados.
- README, `docs/GUIA_TERMUX.md` (con la instalación por `pkg install ./zett_aarch64.termux.deb`) y
  `selfhost/ESTADO.md` al día (incluida la frase que decía que ARM de 32 bits no estaba soportado, que ya no
  es cierta: hay paquete y binario, comprobados con el emulador).

## Sin publicar — 2026-10-12 (d) — `std::onnx` verificado sin el Rust

**El lenguaje y el compilador no cambian** (no se toca nada del runtime salvo pruebas): el punto fijo sigue
siendo `02110549…bded8f`. Detalle en [`selfhost/ESTADO.md`](selfhost/ESTADO.md), «std::onnx en Titan».

- **`tests/onnx/run.sh` ya no necesita el `zett` de Rust.** Su oráculo principal es onnxruntime, que no es
  Rust: `compare.py` toma el `zett` como argumento opcional y, si no lo hay, compara solo con onnxruntime
  (diciéndolo en cada línea) y comprueba la forma de la salida nativa de `errors.titan` en vez de compararla
  línea a línea con tract. Con `zett` todo sigue como antes, incluidos los 14 mensajes idénticos.
- **Resultado real, las dos formas:** sin `zett`, 35 modelos (cada uno con y sin `load_shape`), **70
  comprobaciones idénticas a onnxruntime, 0 fallas**, `ONNX: TODO OK`; con el `zett` de la rama `binaries`
  (sha256 comprobado, `titan 1.0.0`, arrancado con una `libasound.so.2` de prueba porque aquí no hay ALSA y
  el sonido no se usa), **las 70 también idénticas a tract** (3 sin tract por no ejecutarlas), los mensajes
  de error idénticos y `ONNX: TODO OK`. La receta del apaño de ALSA queda en `tests/LEEME.md`.
- `run_bert.sh` (BERT) sigue pidiendo `zett`, `torch`, `transformers` y `onnxscript`; no es objeto de este
  cambio.

## Sin publicar — 2026-10-12 (c) — `std::net` frente a glibc de verdad, sin el Rust

**El lenguaje no cambia** y el punto fijo tampoco (no se toca nada del compilador):
`titanc1 == titanc2 == titanc3`, SHA-256
`02110549e9190578b2bb47e425045a3bb39d1aa1ebc49dff9c12fb5638bded8f`. Detalle en
[`selfhost/ESTADO.md`](selfhost/ESTADO.md), fila de `std::net`.

- **`native/net/comparar.sh` ya no necesita el `zett` de Rust.** Aquí Rust no tenía nada propio que comparar:
  `std::net` llamaba a `getaddrinfo` de glibc, así que la referencia ahora es esa misma glibc de verdad, con
  `native/net/oraculo_glibc.py` (getaddrinfo por ctypes, sockets y connect reales). Con `ZETT=/ruta/a/zett` el
  arnés sigue usando la VM de Rust para la comparación histórica.
- **Corregido un falso «igual»:** 24 de las 27 configuraciones ejecutaban `true` en vez del cliente (el comodín
  sobraba), así que pasaban sin probar nada. Quitado; además el arnés ahora falla si alguno de los dos lados no
  produce ninguna línea, para que dos salidas vacías no cuenten como iguales (probado con dos salidas vacías:
  informa `DISTINTO … sin salida`).
- **Resultado real:** `sudo bash native/net/comparar.sh /tmp/prueba_net` con `dns_falso.py` (127.0.0.53) y
  `servidores.py` en marcha, 33 URLs × 27 configuraciones de `/etc` (resolv.conf, nsswitch.conf, host.conf,
  gai.conf, hosts, variables de entorno): **27 iguales, 0 distintas**; `/etc` restaurado al terminar.

## Sin publicar — 2026-10-12 (b) — `titan run --tty` y `std::process::run_inherit`

Sin cambios en el lenguaje para el código que ya existía (se **añade** una función a la biblioteca estándar).
Punto fijo verificado con estos cambios: `titanc1 == titanc2 == titanc3`, SHA-256
`02110549e9190578b2bb47e425045a3bb39d1aa1ebc49dff9c12fb5638bded8f` (cambia respecto del anterior porque la
tabla de nativas vive dentro del compilador). Detalle en [`selfhost/ESTADO.md`](selfhost/ESTADO.md),
«LLVM, libm, terminal y HTTP/TLS sin el Rust».

- **Nativa nueva: `std::process::run_inherit(argv) -> Int`** (la 813): ejecuta el programa dejándole los
  descriptores 0, 1 y 2 del proceso —sin captura, sin tope de 4 MiB y sin plazo— y devuelve su código de
  salida, como `Command::status()` de Rust. Errores y mensajes son los de `run` (argv vacío, NUL en el argv,
  errno del `exec`); un hijo terminado por una señal devuelve -1.
- **`titan run --tty` y `titan exec --tty`:** lanzan el programa con `run_inherit`, así que las teclas y el
  tamaño de la ventana llegan al programa y sus prompts salen cuando toca. Sin `--tty` nada cambia (captura y
  `/dev/null`, como hasta ahora) y `titan test` sigue capturando para poder informar el detalle de cada
  prueba. Era el último obstáculo de los arneses de terminal: con esto **`native/term/verificar.sh` da 11 de
  11** (sin `--tty` daba 9) y **`native/readline/verificar.py` pasa completo** contra la VM de bytecode del
  port.
- **Prueba nueva en el corpus:** `tests/native/std_process_inherit.titan` (códigos de salida, salida
  heredada, señal y los tres errores de argv); verificada en el subconjunto del 2026-10-12 (4/4 idénticos
  junto a `std_process_timeout`, `std_error_ln` y `retorno`).
- **Recuento al día:** la biblioteca estándar pasa a 813 funciones (los documentos y `site-src/generar.py`
  lo verifican solos: su aserción exige el número correcto). `native/cobertura.sh -v`: **813 / 813 con
  cuerpo en Titan**.

## Sin publicar — 2026-10-12 (los últimos arneses sin el Rust)

LLVM, libm, terminal y HTTP/TLS. **El lenguaje no cambia**: ninguna construcción antes válida deja de
compilar. Detalle y evidencia, en [`selfhost/ESTADO.md`](selfhost/ESTADO.md), «LLVM, libm, terminal y
HTTP/TLS sin el Rust».

- **Los arneses de LLVM ya no piden `zett`:** `native/llvm/punto_fijo.sh` da **el mismo compilador y el
  mismo IR byte a byte** (`0fe64fe0…` y `4b7039ec…`); `native/llvm/verificar.sh` sobre 6 programas
  (incluidos `archive_tar` y `std_process_timeout`): **6 idénticos, 0 distintos, 0 no admitidos**;
  `native/llvm/arm64_objetos.sh`: 3 objetos AArch64, 0 rechazados; `native/llvm/arm64_referencias.sh`:
  3 referencias, 0 tiempos agotados. `arm64_comparar.sh` sigue necesitando hardware ARM64 real.
- **`native/libm/verify_libm.py`:** el ejecutable lo arma el compilador del port (`titanc3`) y la
  comparación es contra `libm.so.6` del sistema: **2000 casos, 0 distintos**.
- **`native/term/verificar.sh`, sin Rust: 9 de 11.** Las dos que fallan son las que teclean en una
  pseudoterminal, y el motivo es el lanzador, no `std::term`: `titan run` y `titan exec` dan `/dev/null`
  como entrada al programa y se guardan su salida para imprimirla al final
  (`native/std_process.titan:1475`, `/dev/null` en la 1508, tope de 4 MiB en la 1584). Con la VM de Rust el
  programa corría dentro de `zett` y heredaba la terminal. Repararlo cambia el orden de `stdout`/`stderr` de
  `titan run`/`exec` y quita ese tope, así que queda a decisión del usuario.
- **`native/http_full/verificar.py`, sin Rust:** el HTTP se compara contra la VM de bytecode del port
  (`vm_port.py`) y sale idéntico; el HTTPS se prueba con una CA, un certificado de servidor y un servidor
  TLS locales de verdad. El arnés tenía dos supuestos del Rust que ya no valen y se corrigieron: el cliente
  TLS confía en las anclas de `native/std_roots.titan` (no lee `SSL_CERT_FILE`), así que el cliente de la
  prueba se compila con `std_roots.titan` regenerado por `native/gen_roots.py` —como en
  `tests/pkg/registro/estatico.sh`—, y el certificado de servidor ya no es un `req -x509` suelto (que con
  OpenSSL 3 sale `CA:TRUE` y es un error X.509 real, `CaUsedAsEndEntity`), sino un certificado firmado por
  una CA. Comprobado: certificado confiable aceptado con redirección, `chunked` y gzip (y `std::http`
  también), CA desconocida y nombre incorrecto rechazados, y el plazo se aplica.
- **Diferencia anotada:** cuando se agota `timeout_ms`, el port informa el errno
  (`Resource temporarily unavailable (os error 11)`) en HTTP simple y en HTTPS, mientras que la referencia
  de Rust decía `timed out`; el plazo corta a tiempo (0,105 s con plazo de 100 ms contra un servidor que
  tarda 0,5 s).

## Sin publicar — 2026-10-11 (cambios tras 1.3.0)

Herramientas, CI, diagnósticos, ARM de 32 bits y documentación. **El lenguaje no cambia**: ninguna
construcción antes válida deja de compilar. Punto fijo verificado de nuevo con estos cambios
(`titanc1 == titanc2 == titanc3`, SHA-256 `0fe64fe0…`). Detalle y evidencia, en
[`selfhost/ESTADO.md`](selfhost/ESTADO.md), «Herramientas, CI y documentación sin `zett`»,
«Números del JSON y el diferencial nativo contra la VM (2026-10-11)», «Cargador y CLI: lo que
destaparon las pruebas del LSP y el DAP (2026-10-11)» y «ARM de 32 bits (2026-10-11)».

- **Números del JSON (arreglo importante):** el lector de decimales de `selfhost/native/std_json.titan`
  multiplicaba o dividía por potencias de diez (dos redondeos), así que algunos números salían con un bit de
  diferencia: `-2.416471603113579e-47` se leía como `-2.4164716031135787e-47`. Además de cambiar el valor,
  rompía el artefacto de bytecode: `titan build` guarda un CRC-32 del JSON del módulo y `titan exec` lo
  recalcula al leerlo, así que un número que cambiaba de texto hacía que el artefacto se rechazara
  («bytecode checksum mismatch»). Ahora los números del JSON usan el mismo analizador exacto que los
  literales de las fuentes (`fl_parse`, el de `float.titan`): 2010 números difíciles generados con Python
  (dobles aleatorios, 17 dígitos significativos, subnormales, extremos, mantisas de 30-40 dígitos y enteros
  enormes) coinciden bit a bit con `float()` de Python.
- **Regresión del corpus sin `zett` (`selfhost/tests/vm_diff.sh`, nuevo):** compara las dos formas de
  ejecutar un programa en el port —nativo (`titan run`) y su propia VM de bytecode (`titan build` +
  `titan exec`)— sobre las mismas muestras que el resto de los diferenciales. Al no existir ya la VM de
  Rust, esta es la comparación que mantiene viva la regresión del corpus. Los programas no deterministas
  (dos corridas nativas distintas) se cuentan aparte. Muestra corta: 14 idénticos, 0 distintos; muestra
  amplia (uno de cada cuatro ficheros de `tests/native`): 55 idénticos, 0 distintos.
- **Compilador de pruebas (`selfhost/prueba_interna.titan`), arreglo:** tenía tres copias viejas de
  `frontend.titan` (`raw_signatures`, `diag_line`, `front`): le faltaban siete operaciones `std::raw::`
  añadidas después y no llamaba al optimizador, así que no podía compilar nada que cargara
  `native/sys_bare.titan` (`unknown variable or function 'std::raw::sysreg'`) — es decir, ninguno de los
  programas de prueba que usan las comparaciones internas. Ahora usa el front-end de verdad
  (`import frontend`), y `native/uwidth/verificar.sh` lo arma con `titan compile` en vez de `zett run`.
- **Los fuzzers diferenciales sin el Rust:** regex, url, router, QR, archive y compress comparaban el
  nativo contra la VM de Rust. Ahora comparan las dos formas de ejecutar en el port con un ayudante común
  (`selfhost/native/vm_port.py`: compila el programa a `.tbc` una vez y lo ejecuta con `titan exec`).
  Resultados: router 300 casos, url 400, url/todos 0x0–0x400, archive 250, regex (analizador y traducción)
  250+250, regex/busca 250, QR 25, compress 400, compress_enc 300 (6,6 MB) y compress_zstd 200: **0
  diferencias** en todos. Detalles y lo que necesita material externo (el `core.rs` de miniz_oxide 0.8.9 y
  el módulo `zstandard` de Python), en `selfhost/ESTADO.md`.
- **`native/image/verificar.sh` sin `zett`:** el lado «VM» es la VM de bytecode del port (`titan build` +
  `titan exec`) y los binarios nativos los arma `titan compile`; la comparación no cambia (salida idéntica y,
  en GIF/WebP, los cuadros que escribe el validador). Resultado: 12 pruebas, todas idénticas.
- **`native/bare/probar.sh` sin `zett`:** `build_llvm` se rehace con `titanc3` (el compilador del bootstrap)
  y el lado anfitrión usa la CLI `titan run`. Comprobado: `build_llvm` reconstruido sin Rust, 4/4 en los
  primeros casos (incluidos `uart` y `no_os_apis`, que se comparan con sus `.esperado`) y 14/15 en una
  muestra del corpus sin SO. El 15.º es `email_validation` y la causa no es el compilador: dentro de
  `std::email::send_simple` se genera el límite MIME con `std::random` **antes** de validar las
  direcciones, así que sin SO la primera falla es el ENOSYS de la entropía (`no_os_apis` ya lo prueba a
  propósito). Queda excluida de la muestra automática con ese motivo en el guion, y como mejorar pendiente
  (sin tocar) que la validación vaya antes que la entropía.
- **`native/yaml/fuzz.py` sin `zett`:** compara con la VM del port como los demás fuzzers; 400 casos, 0
  diferencias. Y `regex/umbral.py` (el más pesado) con el binario correcto (`nat_hir`): 46 bases, 138
  comprobaciones pegadas al límite de 10 MiB, 0 diferencias.
- **`native/verify_x64.sh` sin `zett`:** comprueba el codificador x86-64 contra `objdump` (1.445 formas de
  instrucción) y ahora ejecuta el programa de prueba con la CLI del port en vez de con la VM de Rust:
  `x64: 1445 instrucciones, todas idénticas a objdump`. `x64_test.titan` lee sus rutas de salida de los
  dos últimos argumentos (antes las leía en `args[3]`/`args[4]`, posiciones del argv crudo de la VM de
  Rust; con el port `args[0]` es el propio ejecutable).
- **Limitación encontrada, sin corregir:** `titan run`/`titan exec` cortan la salida del programa a 4 MiB
  («captured process output bytes exceeds limit 4194304»), porque la recogen con
  `std::process::run_timeout`; la VM de Rust ejecutaba dentro del proceso y no tenía ese tope. Arreglarlo
  cambia el orden de `stdout`/`stderr` de `titan run` (el lanzador dejaría de capturar), así que queda
  pendiente de decisión.
- **`titan exec ARTEFACTO.tbc [args…]`:** lo que sigue al artefacto va al programa, como en `titan run`
  (antes se ignoraba). Es lo que faltaba para que el diferencial del corpus pudiera usar la VM del port en
  los casos que reciben argumentos (directorios de salida de las pruebas de imagen, por ejemplo).
- **`selfhost/native/verify_native.sh` sin `zett`:** el diferencial grande (todo `tests/native`) exigía la
  VM de Rust y sin ella salía con código 2. Ahora `VM=port` (por omisión) compara el nativo contra la VM de
  bytecode del port (`titan build` + `titan exec`) y `VM=zett` mantiene la comparación histórica, que se
  elige sola si hay un `zett` de Rust de verdad en el PATH. El lado nativo usa `titan compile` (o
  `COMPILER=` como antes). **Corpus completo** (los 221 programas de `tests/native/` que no necesitan
  servicios externos, red, pantalla ni audio, en dos tandas de 83 más la muestra de 55): 221 idénticos, 0
  distintos, 0 no admitidos, 0 timeouts. Los casos con argumentos, archivos y variables de entorno (imagen y
  KV): 4 idénticos. El CI ejecuta ahora una lista corta de 13 programas en cada push.
- **`selfhost/native/verify_json.sh` sin `zett`:** el guion que compara `std::json::parse` sobre los 97 casos
  de `tests/native/json_casos` (errores incluidos, con línea y columna) comparaba antes contra la VM de Rust;
  ahora compara la sonda nativa contra la sonda compilada a bytecode y ejecutada por la VM del port: 97
  idénticos. La sonda (`json_casos/sonda.titan`) recibe la ruta del caso como último argumento, que
  `titan exec` ya le pasa al programa.

- **Cargador (arreglo importante):** `titan check`, `run`, `test` y `dap` se caían con un proyecto recién
  creado: el cargador canonicalizaba `<raíz>/tests` sin comprobar antes que existiera y `titan new` no crea
  esa carpeta (`RUNTIME ERROR: native function 'std::path::canonical' failed: No such file or directory`).
  Ahora se mira con `is_dir` primero, y el caso quedó en `selfhost/tests/test_runner/probar.sh`, que sí corre
  en el CI.
- **CLI (arreglo):** `titan new <nombre> --path DIR` aceptaba `--path` y lo ignoraba (el proyecto se creaba
  en el directorio actual, sin avisar). Ahora crea el proyecto en `DIR/<nombre>`, y `--path` sin valor es un
  error.
- **Prueba del LSP:** esperaba 823 nativas y la tabla tiene 812; ahora lee `selfhost/natives.titan` y
  comprueba que el completado ofrece todas: 110 comprobaciones, 0 fallos (antes 109 con una en rojo).

- **ARM de 32 bits (nuevo destino):** `titan compile PROGRAMA.titan -o salida --target armv7` produce un
  ELF32 estático para ARMv7 (clang de zig con `arm-linux-none`, o clang + lld) sin libc, y
  `selfhost/native/arm32/correr.py` lo ejecuta con un procesador ARMv7 real (el motor de unicorn) y las
  llamadas al sistema servidas desde Python: se puede compilar y **probar** ARM de 32 bits desde x86-64 sin
  ningún dispositivo. `titan.titan`, `cli_util.titan` (`cl_arch_from` reconoce el ELF de 32 bits, `e_machine`
  40) y `llvm_build.titan` llevan el destino nuevo; `sys_arm32.titan` traduce las llamadas al sistema de
  x86-64 a las de ARM (EABI) y `std_process`/`std_procfs`/`std_term`/`std_fs_extra` usan `rt_psize`/`rt_pget`/
  `rt_pset` para no suponer punteros de 8 bytes. Guion de pruebas:
  `bash selfhost/tests/arm32_diff.sh` (compila cada programa para las dos arquitecturas, lo ejecuta y compara
  stdout, stderr y código de salida; códigos 0-255, `LENTO` para lo que no cabe en el tiempo —900 s, 1800 para
  los que llevan al lado un fichero `.lento`, como `archive_zip64`— y fallo para lo que mata una señal). La
  muestra amplia deja fuera `tareas_estres` a propósito: levanta 256 tareas y cada una pide 32 MB de pila
  (8 GB), que no caben en los 3 GB de un proceso de 32 bits; el resto de las pruebas de tareas sí entran.
- **ARM32 (arreglo importante):** `std::raw::fiber_switch` pasaba la pila nueva en un registro equivocado (en
  ARM 32 bits los dos `i64` van en `r0:r1` y `r2:r3`, no en `r0` y `r1`), así que `mov sp, r1` dejaba la pila en
  0 y toda tarea moría con `Invalid memory read` dentro de `lv_fiber_switch`: `tareas_basico`, `canales`,
  `estres`, `select` y los `error_tarea_*` terminaban en 139 o 1 en vez de la salida de x86-64. Con el
  registro correcto (y guardando `d8-d15`, que la ABI de coma flotante dura usa) coinciden todos.
- **ARM32 (arreglo importante):** `newfstatat` se traducía a `statx` con los dos últimos argumentos cambiados
  de sitio (el cuarto de x86-64 son las banderas y el tercero el búfer), así que `std::fs::exists` y
  `std::fs::is_file` escribían en la dirección 0x10 y el programa moría; además `std::tokenize::load` daba
  «No such file or directory» donde toca «Is a directory» o «not UTF-8». Corregido el orden de los
  argumentos.
- **ARM32 (arreglo importante):** el ejecutor solo repartía memoria en los primeros 2 GiB y devolvía
  `-ENOMEM` aunque el programa hubiera soltado memoria antes (`compress_zstd_enc` imprimía «out of memory» en
  cuanto el nivel 22 pedía un búfer de 1 GiB). Ahora el espacio de direcciones es el de un ARM de 32 bits de
  verdad (3 GiB) y cada reserva va al primer hueco libre, que es lo que hace el núcleo.
- **Ejecutor ARM32:** avisa y termina en 139 cuando el procesador se para sin que el programa haya acabado
  (antes parecía un final correcto), imprime al morir los trece registros, la instrucción y la dirección
  calculada, y no se inventa resultados: cada llamada al sistema que no implementa devuelve `-ENOSYS` con un
  aviso por stderr, como qemu-arm.
- **Tabla de llamadas ARM32 comprobada contra el núcleo:** `selfhost/native/arm32/verificar_tabla.py` compara
  los números, las banderas de `open` y las llamadas usadas directamente contra
  `arch/arm/tools/syscall.tbl`, `arch/x86/entry/syscalls/syscall_64.tbl` y `arch/arm/include/uapi/asm/fcntl.h`
  de Linux v6.6, y falla si algo no cuadra.
- **ARM32 (arreglo):** `rmdir` no estaba traducido (en ARM de 32 bits es 40, en x86-64 84), así que
  `std::fs::remove_dir` devolvía `-ENOSYS` y `tokenize_std` moría con «native function 'std::fs::remove_dir'
  failed: Function not implemented (os error 38)». Auditados los 75 números de llamada que usa el runtime:
  solo quedaban sin traducir ese y `rt_sigaction` (13), que es `-ENOSYS` a propósito.

- **WASM (arreglo importante):** los rangos (`start..end` / `start..=end`) no se bajaban a
  WebAssembly, así que `for i in 0..n` —el bucle más común de cualquier programa— no compilaba a
  este destino. Ya se materializan como la colección de enteros del runtime nativo: fin exclusivo
  salvo en `..=`, vacía si el inicio no es menor, y error irrecuperable por encima de un millón de
  elementos. Verificado ejecutando el `.wasm` en Node contra el mismo programa por la VM:
  `3 4 0 3 4 0 0 6 -3 -2 2 45 55`, idéntico; un millón exacto de elementos, idéntico (`1000000`);
  `0..1000001` y un fin máximo con `..=` fallan también en WASM (trampa de WebAssembly, sin
  mensaje, como el resto de errores irrecuperables de este backend) en vez de dar un resultado
  falso.
- **WASM (arreglo importante):** las funciones como valor no existían en este destino: `map(nums, |x| x * 2)`
  se rechazaba con `unsupported WebAssembly operation: MakeClosure { function: 1, captures: [0] }` y el
  ejemplo oficial `examples/qol_higher_order.titan` no compilaba. Ya funcionan los cierres (las capturas se
  copian por valor al objeto cierre), la llamada indirecta y las siete operaciones de colección (`map`,
  `filter`, `fold`, `sort_by`, `find`, `any`, `all`), en la forma de método y en la de función libre, con la
  misma semántica que el runtime nativo: `sort_by` es estable, saca el primer mínimo y no toca el array
  original; el predicado tiene que devolver 0 o 1 y la aridad del cierre se comprueba antes de llamarlo.
  Verificado ejecutando el `.wasm` en Node contra la VM: 16 de 16 programas iguales,
  `selfhost/tests/wasm_diff/orden_superior.titan` → `308124523` idéntico en las dos partes, y el corpus
  `selfhost/tests/wasm_diff/run.sh` entero en `TODO BIEN` (10 programas iguales, 1 rechazo correcto, 2
  módulos del navegador válidos, y el `host.js` real sobre el DOM de Node con el evento `click` ejecutado).
- **Pruebas WASM:** `run.sh` ya no exige `zett` (el compilador de Rust retirado): cuando no está compara el
  resultado del `.wasm` contra `titan run` en vez de comparar bytes. `err_range.titan` pasa a `ranges.titan`
  (los rangos dejaron de ser un rechazo) y se añade `orden_superior.titan` como regresión de los cierres.
- **Documentación WASM:** SPEC §16.1/§16.2 sincronizadas con lo que el backend hace de verdad. Se añaden los
  cierres y las siete operaciones, y se corrigen dos promesas que eran falsas: los floats (`PushFloat` no
  existe en este backend, así que `3.14` se rechaza y la aritmética de coma flotante es inalcanzable) y
  `print` de un valor que no sea texto (el host decodifica siempre como cadena: un número imprime una línea
  vacía y un negativo termina en `RangeError: invalid TITAN string handle`).
- **CI (arreglo importante):** el paso «Cobertura de la biblioteca estándar» estaba escrito como
  `cobertura.sh -v | tail -3`, así que el código de salida del paso era el de `tail` y **salía en
  verde aunque el guion fallara** — y fallaba siempre, porque exigía el `zett` de Rust, que ya no
  está en el repositorio. Ahora no hay pipe, el paso usa `set -euo pipefail` y exige cobertura
  completa de verdad. Probado en los tres casos: 812/812 → verde; 811/812 → rojo y lista lo que
  falta; guion muerto → rojo.
- **`cobertura.sh`:** revisa el runtime con la CLI nativa `selfhost/titan` en vez del `zett` de
  Rust (se puede elegir con `TITAN=`; `ZETT=` sigue aceptándose). Vuelve a medir lo que dice el
  README: `TOTAL: 812 / 812`.
- **`revisar_runtime.titan`:** deducía la ruta del runtime de `ar_program()`, que en un ejecutable
  nativo es el binario temporal de `titan run` — buscaba `/tmp/native/runtime.titan` y salía con
  código 1, así que la herramienta no servía sin la VM. Ahora acepta la ruta como argumento y, sin
  argumento, la busca subiendo desde la carpeta actual.
- **`Dockerfile` (Moon):** compilaba en cada arranque del contenedor (`CMD titan run …`), 1 min 42 s
  en frío porque la caché del runtime no viaja en la imagen, con un `HEALTHCHECK` de ~2 min de
  margen: el servicio podía marcarse como no saludable y reiniciarse. Ahora se comprueba **y** se
  compila durante el build (`titan compile … -o /app/moon`) y el contenedor arranca el ejecutable,
  que es autónomo (no necesita `native/` al lado).
- **Errores:** los destinos de asignación tienen diagnósticos propios en vez del genérico
  «assignment target must be a mutable local variable…», que no nombraba lo que estabas tocando:
  `self.campo` (explica que los métodos reciben `self` por valor y que escribir `mut self` no lo
  convierte en un destino), `campo` e `índice`. Pruebas: `selfhost/tests/errores/probar.sh`.
- **Proyectos:** `tests/` es raíz de imports cuando existe, y al resolver un import se prueba la
  raíz más específica que contiene al archivo y después la de fuentes. Una prueba puede importar a
  la vez los módulos de `src/` y sus auxiliares hermanos; las dependencias siguen necesitando su
  alias y ningún import puede salir del proyecto. Sin regresión: `pkg/registro/estatico.sh` 12/12.
- **`titan test`:** un módulo auxiliar bajo `tests/` (sin `fn main`) ya no cuenta como prueba
  fallida: se omite (`skipped (no entry point 'main'; auxiliary module)`), el resumen lo refleja y
  el código de salida solo es 1 si hay fallos reales. Prueba nueva:
  `selfhost/tests/test_runner/probar.sh` (también en la CI).
- **Documentación:** `SPEC.md` decía que los genéricos definidos por el usuario «no están en la
  gramática» y que los alias de tipo función no se aceptan; ambas cosas existen desde 1.3.0 y ahora
  están escritas como son, con los diagnósticos reales (verificados uno por uno). También: §18
  corregido, `README.md` ya no cita la carpeta `docs/historico/` (no existe), arreglado el único
  enlace roto de los 118 relativos, `DEBUGGER.md` documenta que `print` no admite argumentos y que
  los locales salen por índice, `PROJECTS.md` explica `titan test`, y el sitio se regeneró (idéntico
  byte a byte a `python3 site-src/generar.py claro`).

## 1.3.0 — 2026-10-10

- **Lenguaje (Genéricos `<T>`):** soporte completo para genéricos definidos por el usuario en structs (`struct Par<A, B>`),
  enums (`enum Quizas<T>`), alias de tipo (`type Lista<T> = [T]`), funciones (`fn id<T>(x: T) -> T`), bloques `impl<T>`,
  inferencia automática de tipos por argumentos y sintaxis turbofish (`::<T>`). Pruebas: `selfhost/tests/genericos/probar.sh`
  y `examples/genericos.titan`.
- **Semilla actualizada (`selfhost/semilla/`):** actualizada al nuevo punto fijo `titanc3` con soporte nativo de genéricos `<T>`.
- **Sitio web y documentación:** sección de descargas habilitada para ambas arquitecturas (`Linux x86-64` y `Linux ARM64 / Termux`)
  y actualización integral de `CONTRIBUTING.md`, `GUIA_RAPIDA.md`, `TITAN_SYNTAX.md` y `SPEC.md`.

## 1.2.2 — 2026-10-10

- **Errores:** las posiciones de los errores dentro de `main` ya no caen en `1:1` (citaban el inicio
  de la función): todos citan la línea real (fallita 4).
- **Errores:** los errores de declaración (tipo desconocido en una firma, función duplicada…) citan
  el archivo donde están escritos, no el de la última función del programa (fallita 5). Ejemplo:
  `selfhost/tests/codegen/decl_wrong_file/` ahora dice `dup.titan:5:1`, que es la verdad.
- **Errores:** `titan check`/`run` (y `zett`, que es un enlace a la CLI) imprimen cada error UNA
  sola vez; antes lo imprimían dos (fallita 6). Pruebas: `selfhost/tests/errores/`.
- El oráculo congelado `zett` (Rust) conserva estos tres defectos: son divergencias deliberadas a
  favor de la verdad; la paridad diferencial se mantiene para lo demás.

## 1.2.1 — 2026-10-10

- **Teléfonos (Termux de 32 bits):** `titan` detectaba mal la arquitectura y generaba un binario de PC
  (`ENOEXEC: std::process::run_timeout`) en teléfonos como el Redmi 9C, donde `uname -m` dice `armv8l`
  pero el binario aarch64 sí corre. Ahora el compilador detecta la arquitectura desde su propio ELF
  (y si no, de `uname`, aceptando `armv8l`/`armv7l`/`armv6l`), con la decisión pura en
  `cli_util::cl_arch_from`. El instalador de Termux ya no rechaza a ciegas esas máquinas: comprueba de
  verdad si el binario arranca. Pruebas: `selfhost/prueba_arreglos.titan`.
- **Lenguaje:** el valor del cuerpo de un `for`/`while`/`loop` se tipa en posición de sentencia (se
  descarta): un `if` con ramas de tipos distintos como última expresión ya no da "type mismatch", y una
  asignación al final de una rama de `if` en esas posiciones vale `()` (antes: "expected Nil, found
  Array"). En posición de valor nada cambia: las ramas siguen teniendo que tener el mismo tipo y
  `let y = (x = 5)` sigue valiendo el valor asignado. Pruebas: `selfhost/prueba_arreglos.titan` y
  `selfhost/tests/arreglos/`.
- **Lenguaje:** la interpolación de textos acepta cualquier expresión (`"{a / 7}"`, `"{v[0]}"`, `"{p.x}"`,
  `"{f(a + 1)}"`, `"{if c { 1 } else { 0 }}"`). Las llaves que no son una expresión (JSON, CSS, `{2,3}`, `${VAR}`)
  siguen siendo texto, y las llaves deben pegarse a la expresión (`{ a }` o un bloque de código dentro del texto no se
  tocan). Comparado con el compilador anterior sobre una muestra de 131 programas (incluidos el propio compilador y Moon):
  mismo bytecode; no se comparó el repositorio entero. Documentado en `docs/SPEC.md` (sección 9) y
  `docs/TITAN_SYNTAX.md`; prueba en `selfhost/tests/lenguaje/interpolacion.titan`.
- **Zett:** el registro por defecto era `https://registry.titan-lang.org`, que no existe. Ahora es un registro de ficheros
  dentro del repositorio (`registro/`, servido por GitHub; el índice admite rutas relativas). Se añade versiones con
  `selfhost/registro_agregar.titan`. Pruebas: `selfhost/tests/pkg/registro/estatico.sh` (servidor HTTPS local) y un paso
  del CI que lee `registro/` de verdad desde GitHub. Primer paquete: `hola-zett` (ejemplo). Hasta que `registro/` llegue a
  `main`, la dirección por defecto no responde.

## v1.2.0 (2026-10) — Zett, el gestor de paquetes; arreglo del arranque por el PATH

- **Zett:** `zett` es ahora el gestor de paquetes de Titan (`add`, `fetch`/`install`, `update`, `keygen`, `pack`, `publish`,
  `version`). Es el mismo ejecutable que `titan`, invocado con el nombre `zett`: el paquete trae el enlace `zett → titan` y
  `instalar-termux.sh` lo deja en el `PATH`. Documentación: `docs/ZETT.md`. Los comandos siguen disponibles como `titan add`, etc.
- **Corregido:** `titan` buscaba su carpeta `native/` a partir de `argv[0]`; si se invocaba solo por el nombre (`titan run x.titan`
  con el ejecutable en el `PATH`, como deja el instalador de Termux) fallaba con `No such file or directory`. Ahora usa
  `/proc/self/exe`, que resuelve también los enlaces simbólicos.

## v1.1.0 (2026-10) — compilador, runtime y biblioteca estándar en Titan; Linux x86-64 y ARM64

- El compilador, el runtime nativo y la biblioteca estándar (812 funciones `std::*` en 73 espacios de nombres) están escritos en
  Titan. El compilador se compila a sí mismo con punto fijo verificado (etapa 1 = 2 = 3, byte a byte) a partir de una semilla
  (`selfhost/semilla/`). El código Rust se borró del repositorio (sigue en el historial, etiqueta `ultimo-con-rust`).
- `titan run`/`compile` generan código nativo (x86-64 directo, o LLVM para x86-64 y ARM64); ya no hay VM al ejecutar.
- Linux ARM64 (Termux): `titan compile --target aarch64`; el ejecutable `titan` ARM64 se prueba en un ARM64 real en CI
  (95 programas con salida idéntica a la del backend x86-64). Paquetes `titan-v1.1.0-linux-{x86_64,aarch64}.tar.gz`
  (`selfhost/empaquetar.sh`), instalador `selfhost/instalar-termux.sh`.
- Backend LLVM: tareas y canales (fibras con cambio de pila en ensamblador x86-64/ARM64) y `map/filter/fold/find/any/all` como llamadas.
- Corregido: el estado de `std::server` y de `std::window` (Wayland) estaba en globales que en ARM64 corrompía `ppoll` o que
  compartía con las tareas.
- Eliminado: `std::audio::cloud_*` (dependía de bibliotecas de Rust), `--sandbox`, `spawn_quota`.
- macOS y Windows: sin paquete por ahora.


---

> **Historial de la etapa anterior (prototipo en Rust):** está en [CHANGELOG-archivado.md](CHANGELOG-archivado.md), con la nota de contexto al principio.
