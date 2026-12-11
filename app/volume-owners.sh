#!/bin/bash
# Repair ownership on persistent volumes before the Vexor services start.
#
# Volumes outlive images. If an older image created the vexor account with a
# different UID/GID, everything it wrote under /etc/vexor and /var/lib/vexor now
# belongs to whichever account holds that number today, and the services that
# run as vexor (VictoriaMetrics, VictoriaLogs, perfdata collector) cannot open
# their data. The data directories below are always vexor's, so their current
# owner tells us the old IDs; those are remapped to vexor in the vexor trees only.
# Also creates data directories a newer image expects but an old volume lacks.
# Runs every boot and does nothing when ownership is already right.
set -euo pipefail

V=$(id -u vexor)
G=$(id -g vexor)
TREES=(/etc/vexor /var/lib/vexor)
DATA=(/var/lib/vexor/state /var/lib/vexor/victorialogs /var/lib/vexor/victoriametrics)

for d in "${DATA[@]}"; do
    [ -e "$d" ] || continue
    ou=$(stat -c %u "$d")
    og=$(stat -c %g "$d")
    if [ "$ou" != 0 ] && [ "$ou" != "$V" ]; then
        echo "[vexor-volume-owners] remapping UID $ou -> vexor ($V)"
        find "${TREES[@]}" -xdev -uid "$ou" -exec chown -h "$V" {} +
    fi
    if [ "$og" != 0 ] && [ "$og" != "$G" ]; then
        echo "[vexor-volume-owners] remapping GID $og -> vexor ($G)"
        find "${TREES[@]}" -xdev -gid "$og" -exec chgrp -h "$G" {} +
    fi
done

for d in "${DATA[@]}"; do
    [ -d "$d" ] || install -d -o vexor -g vexor -m 0750 "$d"
done
