#!/usr/bin/env bash
# migrate-to-texposit — export every Overleaf project and send it to TeXposit.
set -euo pipefail

SERVER="${TEXPOSIT_SERVER_URL:-https://app.texposit.com}"
TOKEN_FILE="$HOME/.config/migrate-to-texposit/token"
OL_COOKIE_FILE="$HOME/.config/migrate-to-texposit/overleaf_session"

if [ -n "${TEXPOSIT_TOKEN:-}" ]; then
  TOKEN="$TEXPOSIT_TOKEN"
elif [ -f "$TOKEN_FILE" ]; then
  TOKEN=$(cat "$TOKEN_FILE")
else
  curl -sS -X POST "$SERVER/api/external/apps/register" \
    -H 'Content-Type: application/json' \
    -d '{"slug":"migrate-to-texposit","name":"migrate-to-texposit","description":"Bulk Overleaf import CLI"}' >/dev/null
  AUTH_URL="$SERVER/integrations/authorize?app=migrate-to-texposit&scope=read_write"
  echo "Opening TeXposit so you can approve access: $AUTH_URL"
  open "$AUTH_URL" 2>/dev/null || xdg-open "$AUTH_URL" 2>/dev/null || true
  read -rp "Paste the token shown after you approve access: " TOKEN
  mkdir -p "$(dirname "$TOKEN_FILE")"
  echo "$TOKEN" >"$TOKEN_FILE"
  chmod 600 "$TOKEN_FILE"
fi

if [ -n "${OVERLEAF_SESSION:-}" ]; then
  OL_COOKIE="$OVERLEAF_SESSION"
elif [ -f "$OL_COOKIE_FILE" ]; then
  OL_COOKIE=$(cat "$OL_COOKIE_FILE")
else
  echo "Overleaf isn't connected yet. Log in to Overleaf in your browser, open DevTools -> Application/Storage -> Cookies -> overleaf.com, and copy the 'overleaf_session2' cookie value."
  read -rp "Paste it here: " OL_COOKIE
  mkdir -p "$(dirname "$OL_COOKIE_FILE")"
  echo "$OL_COOKIE" >"$OL_COOKIE_FILE"
  chmod 600 "$OL_COOKIE_FILE"
fi
npx --yes @aloth/olcli auth --cookie "$OL_COOKIE" >/dev/null

npx --yes @aloth/olcli list --json >/tmp/migrate-to-texposit-projects.json

echo "Your Overleaf projects:"
echo "  a) All"
echo "  n) None"
jq -r 'to_entries[] | "  \(.key + 1)) \(.value.name)"' /tmp/migrate-to-texposit-projects.json
echo
read -rp "Select which to import (a, n, or comma-separated numbers like 1,3,4): " SELECTION

SELECTED_FILE=/tmp/migrate-to-texposit-selected.json
case "$SELECTION" in
  a|A|all|All)
    cp /tmp/migrate-to-texposit-projects.json "$SELECTED_FILE"
    ;;
  n|N|none|None|"")
    echo "Nothing selected."
    rm -f /tmp/migrate-to-texposit-projects.json
    exit 0
    ;;
  *)
    jq --arg sel "$SELECTION" '
      ($sel | split(",") | map(gsub("^[[:space:]]+|[[:space:]]+$";"")) | map(try tonumber catch empty)) as $indices
      | [ to_entries[] | select((.key + 1) as $n | $indices | index($n)) | .value ]
    ' /tmp/migrate-to-texposit-projects.json >"$SELECTED_FILE"
    ;;
esac

if [ "$(jq 'length' "$SELECTED_FILE")" -eq 0 ]; then
  echo "Nothing matched your selection."
  rm -f /tmp/migrate-to-texposit-projects.json "$SELECTED_FILE"
  exit 0
fi

succeeded=0
failed_names=()

while read -r project; do
  id=$(jq -r '.id' <<<"$project")
  name=$(jq -r '.name' <<<"$project")
  zip="/tmp/${id}.zip"
  comments_file="/tmp/${id}-overleaf_comments.txt"
  info_file="/tmp/${id}-overleaf_info.txt"

  echo "Importing \"$name\"..."
  # A longer per-request timeout than olcli's 10s default: Overleaf can get
  # slow to respond during a long back-to-back export run, and this is a
  # bulk job where waiting longer beats failing a project outright. A failed
  # export here shouldn't abort the whole batch, so this is checked (not left
  # to set -e) and the loop moves on to the next project instead.
  if ! npx --yes @aloth/olcli --timeout 30000 zip "$id" -o "$zip"; then
    echo "  -> failed to export from Overleaf"
    failed_names+=("$name")
    continue
  fi

  # overleaf_comments.txt
  comments_json=$(npx --yes @aloth/olcli --timeout 30000 comments list "$id" --status all --json 2>/dev/null || echo '[]')
  {
    echo "Comments imported from Overleaf project \"$name\""
    echo
    jq -r '
      if length == 0 then "No comments." else
        .[] |
        (.path + ":" + (.line|tostring) + ":" + (.column|tostring) + "  [" + (if .resolved then "resolved" else "open" end) + "]"),
        ("Selected: " + (.selectedText // "" | gsub("\\s+";" "))),
        (.messages[]? | "  " + (.user.email // .user.name // .user_id // "unknown") + ": " + .content),
        ""
      end
    ' <<<"$comments_json"
  } >"$comments_file"

  # overleaf_info.txt
  owner_line=$(jq -r '.owner | if . then ((.email // "unknown owner") + (if .firstName or .lastName then " (" + ((.firstName // "") + " " + (.lastName // "") | gsub("^\\s+|\\s+$";"")) + ")" else "" end)) else "unknown" end' <<<"$project")

  {
    echo "Info for Overleaf project \"$name\""
    echo "Overleaf project ID: $id"
    echo "Overleaf owner: $owner_line"
    echo "Last updated on Overleaf: $(jq -r '.lastUpdated // "unknown"' <<<"$project")"
    echo "Imported to TeXposit: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  } >"$info_file"

  zip -j "$zip" "$comments_file" "$info_file" >/dev/null
  rm -f "$comments_file" "$info_file"

  http_code=$(curl -sS -o /dev/null -w '%{http_code}' \
    -X POST "$SERVER/api/external/projects/import_zip" \
    -H "Authorization: Bearer $TOKEN" \
    -F "project_name=$name" \
    -F "zip_file=@$zip")
  rm -f "$zip"

  if [[ "$http_code" == 2* ]]; then
    echo "  -> $http_code"
    succeeded=$((succeeded + 1))
  else
    echo "  -> $http_code (upload failed)"
    failed_names+=("$name")
  fi
  sleep 1
done < <(jq -c '.[]' "$SELECTED_FILE")

total=$(jq 'length' "$SELECTED_FILE")
echo
echo "$succeeded/$total project(s) imported."
if [ ${#failed_names[@]} -gt 0 ]; then
  echo "Failed:"
  for failed_name in "${failed_names[@]}"; do
    echo "  - $failed_name"
  done
  echo "Re-run and select just these to retry."
fi

rm -f /tmp/migrate-to-texposit-projects.json "$SELECTED_FILE"
