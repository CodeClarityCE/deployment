#!/bin/sh
# Tests the client address Caddy gives the API (X-Forwarded-For), with and without TRUSTED_PROXIES.
# Runs config/Caddyfile in Caddy, with a second Caddy as the API that answers the address it got.
# Needs caddy and wget, the Caddyfile's ports free, "api" resolving to this machine and no IPv6 (so
# localhost is 127.0.0.1). Run it in the Caddy image the frontend Dockerfile names:
#   docker run --rm --sysctl net.ipv6.conf.all.disable_ipv6=1 --add-host api:127.0.0.1 \
#     -v "$PWD:/repo:ro" <caddy image> sh /repo/scripts/tests/client-ip.test.sh
set -eu

root=$(cd "$(dirname "$0")/../.." && pwd)
work=$(mktemp -d)
api='' caddy=''
trap 'kill $api $caddy 2>/dev/null || true; rm -rf "$work"' EXIT
HOME=$work XDG_DATA_HOME=$work XDG_CONFIG_HOME=$work DOMAIN=localhost
export HOME XDG_DATA_HOME XDG_CONFIG_HOME DOMAIN
failed=0

printf '{\n\tadmin off\n\tauto_https off\n}\n:3000 {\n\trespond "{header.X-Forwarded-For}"\n}\n' >"$work/api"
caddy run --config "$work/api" --adapter caddyfile >"$work/api.log" 2>&1 &
api=$!

# The address the API gets for a request with X-Forwarded-For $1 (none when empty).
client_ip() {
	set -- ${1:+--header "X-Forwarded-For: $1"}
	wget -qO - --no-check-certificate "$@" https://localhost/api/ 2>/dev/null
}

# Sets what the Compose file gives Caddy for TRUSTED_PROXIES=$1 in .env.
set_proxies() {
	value=$(sed -n 's/^ *CADDY_TRUSTED_PROXIES: //p' "$root/docker-compose.yaml")
	# shellcheck disable=SC2034 # the Compose value reads it
	TRUSTED_PROXIES=$1
	eval "CADDY_TRUSTED_PROXIES=\"$value\""
	export CADDY_TRUSTED_PROXIES
}

# Starts Caddy with TRUSTED_PROXIES=$1 in .env.
start() {
	[ -z "$caddy" ] || { kill "$caddy" && wait "$caddy" || true; }
	set_proxies "$1"
	caddy run --config "$root/config/Caddyfile" --adapter caddyfile >"$work/caddy.log" 2>&1 &
	caddy=$!
	tries=0
	until [ -n "$(client_ip '')" ]; do
		tries=$((tries + 1))
		[ $tries -lt 30 ] || {
			echo "Caddy did not answer with TRUSTED_PROXIES='$1'"
			cat "$work/caddy.log"
			exit 1
		}
		sleep 1
	done
}

# check NAME HEADER WANT
check() {
	got=$(client_ip "$2")
	if [ "$got" = "$3" ]; then
		echo "ok   $1"
	else
		failed=1
		echo "FAIL $1: the API got '$got', not '$3'"
	fi
}

# Every request comes from 127.0.0.1, which stands for the proxy or the direct client.
start ""
check "no proxy: the API gets the direct client" "" 127.0.0.1
check "no proxy: a forged header is ignored" 1.2.3.4 127.0.0.1

start "127.0.0.1"
check "trusted proxy: the API gets the proxy's client" 203.0.113.7 203.0.113.7
check "trusted proxy: what its client forged is ignored" "1.2.3.4, 203.0.113.7" 203.0.113.7

start "127.0.0.1 10.0.0.0/8"
check "two trusted proxies: the API gets the client of the first" "1.2.3.4, 203.0.113.7, 10.0.0.5" 203.0.113.7

start "10.0.0.5"
check "untrusted proxy: its header is ignored" 203.0.113.7 127.0.0.1

# accepts VALUE: whether Caddy takes the Caddyfile with this TRUSTED_PROXIES.
accepts() {
	set_proxies "$1"
	caddy validate --config "$root/config/Caddyfile" --adapter caddyfile >"$work/validate.log" 2>&1
}

if accepts "10.0.0.5 10.0.0.6"; then
	echo "ok   addresses separated by spaces are accepted"
else
	failed=1
	echo "FAIL addresses separated by spaces are refused"
	cat "$work/validate.log"
fi
for bad in "10.0.0.5,10.0.0.6" "10.0.0.5, 10.0.0.6" "proxy.example.com"; do
	if accepts "$bad"; then
		failed=1
		echo "FAIL '$bad' is accepted"
	else
		echo "ok   '$bad' is refused"
	fi
done

exit $failed
