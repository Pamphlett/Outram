#!/bin/bash
# Headless Outram demo: roscore + the unmodified global_localization node (no RViz),
# then docker/evaluate.py summarises the per-frame errors the node prints.
set -eo pipefail
# shellcheck disable=SC1091
source /catkin_ws/devel/setup.bash

PKG=/catkin_ws/src/outram
FRAMES=${FRAMES:-200}
BEGIN=${BEGIN:-0}
PASS_RATE=${PASS_RATE:-90}
OUT=${OUTRAM_OUT:-$(mktemp -d)}
mkdir -p "$OUT"

for f in bin_filelist.txt label_filelist.txt pose.txt GlobalFullMapSpar.pcd semantic_cluster_map/cluster_map.pcd; do
  if [ ! -e "/data/$f" ]; then
    echo "[demo] missing /data/$f: mount the authors' test data with -v <data>:/data:ro"
    echo "[demo] RESULT: FAIL (no data)"
    exit 1
  fi
done

roscore -p 11311 > "$OUT/roscore.log" 2>&1 &
ROSCORE_PID=$!
trap 'kill $ROSCORE_PID 2>/dev/null; wait $ROSCORE_PID 2>/dev/null || true' EXIT
for _ in $(seq 1 30); do rosparam list > /dev/null 2>&1 && break; sleep 1; done

rosparam load "$PKG/config/global_localization.yaml"
rosparam load "$PKG/docker/headless_params.yaml"
rosparam set /begin_index "$BEGIN"
if [ "$FRAMES" -gt 0 ]; then
  # step_stop=true limits the run to eva_frame_num frames; getchar() reads EOF from /dev/null.
  rosparam set /step_stop true
  rosparam set /eva_frame_num "$FRAMES"
else
  rosparam set /step_stop false
fi

echo "[demo] Outram global localization: begin=$BEGIN frames=$FRAMES (0 = all), output in $OUT"
START=$SECONDS
"/catkin_ws/devel/lib/outram/global_localization" < /dev/null 2>&1 \
  | python3 "$PKG/docker/stamp.py" | tee "$OUT/global_localization.log"

python3 "$PKG/docker/evaluate.py" "$OUT/global_localization.log" \
  --pass-rate "$PASS_RATE" --wall "$((SECONDS - START))"
