#!/usr/bin/env bash
# Upload one addon to CurseForge.  Usage: tools/publish.sh <AddonFolder> <version> <projectID>
# The changelog is that version's section of the addon's CHANGELOG.md.
# The API token is read from $CF_TOKEN or ~/.cf/token_optix, never from the repo.
set -euo pipefail
A=$1 V=$2 ID=$3
T=${CF_TOKEN:-$(cat ~/.cf/token_optix)}
cd "$(dirname "$0")/.."
Z=/tmp/$A-$V.zip
rm -f "$Z"
zip -qr "$Z" "$A" -x "$A/_preview*" "$A/tools/*"
LOG=$(awk '/^## \[/{n++} n==1' "$A/CHANGELOG.md")
NAME=$(sed -n 's/^## Title: //p' "$A"/*.toc | sed 's/|c[0-9a-fA-F]\{8\}//g; s/|r//g')
META=$(python3 -c 'import json,sys; print(json.dumps({"changelog":sys.argv[1],"changelogType":"markdown","displayName":f"{sys.argv[2]} {sys.argv[3]}","gameVersions":[17053],"releaseType":"release"}))' "$LOG" "$NAME" "$V")
curl -s -H "X-Api-Token: $T" --form-string "metadata=$META" -F "file=@$Z" "https://wow.curseforge.com/api/projects/$ID/upload-file"
echo
