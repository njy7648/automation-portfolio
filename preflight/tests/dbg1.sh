#!/usr/bin/env bash
# debug helper: show why a specific line is flagged
f=/c/Users/njy76/AppData/Local/hermes/hermes-agent/node_modules/cytoscape/.github/workflows/scripts/merge_unstable_to_master.sh
echo "== lines 42,43,45 =="
sed -n '42p' "$f"
sed -n '43p' "$f"
sed -n '45p' "$f"
echo "== tool, temp check only =="
bash /c/Users/njy76/.dsh-earn/product/preflight/bin/preflight --only temp "$f" | grep -E 'fixed|summary|medium|high'
