#!/usr/bin/env bash
set -euo pipefail

# Wait until IRIS in container is responsive
for _ in $(seq 1 60); do
  if iris session IRIS -U SC "quit" >/dev/null 2>&1; then
    break
  fi
  sleep 2
done

iris session IRIS -U SC <<'EOF'
set sc = $SYSTEM.OBJ.ImportDir("/home/irisowner/shelfwatch/src/ShelfWatch", "*.cls", "k", .err, 1)
do $SYSTEM.OBJ.Compile("ShelfWatch.Setup,ShelfWatch.Loader,ShelfWatch.Interop.WeatherReadingMsg,ShelfWatch.Interop.HumidityAlertProcess,ShelfWatch.Interop.WeatherPollService,ShelfWatch.Analytics.Planner,ShelfWatch.Analytics.PdfReport,ShelfWatch.API.Dispatch,ShelfWatch.Cube.InventoryShelfLifeCube,ShelfWatch.Cube.ProductRevenueCube","ck")
do ##class(ShelfWatch.Setup).Run("/home/irisowner/shelfwatch/data")
halt
EOF
