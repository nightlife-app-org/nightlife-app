#!/usr/bin/env bash
# Builds the browser demo: the full app with sample data and no server.
#   tool/build_web_demo.sh            -> build/web
# The output is a static folder that any static host can serve from any
# path (relative base href, no CDN, no service worker).
set -euo pipefail
cd "$(dirname "$0")/.."

flutter build web --release \
  --no-web-resources-cdn \
  --no-wasm-dry-run \
  --dart-define=DEMO_MODE=true \
  --dart-define=APP_ENV=demo

out=build/web
# Debug symbols, source maps and renderers the JS build never loads.
find "$out" \( -name '*.symbols' -o -name '*.map' \) -delete
rm -f "$out"/canvaskit/skwasm* "$out"/canvaskit/wimp* "$out"/flutter_service_worker.js
rm -rf "$out"/canvaskit/webparagraph
# Serve from any sub-path.
sed -i.bak 's|<base href="/">|<base href="./">|' "$out/index.html" && rm "$out/index.html.bak"
# No service worker: the demo should always load the latest build.
perl -0pi -e 's/serviceWorkerSettings:\s*\{[^}]*\}\s*,?//s' "$out/flutter_bootstrap.js"
echo "Built $out ($(du -sh "$out" | cut -f1))"
