#!/bin/bash
# Verificación de un MacBook de segunda mano antes de comprarlo (ejecutar EN el portátil).
# Solo lee información del sistema; no modifica nada.
#
# Uso:
#   bash verificar-mac.sh -f valores.env
#   bash verificar-mac.sh <NUMERO_DE_SERIE> <REFERENCIA> "<CHIP>" "<MEMORIA>"
#
# Ejemplo (valores inventados):
#   bash verificar-mac.sh C02ABC123D MXXX3Y/A "Apple M4 Pro" "48 GB"
#
# Formato de valores.env (una clave por línea; las dos últimas son opcionales):
#   EXP_SERIAL=C02ABC123D
#   EXP_MODEL_NUMBER=MXXX3Y/A
#   EXP_CHIP="Apple M4 Pro"
#   EXP_MEM="48 GB"
#   EXP_MAX_CYCLES=5        # ciclos máximos esperados (por defecto 5: equipo nuevo)
#   EXP_MIN_CAPACITY=98     # capacidad mínima de batería en % (por defecto 98)

usage() {
  cat >&2 <<EOF
Uso:
  bash $0 -f valores.env
  bash $0 <NUMERO_DE_SERIE> <REFERENCIA> "<CHIP>" "<MEMORIA>"
Ejemplo (valores inventados):
  bash $0 C02ABC123D MXXX3Y/A "Apple M4 Pro" "48 GB"
EOF
  exit 64
}

EXP_SERIAL= EXP_MODEL_NUMBER= EXP_CHIP= EXP_MEM= EXP_MAX_CYCLES= EXP_MIN_CAPACITY=

if [ "$1" = "-f" ] && [ $# -eq 2 ]; then
  [ -r "$2" ] || { echo "No se puede leer el fichero: $2" >&2; exit 66; }
  # Se leen solo las claves conocidas; el fichero no se ejecuta.
  while IFS='=' read -r key value || [ -n "$key" ]; do
    key=$(printf '%s' "$key" | tr -d '[:space:]')
    value=$(printf '%s' "$value" | sed -e 's/[[:space:]]*#.*$//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e 's/^"\(.*\)"$/\1/' -e "s/^'\(.*\)'$/\1/")
    case "$key" in
      EXP_SERIAL) EXP_SERIAL=$value ;;
      EXP_MODEL_NUMBER) EXP_MODEL_NUMBER=$value ;;
      EXP_CHIP) EXP_CHIP=$value ;;
      EXP_MEM) EXP_MEM=$value ;;
      EXP_MAX_CYCLES) EXP_MAX_CYCLES=$value ;;
      EXP_MIN_CAPACITY) EXP_MIN_CAPACITY=$value ;;
    esac
  done < "$2"
elif [ $# -eq 4 ]; then
  EXP_SERIAL=$1 EXP_MODEL_NUMBER=$2 EXP_CHIP=$3 EXP_MEM=$4
else
  usage
fi

upper() { printf '%s' "$1" | tr '[:lower:]' '[:upper:]' | tr -d '[:space:]'; }
EXP_SERIAL=$(upper "$EXP_SERIAL")
EXP_MODEL_NUMBER=$(upper "$EXP_MODEL_NUMBER")
EXP_MAX_CYCLES=${EXP_MAX_CYCLES:-5}
EXP_MIN_CAPACITY=${EXP_MIN_CAPACITY:-98}

missing=
[ -n "$EXP_SERIAL" ] || missing="$missing EXP_SERIAL"
[ -n "$EXP_MODEL_NUMBER" ] || missing="$missing EXP_MODEL_NUMBER"
[ -n "$EXP_CHIP" ] || missing="$missing EXP_CHIP"
[ -n "$EXP_MEM" ] || missing="$missing EXP_MEM"
[ -z "$missing" ] || { echo "Faltan valores:$missing" >&2; usage; }
case "$EXP_MAX_CYCLES$EXP_MIN_CAPACITY" in *[!0-9]*) echo "EXP_MAX_CYCLES y EXP_MIN_CAPACITY deben ser números enteros" >&2; exit 64 ;; esac

if [ -t 1 ]; then G=$'\e[32m'; R=$'\e[31m'; Y=$'\e[33m'; B=$'\e[1m'; N=$'\e[0m'; else G= R= Y= B= N=; fi
fails=0; warns=0
ok()   { printf "  ${G}✔ OK${N}     %-28s %s\n" "$1" "$2"; }
fail() { printf "  ${R}✘ FALLO${N}  %-28s %s\n" "$1" "$2"; fails=$((fails+1)); }
warn() { printf "  ${Y}! REVISAR${N} %-27s %s\n" "$1" "$2"; warns=$((warns+1)); }

command -v jq >/dev/null 2>&1 || { echo "Falta 'jq' (incluido en macOS 15 o posterior)." >&2; exit 69; }

hw=$(system_profiler -json SPHardwareDataType 2>/dev/null)
pw=$(system_profiler -json SPPowerDataType 2>/dev/null)
j() { printf '%s' "$1" | jq -r "$2" 2>/dev/null; }

