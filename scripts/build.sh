#!/bin/bash
# Compile LibrA pour le Galaxy A32 4G. Usage : bash scripts/build.sh /chemin/vers/lineage
set -e
cd "${1:?Usage: $0 /chemin/vers/lineage}"
export USE_CCACHE=1 CCACHE_EXEC=$(command -v ccache || true)
source build/envsetup.sh
breakfast a32
m bacon -j"${JOBS:-$(nproc)}"
