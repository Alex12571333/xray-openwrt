#!/bin/sh
set -e
work=$(mktemp -d "${TMPDIR:-/tmp}/sb-sub-test.XXXXXX")
trap 'rm -rf "$work"' EXIT
awk '/^# ─── Main/ {found=1; exit} 1; END {if (!found) exit 1}' \
    "$(dirname "$0")/../xray-setup.sh" > "$work/defs"
. "$work/defs"
SINGBOX_SERVERS_FILE="$work/list"
SINGBOX_VLESS_FILE="$work/selected"
SINGBOX_AUTO_FILE="$work/auto"
SINGBOX_POOL_FILE="$work/auto_servers"
SINGBOX_SUB_FILE="$work/sub"
SINGBOX_PING_FILE="$work/ping"
SINGBOX_BIN="$work/no-engine"
: > "$SINGBOX_VLESS_FILE"
url=https://example.org/_demo123
_download_subscription() { [ "$1" = "$url" ] && cp "$work/body" "$2"; }
# BusyBox без FEATURE_TR_CLASSES воспринимает [:space:] как набор букв.
# Проверяем, что пробельные символы убраны, а буквы Base64 сохранены.
(
    tr() {
        if [ "$1" = -d ] && [ "$2" = '[:space:]' ]; then
            command tr -d 'space:[]'
        else
            command tr "$@"
        fi
    }
    printf ' \t%s\r\n\013\014%s\n' 'aHkyOi8v' 'ZGVtb0BleGFtcGxlLm9yZzo0NDM=' > "$work/body"
    _subscription_servers "$url" "$work/wrapped"
    [ "$(cat "$work/wrapped")" = 'hy2://demo@example.org:443' ]
)
awk 'BEGIN {
    for (i=1; i<=199; i++) printf "vless://11111111-1111-1111-1111-111111111111@node%d.example:443?type=grpc&security=tls&serviceName=demo#%0500d\r\n", i, i
    for (i=200; i<=239; i++) printf "hysteria2://demo@node%d.example:443?obfs=salamander&obfs-password=demo#%d\r\n", i, i
}' > "$work/links"
base64 < "$work/links" | tr -d '\r\n' > "$work/body"
[ "$(wc -c < "$work/body")" -gt 131072 ]
save_source "$url"
[ "$(cat "$SINGBOX_SUB_FILE")" = "$url" ]
[ "$(wc -l < "$SINGBOX_SERVERS_FILE")" -eq 239 ]
select_server 239
[ "$SELECTED_TAG" = server-239 ]
grep -q '@node239.example:' "$SINGBOX_VLESS_FILE"
_singbox_supports_tcp_keepalive_fields() { echo call >> "$work/calls"; }
_emit_outbound_set > "$work/out"
[ "$(wc -l < "$work/calls")" -eq 1 ]
grep -q '"default":"server-239"' "$work/out"
printf '  hy2://demo@example.org:443#???  \r\n' | base64 | tr '+/' '-_' | tr -d '=\n' > "$work/body"
_subscription_servers "$url" "$work/result"
[ "$(cat "$work/result")" = 'hy2://demo@example.org:443#???' ]
echo 'Subscription: OK'
