# verificar-mac

Script para comprobar un MacBook de segunda mano **en persona, antes de pagarlo**. Se ejecuta en el propio portátil y solo lee información del sistema (no modifica nada).

## Qué comprueba

| Grupo | Comprobación | Resultado |
|---|---|---|
| Identidad | Número de serie, chip y memoria | ✘ FALLO si no coinciden |
| | Referencia (p. ej. `MXXX3Y/A`) | ! REVISAR si no coincide |
| | Que sea un MacBook | ✘ FALLO si no |
| Bloqueos | Bloqueo de activación (Activation Lock) | ✘ FALLO si está activado |
| | Registro MDM / Apple Business Manager | ✘ FALLO si está registrado |
| Batería | Ciclos ≤ `EXP_MAX_CYCLES` (por defecto 5) | ! REVISAR / ✘ FALLO si los supera |
| | Capacidad máxima ≥ `EXP_MIN_CAPACITY` % (por defecto 98) | ! REVISAR / ✘ FALLO si es menor |

Al final muestra un veredicto: **✘ NO PAGAR**, **! revisar** o **✔ todo correcto**. El código de salida es el número de fallos.

No comprueba pantalla, teclado, puertos, carga ni estado físico: eso hay que revisarlo a mano.

## Requisitos

macOS 15 o posterior. Funciona con macOS en cualquier idioma.

## Dependencias

No hay que instalar nada en macOS 15 o posterior: todos los comandos vienen con el sistema.

| Comando | Para qué lo usa | ¿Incluido en macOS? |
|---|---|---|
| `bash` | Ejecutar el script (compatible con la 3.2 de macOS) | ✅ Siempre |
| `jq` | Leer en JSON los datos de `system_profiler` | ✅ Desde macOS 15 (`/usr/bin/jq`) |
| `system_profiler` | Hardware (serie, chip, memoria, referencia, bloqueo de activación) y batería | ✅ Siempre |
| `ioreg` | Ciclos de batería si `system_profiler` no los da | ✅ Siempre |
| `profiles` | Registro MDM / Apple Business Manager | ✅ Siempre |
| `diskutil` | Tamaño del disco | ✅ Siempre |
| `awk`, `sed`, `tr`, `grep`, `date`, `printf` | Procesar texto | ✅ Siempre |

En macOS 14 o anterior falta `jq`; instálalo con:

```bash
brew install jq
```

Si `jq` no está disponible, el script lo avisa al empezar y termina sin hacer ninguna comprobación (código de salida 69).

## Uso

Con un fichero de valores (ver `valores.env.example`):

```bash
bash verificar-mac.sh -f valores.env
```

O pasando los valores como parámetros:

```bash
bash verificar-mac.sh <NUMERO_DE_SERIE> <REFERENCIA> "<CHIP>" "<MEMORIA>"
# Ejemplo (valores inventados):
bash verificar-mac.sh C02ABC123D MXXX3Y/A "Apple M4 Pro" "48 GB"
```

El fichero de valores se lee como texto (solo las claves conocidas); no se ejecuta.

## Cómo llevarlo al portátil

1. Guarda `verificar-mac.sh` (y tu fichero de valores) en el iPhone, en la app **Archivos**.
2. En el MacBook, termina la configuración inicial con una **cuenta local, sin Apple Account**.
3. Activa **Control Center → AirDrop → Everyone for 10 Minutes** y envía los ficheros desde el iPhone. Llegan a `~/Downloads`.
4. Abre **Terminal** (⌘ Espacio → "Terminal") y ejecuta:
   ```bash
   bash ~/Downloads/verificar-mac.sh -f ~/Downloads/valores.env
   ```

Un móvil Android no sirve para pasarlo: macOS no lo monta como disco.

Si al final no compras el portátil: **System Settings → General → Transfer or Reset → Erase All Content and Settings** antes de devolverlo.
