#!/bin/bash
# Applique les correctifs LibrA sur un arbre LineageOS 24.0 synchronisé.
# Usage : bash scripts/apply-patches.sh /chemin/vers/lineage
set -e
SRC=${1:?Usage: $0 /chemin/vers/lineage}
PATCHES=$(cd "$(dirname "$0")/../patches" && pwd)
for dir in "$PATCHES"/*/; do
  name=$(basename "$dir")
  project=${name//_//}
  # quelques dossiers contiennent un « _ » dans leur vrai nom
  case "$name" in
    device_samsung_mt6768-common) project=device/samsung/mt6768-common ;;
    vendor_samsung_mt6768-common) project=vendor/samsung/mt6768-common ;;
    frameworks_opt_telephony) project=frameworks/opt/telephony ;;
    packages_modules_Connectivity) project=packages/modules/Connectivity ;;
    hardware_lineage_interfaces) project=hardware/lineage/interfaces ;;
  esac
  echo ">> $project"
  git -C "$SRC/$project" checkout -q -B libra
  git -C "$SRC/$project" am -q --3way "$dir"*.patch
done
echo "Tous les correctifs sont appliqués."
