#!/usr/bin/env bash
# Ejecuta el test E2E contra el Supabase local.
#
#   scripts/e2e/run.sh                 # escritorio Linux (lo que corre el CI)
#   E2E_DEVICE=emulator-5554 \
#   E2E_API_HOST=10.0.2.2 scripts/e2e/run.sh   # emulador de Android
#
# Con E2E_SHOTS_DIR=/ruta guarda una captura por paso (solo escritorio).
set -euo pipefail
cd "$(dirname "$0")/../.."

DEVICE=${E2E_DEVICE:-linux}
scripts/e2e/seed.sh

if [ "$DEVICE" = linux ]; then
  # La carpeta linux/ no se versiona: se genera solo para estas pruebas.
  # Se crea en una carpeta temporal y se copia solo linux/, para no tocar
  # .metadata ni otros archivos del repo.
  if [ ! -d linux ]; then
    tmp=$(mktemp -d)
    flutter create --platforms=linux --org pe.sanjuanmacias --project-name acolitos_app "$tmp/app" >/dev/null
    cp -r "$tmp/app/linux" linux
    rm -rf "$tmp"
  fi
  # Ventana del tamaño de un teléfono (412×892 dp).
  sed -i 's/gtk_window_set_default_size(window, [0-9]*, [0-9]*)/gtk_window_set_default_size(window, 412, 892)/' \
    linux/runner/my_application.cc
fi

cmd=(flutter test integration_test/app_e2e_test.dart -d "$DEVICE" --dart-define-from-file=env/e2e.json)
if [ "$DEVICE" = linux ] && [ -z "${DISPLAY:-}" ]; then
  LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s '-screen 0 1024x1000x24' "${cmd[@]}"
else
  "${cmd[@]}"
fi
