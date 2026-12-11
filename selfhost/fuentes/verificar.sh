#!/bin/bash
# Verifica los .crate vendidos en selfhost/fuentes/.
#
#   bash selfhost/fuentes/verificar.sh            # contra crates.io (necesita red)
#   bash selfhost/fuentes/verificar.sh --local    # solo local, sin red
#   bash selfhost/fuentes/verificar.sh --actualizar  # regenera SHA256SUMS.txt desde los .crate vendidos
#
# lista.txt lista nombre y versión de cada biblioteca que el runtime en Titan reproduce;
# el archivo vendido tiene que coincidir byte a byte con el que publica crates.io, y
# SHA256SUMS.txt congela esa coincidencia. Con --local se comprueba que nadie tocó los
# archivos vendidos; sin --local se vuelve a descargar cada uno de crates.io, que es la
# comprobación de verdad (y la que hace la CI).
set -eu
AQUI="$(cd "$(dirname "$0")" && pwd)"
cd "$AQUI"

SUMAS=SHA256SUMS.txt
case "${1:-}" in
  --actualizar)
    sha256sum *.crate > "$SUMAS"
    echo "SHA256SUMS.txt regenerado: $(wc -l < "$SUMAS") archivos"
    exit 0 ;;
  --local) modo=local ;;
  "") modo=red ;;
  *) echo "uso: verificar.sh [--local|--actualizar]" >&2; exit 2 ;;
esac

falta=0
while read -r nombre version; do
  case "$nombre" in ''|\#*) continue ;; esac
  archivo="$nombre-$version.crate"
  want="$(awk -v f="$archivo" '$2 == f { print $1 }' "$SUMAS")"
  if [ -z "$want" ]; then
    echo "FALTA: $archivo no está en $SUMAS (usa --actualizar si lo acabas de vender)" >&2
    falta=1
    continue
  fi
  if [ "$modo" = local ]; then
    got="$(sha256sum "$archivo" | cut -d' ' -f1)"
  else
    tmp="$(mktemp)"
    url="https://crates.io/api/v1/crates/$nombre/$version/download"
    if ! curl -fsSL --retry 3 -o "$tmp" "$url"; then
      echo "FALLO de descarga: $url" >&2
      rm -f "$tmp"
      falta=1
      continue
    fi
    got="$(sha256sum "$tmp" | cut -d' ' -f1)"
    rm -f "$tmp"
  fi
  if [ "$want" = "$got" ]; then
    echo "ok   $archivo"
  else
    echo "DISTINTO: $archivo ($got != $want)" >&2
    falta=1
  fi
done < lista.txt

if [ "$falta" != 0 ]; then
  echo "verificar.sh: hay diferencias o faltas (ver arriba)" >&2
  exit 1
fi
echo "verificar.sh: $(grep -vc '^#' lista.txt) crates verificados ($modo)"
