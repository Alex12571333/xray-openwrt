#!/bin/sh
# Локальная проверка автовыбора, без запуска служб OpenWrt и сетевых запросов.
set -e
work=$(mktemp -d "${TMPDIR:-/tmp}/sb-pool-test.XXXXXX")
trap 'rm -rf "$work"' EXIT
awk '/^# ─── Main/ {found=1; exit} 1; END {if (!found) exit 1}' \
    "$(dirname "$0")/../xray-setup.sh" > "$work/defs"
. "$work/defs"
cd "$work"
SINGBOX_BIN=${SINGBOX_TEST_BIN:-true}
SINGBOX_SERVERS_FILE=servers SINGBOX_VLESS_FILE=selected SINGBOX_AUTO_FILE=auto
SINGBOX_POOL_FILE=pool SINGBOX_CONFIG=config SINGBOX_GOOD_CONFIG=good SINGBOX_LOG=log
SINGBOX_DISABLED_FILE=disabled SINGBOX_PING_FILE=ping SINGBOX_MODE_FILE=mode
SINGBOX_DOMAINS_FILE=domains SINGBOX_TELEGRAM_FILE=tg SINGBOX_REFILTER_FILE=refilter
SINGBOX_RUSSIA_BLOCKED_FILE=blocked SINGBOX_SELF=setup SINGBOX_SUB_FILE=sub SINGBOX_INIT=./init
install_runtime_dependencies() { :; }
install_singbox() { :; }
_is_running() { return 1; }
_stop_owned_singbox_processes() { :; }
cleanup_iptables() { :; }
start_singbox() { echo unexpected > started; }
sync_rule_sets() { :; }
_download_subscription() { cp body "$2"; }
_clash_group_now() { return 1; }
_clash_get() {
    echo "$1" >> probes
    case "$1" in */server-4/*) echo '{"delay":18}' ;; *) echo '{"delay":45}' ;; esac
}
for i in 1 2 3 4; do echo "hy2://test@node$i.example:443#Name$i"; done > servers
head -1 servers > selected
touch auto disabled domains
echo list > mode
for f in tg refilter blocked; do echo 0 > "$f"; done
echo https://example.invalid/test > sub
revision=$(_server_revision)
FORM_BODY="action=pool&members=2%2C4&revision=$revision"
_panel_action_unlocked >/dev/null
grep -Fq '"outbounds":["server-2","server-4"],"url"' config
[ "$(_preferred_server_tag)" = server-2 ]
[ "$(active_server_url)" = "$(sed -n '2p' servers)" ]
[ ! -e started ]
cp pool original
for invalid in '' 0 1, 2,2 3,5 '1,x' '1 2'; do
    if (_save_auto_pool "$invalid") 2>/dev/null; then exit 1; fi
    cmp pool original
done
response=$(_clash_individual_delays probe)
[ "$(wc -l < probes)" -eq 2 ]
[ "$(grep -Ec '/server-(2|4)/' probes)" -eq 2 ]
[ "$(_fastest_from_delays "$response,\"server-1\":1")" = '4 18' ]
apply_user_change select 3 >/dev/null
grep -Fq '"default":"server-3"' config
cmp pool original
apply_user_change select 4 >/dev/null
apply_user_change select auto >/dev/null
grep -Fq '"outbounds":["server-4","server-2"],"url"' config
# Меняются подписи и порядок, затем исчезает сначала один, затем оба узла.
awk '{a[NR]=$0} END{for(i=NR;i;i--) print a[i]"new"}' servers > body
refresh_subscription >/dev/null
[ "$(_auto_indices | tr '\n' ' ')" = '1 3 ' ]
if (_panel_action_unlocked) >/dev/null 2>&1; then exit 1; fi
cmp pool original
sed -n '2,4p' servers > body
refresh_subscription >/dev/null
[ "$(_auto_indices)" = 2 ]
cp servers before
head -1 servers > body
if (refresh_subscription) >/dev/null 2>&1; then exit 1; fi
cmp servers before
cmp pool original
# Отказ при активации должен откатить и список автовыбора.
if (set +e; gen_config() { die fail; }; _state_transaction apply_user_change pool 1) >/dev/null 2>&1; then exit 1; fi
cmp pool original
printf 'a\nall\n' | choose_server_cli >/dev/null
[ ! -e pool ]
[ "$(_auto_indices | wc -l)" -eq 3 ]
echo 'Auto pool: OK'
