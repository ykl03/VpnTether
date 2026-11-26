#!/system/bin/sh
# Executes production cleanup against shell-function kernel stubs, never the real network.
set -u
script=$1
base=$(mktemp -d /data/local/tmp/vpntether/rescue-tests.XXXXXX) || exit 1
trap 'echo "TEST_FIXTURES=$base"' EXIT
run_case() {
  name=$1; expected=$2
  d="$base/$name"; mkdir "$d"; chmod 755 "$d"
  for f in f4 f6 nat policy fib calls; do : > "$d/$f"; done
  printf '  Tether state:\n    Upstream wanted: false\n    Current upstream interface(s): null\n  Hardware offload:\n' > "$d/tether"
  printf 'TAG=vpt4:abcdef012345\nAP=testap8\nVPN=testvpn8\nTBL=18399\nPRIO=17690\nTERM=17691\nSPLIT=1\n' > "$d/session.env"
  case "$name" in
    nat_only) echo '-A POSTROUTING -s 192.0.2.0/24 -o testvpn8 -m comment --comment "vpt4:abcdef012345" -j MASQUERADE' > "$d/nat";;
    route_only) echo '1.0.0.0/8 dev testvpn8 table 18399 proto 99 scope link' > "$d/fib";;
    policy_only) printf '17690: from all iif testap8 [detached] lookup 18399\n17691: from all iif testap8 [detached] unreachable\n' > "$d/policy";;
    foreign_policy) echo '17690: from all iif other8 lookup 999' > "$d/policy";;
    live_lohs) printf '  Tether state:\n    testap8 - LocalHotspotState - lastError = 0\n  Hardware offload:\n' > "$d/tether";;
    no_record_residue) rm "$d/session.env"; echo '-N VPT4_A4' > "$d/f4";;
    read_failure) :;;
  esac
  sed "s|/data/local/tmp/vpntether|$d|g" "$script" > "$d/run.sh"
  (
    kernel_table() {
      type=$1; shift
      echo "$type $*" >> "$d/calls"
      if [ "$name" = read_failure ]; then return 1; fi
      table=filter; op=; ch=
      while [ $# -gt 0 ]; do
        case "$1" in
          -t) table=$2; shift 2;;
          -w) shift 2;;
          -S|-D|-X) op=$1; shift; if [ $# -gt 0 ]; then ch=$1; shift; fi; break;;
          *) return 91;;
        esac
      done
      f="$d/f4"; [ "$type" = ip6tables ] && f="$d/f6"; [ "$table" = nat ] && f="$d/nat"
      case "$op" in
        -S) cat "$f";;
        -D) [ "$ch" = POSTROUTING ] && [ "$table" = nat ] || return 92; : > "$f";;
        -X) return 93;;
        *) return 94;;
      esac
    }
    iptables() { kernel_table iptables "$@"; }
    ip6tables() { kernel_table ip6tables "$@"; }
    ip() {
      echo "ip $*" >> "$d/calls"
      case "$*" in
        '-4 rule show') cat "$d/policy";;
        '-4 route show table all') cat "$d/fib";;
        '-4 route del table 18399 1.0.0.0/8 proto 99') : > "$d/fib";;
        '-4 rule del priority 17690 iif testap8 lookup 18399') grep -v '^17690:' "$d/policy" > "$d/rest"; cat "$d/rest" > "$d/policy";;
        '-4 rule del priority 17691 iif testap8 unreachable') grep -v '^17691:' "$d/policy" > "$d/rest"; cat "$d/rest" > "$d/policy";;
        *) return 95;;
      esac
    }
    dumpsys() { [ "$*" = tethering ] || return 96; cat "$d/tether"; }
    . "$d/run.sh"
  ) > "$d/output" 2>&1
  rc=$?
  if [ "$expected" = success ]; then
    [ "$rc" = 0 ] && [ ! -e "$d/session.env" ] && grep -Fxq ARCHIVED "$d/output" || { echo "FAIL $name rc=$rc"; cat "$d/output"; return 1; }
  else
    [ "$rc" != 0 ] && grep -q '^VPTFAIL ' "$d/output" || { echo "FAIL $name expected refusal rc=$rc"; cat "$d/output"; return 1; }
    if grep -Eq ' (-D|-X) |ip -4 (rule|route) del ' "$d/calls"; then echo "FAIL $name mutated before refusal"; return 1; fi
  fi
  echo "PASS_EXEC $name"
}
for name in record_only nat_only route_only policy_only; do run_case "$name" success || exit 1; done
for name in foreign_policy live_lohs no_record_residue read_failure; do run_case "$name" refusal || exit 1; done
echo PASS_RESCUE_EXECUTION_8
