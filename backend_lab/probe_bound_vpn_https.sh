#!/system/bin/sh
# One HTTPS connection explicitly bound to the current TUN; no firewall or routing changes.
set -u
[ "$(id -u)" = 0 ] || exit 1
ip -o link show dev tun0 >/dev/null || exit 1
out=$(mktemp /data/local/tmp/vpt-https-header.XXXXXX) || exit 1
capture=
finish() {
  if [ -n "$capture" ]; then kill "$capture" 2>/dev/null || true; wait "$capture" 2>/dev/null || true; fi
  rm -f "$out"
}
trap finish EXIT
timeout 7 tcpdump -i tun0 -nn -l -c 12 'host 1.1.1.1 and tcp port 443' > "$out" 2>&1 &
capture=$!
curl --interface tun0 --noproxy '*' --connect-timeout 3 --max-time 5 --resolve cloudflare-dns.com:443:1.1.1.1 -sS -o /dev/null -w 'TUN_PROBE http=%{http_code} remote=%{remote_ip} connect=%{time_connect}\n' 'https://cloudflare-dns.com/dns-query?name=example.com&type=A' -H 'accept: application/dns-json'
rc=$?
echo "CURL_EXIT=$rc"
kill "$capture" 2>/dev/null || true
wait "$capture" 2>/dev/null || true
capture=
cat "$out"