serial=$(j "$hw" '.SPHardwareDataType[0].serial_number // empty')
chip=$(j "$hw" '.SPHardwareDataType[0].chip_type // empty')
mem=$(j "$hw" '.SPHardwareDataType[0].physical_memory // empty')
name=$(j "$hw" '.SPHardwareDataType[0].machine_name // empty')
modelnum=$(j "$hw" '.SPHardwareDataType[0].model_number // empty')
actlock=$(j "$hw" '.SPHardwareDataType[0].activation_lock_status // empty')
cycles=$(j "$pw" '[.. | .sppower_battery_cycle_count? // empty][0] // empty')
health=$(j "$pw" '[.. | .sppower_battery_health? // empty][0] // empty')
maxcap=$(j "$pw" '[.. | .sppower_battery_health_maximum_capacity? // empty][0] // empty')
[ -z "$cycles" ] && cycles=$(ioreg -r -c AppleSmartBattery 2>/dev/null | awk -F'= ' '/"CycleCount"/{print $2; exit}')
enroll=$(profiles status -type enrollment 2>&1)
disk=$(diskutil info / 2>/dev/null | awk -F': *' '/Container Total Space|Disk Size/{print $2; exit}' | sed 's/ (.*//')

echo
echo "${B}Verificación MacBook — $(date '+%d/%m/%Y %H:%M')${N}"
echo "Esperado: serie $EXP_SERIAL · referencia $EXP_MODEL_NUMBER · $EXP_CHIP · $EXP_MEM · ≤$EXP_MAX_CYCLES ciclos · ≥$EXP_MIN_CAPACITY % batería"
echo

echo "${B}Identidad${N}"
[ "$serial" = "$EXP_SERIAL" ] && ok "Número de serie" "$serial" || fail "Número de serie" "${serial:-?} (esperado $EXP_SERIAL)"
[ "$modelnum" = "$EXP_MODEL_NUMBER" ] && ok "Referencia" "$modelnum" || warn "Referencia" "${modelnum:-?} (esperado $EXP_MODEL_NUMBER)"
case "$name" in MacBook*) ok "Modelo" "$name" ;; *) fail "Modelo" "${name:-?}" ;; esac
[ "$chip" = "$EXP_CHIP" ] && ok "Chip" "$chip" || fail "Chip" "${chip:-?} (esperado $EXP_CHIP)"
[ "$mem" = "$EXP_MEM" ] && ok "Memoria" "$mem" || fail "Memoria" "${mem:-?} (esperado $EXP_MEM)"
[ -n "$disk" ] && echo "           Disco                        $disk"

echo
echo "${B}Bloqueos${N}"
case "$actlock" in
  activation_lock_disabled) ok "Bloqueo de activación" "desactivado" ;;
  activation_lock_enabled)  fail "Bloqueo de activación" "ACTIVADO (hay una Apple Account vinculada)" ;;
  *) warn "Bloqueo de activación" "${actlock:-desconocido}" ;;
esac
if printf '%s' "$enroll" | grep -q "Enrolled via DEP: No" && printf '%s' "$enroll" | grep -q "MDM enrollment: No"; then
  ok "MDM / Apple Business" "no registrado"
elif printf '%s' "$enroll" | grep -qE "Enrolled via DEP: Yes|MDM enrollment: Yes"; then
  fail "MDM / Apple Business" "REGISTRADO EN UNA EMPRESA"
else
  warn "MDM / Apple Business" "no se pudo leer: prueba 'sudo profiles status -type enrollment'"
fi

echo
echo "${B}Batería${N}"
if [ -n "$cycles" ]; then
  if [ "$cycles" -le "$EXP_MAX_CYCLES" ]; then ok "Ciclos" "$cycles"
  elif [ "$cycles" -le $((EXP_MAX_CYCLES * 2 + 10)) ]; then warn "Ciclos" "$cycles (esperado ≤$EXP_MAX_CYCLES)"
  else fail "Ciclos" "$cycles (esperado ≤$EXP_MAX_CYCLES)"; fi
else warn "Ciclos" "no se pudo leer"; fi
cap=${maxcap%\%}
if [ -n "$cap" ]; then
  if [ "$cap" -ge "$EXP_MIN_CAPACITY" ]; then ok "Capacidad máxima" "$maxcap"
  elif [ "$cap" -ge $((EXP_MIN_CAPACITY - 3)) ]; then warn "Capacidad máxima" "$maxcap (esperado ≥$EXP_MIN_CAPACITY %)"
  else fail "Capacidad máxima" "$maxcap (esperado ≥$EXP_MIN_CAPACITY %)"; fi
else warn "Capacidad máxima" "no se pudo leer (mira System Settings → Battery → Battery Health)"; fi
[ -n "$health" ] && echo "           Estado                       $health"

echo
if [ "$fails" -gt 0 ]; then
  echo "${R}${B}✘ $fails fallo(s). NO PAGAR.${N}"
elif [ "$warns" -gt 0 ]; then
  echo "${Y}${B}! Sin fallos, pero $warns punto(s) a revisar antes de pagar.${N}"
else
  echo "${G}${B}✔ Todo correcto. Sigue con la prueba física (pantalla, teclado, puertos, carga).${N}"
fi
echo
exit "$fails"
