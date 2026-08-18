#!/bin/bash
#
# fix-resolve-opencl.sh
#
# Hace permanente el fix para que DaVinci Resolve cargue correctamente
# en sistemas con GPU AMD Vega (Mesa/rusticl) donde Resolve se queda
# colgado o es "Killed" por detectar la GPU duplicada vía Clover + rusticl.
#
# Qué hace:
#   1. Deshabilita el ICD de Clover (OpenCL 1.1, insuficiente para Resolve)
#      para que solo quede expuesta la plataforma rusticl (OpenCL 3.0).
#   2. Convierte /opt/resolve/bin/resolve en un wrapper que exporta
#      RUSTICL_ENABLE=radeonsi antes de llamar al binario real, así no
#      hay que escribir la variable a mano ni desde terminal ni desde
#      el menú de aplicaciones.
#
# Uso:
#   sudo bash fix-resolve-opencl.sh
#
# Es seguro correrlo más de una vez: detecta si los pasos ya se aplicaron
# y los salta.

set -euo pipefail

CLOVER_ICD="/etc/OpenCL/vendors/mesa.icd"
CLOVER_ICD_DISABLED="/etc/OpenCL/vendors/mesa.icd.disabled"
RESOLVE_BIN="/opt/resolve/bin/resolve"
RESOLVE_REAL="/opt/resolve/bin/resolve.real"

if [[ $EUID -ne 0 ]]; then
  echo "Este script necesita privilegios de root. Corre: sudo bash $0"
  exit 1
fi

echo "== Paso 1: deshabilitar el ICD de Clover (OpenCL 1.1) =="
if [[ -f "$CLOVER_ICD" ]]; then
  mv "$CLOVER_ICD" "$CLOVER_ICD_DISABLED"
  echo "OK: $CLOVER_ICD -> $CLOVER_ICD_DISABLED"
elif [[ -f "$CLOVER_ICD_DISABLED" ]]; then
  echo "Ya estaba deshabilitado, no se hace nada."
else
  echo "AVISO: no se encontró $CLOVER_ICD ni $CLOVER_ICD_DISABLED."
  echo "Revisa manualmente el contenido de /etc/OpenCL/vendors/ con: ls /etc/OpenCL/vendors/"
fi

echo
echo "== Paso 2: crear wrapper de Resolve con RUSTICL_ENABLE=radeonsi =="

if [[ ! -f "$RESOLVE_BIN" && ! -f "$RESOLVE_REAL" ]]; then
  echo "ERROR: no se encontró $RESOLVE_BIN ni $RESOLVE_REAL."
  echo "Verifica la ruta de instalación de Resolve y ajusta RESOLVE_BIN en este script."
  exit 1
fi

if [[ -f "$RESOLVE_REAL" ]]; then
  echo "El wrapper ya parece estar instalado ($RESOLVE_REAL existe)."
else
  mv "$RESOLVE_BIN" "$RESOLVE_REAL"
  echo "OK: $RESOLVE_BIN -> $RESOLVE_REAL"
fi

cat > "$RESOLVE_BIN" << 'EOF'
#!/bin/bash
export RUSTICL_ENABLE=radeonsi
exec /opt/resolve/bin/resolve.real "$@"
EOF

chmod +x "$RESOLVE_BIN"
echo "OK: wrapper creado en $RESOLVE_BIN"

echo
echo "== Verificación =="
echo "Plataformas OpenCL visibles ahora mismo:"
RUSTICL_ENABLE=radeonsi clinfo -l || echo "(clinfo no disponible, sáltate esta verificación)"

echo
echo "Listo. Ya puedes abrir DaVinci Resolve normalmente:"
echo "  - Desde terminal: /opt/resolve/bin/resolve"
echo "  - Desde el menú de aplicaciones (ícono de Resolve)"
echo
echo "NOTA: si actualizas DaVinci Resolve a una nueva versión, el instalador"
echo "puede sobrescribir /opt/resolve/bin/resolve y perder este wrapper."
echo "Vuelve a correr este script después de cada actualización si el"
echo "problema regresa."
