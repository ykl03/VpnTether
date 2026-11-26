#!/system/bin/sh
# Break the deadlock: the recorded session belongs to a LocalOnlyHotspot, but the live hotspot
# is now the system's own TetheredState one. Remove only rules carrying the recorded tag, then
# archive the record. The ordinary hotspot is NOT stopped and its own rules are untouched.
set -u
J=/data/local/tmp/vpntether/session.env
[ -f "$J" ] || { echo 'no record'; exit 1; }
tag=$(sed -n 's/^TAG=//p' "$J")
ap=$(sed -n 's/^AP=//p' "$J")
rec_ap=$ap
case "$tag" in vpt4:*) ;; *) echo 'bad tag'; exit 1;; esac

sec=$(dumpsys tethering | sed -n '/^  Tether state:/,/^  Hardware offload:/p')
printf '%s\n' "$sec" | grep -Fxq '  Hardware offload:' || { echo 'REFUSE unreadable'; exit 1; }
live_ap=$(printf '%s\n' "$sec" | awk '$2=="-" && ($3=="LocalHotspotState"||$3=="TetheredState") && $4=="-" && $5=="lastError" {print $1; exit}')
echo "record_ap=$rec_ap live_ap=${live_ap:-none}"
# Only safe when the live hotspot is a *different* kind than the one we recorded.
if [ -n "${live_ap:-}" ] && printf '%s\n' "$sec" | grep -Fq "    $live_ap - LocalHotspotState - lastError = 0"; then
  echo 'REFUSE: a LocalOnlyHotspot is live; this is a normal session, use the switch'; exit 1
fi

clean() {
  tb=$1; shift
  for ch in "$@"; do
    n=0
    while [ $n -lt 600 ]; do
      n=$((n+1))
      if [ -n "$tb" ]; then ln=$(iptables -w 2 -t "$tb" -S "$ch" 2>/dev/null | grep -F -- "$tag" | head -1)
      else ln=$(iptables -w 2 -S "$ch" 2>/dev/null | grep -F -- "$tag" | head -1); fi
      [ -n "$ln" ] || break
      case "$ln" in "-A $ch "*) ;; *) echo "REFUSE form $ch"; return 1;; esac
      rest=$(printf '%s' "$ln" | sed "s/^-A $ch //" | tr -d '"')
      if [ -n "$tb" ]; then iptables -w 2 -t "$tb" -D "$ch" $rest || return 1
      else iptables -w 2 -D "$ch" $rest || return 1; fi
    done
  done
}
cleanv6() {
  for ch in "$@"; do
    n=0
    while [ $n -lt 200 ]; do
      n=$((n+1))
      ln=$(ip6tables -w 2 -S "$ch" 2>/dev/null | grep -F -- "$tag" | head -1)
      [ -n "$ln" ] || break
      case "$ln" in "-A $ch "*) ;; *) return 1;; esac
      rest=$(printf '%s' "$ln" | sed "s/^-A $ch //" | tr -d '"')
      ip6tables -w 2 -D "$ch" $rest || return 1
    done
  done
}

clean "" INPUT FORWARD OUTPUT VPT4_A4 VPT4_G4 VPT4_I4 || { echo FAILv4; exit 1; }
clean nat PREROUTING POSTROUTING || { echo FAILnat; exit 1; }
cleanv6 OUTPUT INPUT FORWARD || { echo FAILv6; exit 1; }

for ch in VPT4_A4 VPT4_I4 VPT4_G4; do
  iptables -w 2 -S "$ch" >/dev/null 2>&1 || continue
  [ "$(iptables -w 2 -S "$ch" | grep -c '^-A ')" = 0 ] && iptables -w 2 -X "$ch"
done
ip -4 rule del priority 17690 2>/dev/null || true
ip -4 rule del priority 17691 2>/dev/null || true
while ip -4 route show table 18399 proto 99 2>/dev/null | grep -q .; do
  p=$(ip -4 route show table 18399 proto 99 | head -1 | awk '{print $1}')
  [ -n "$p" ] || break
  ip -4 route del table 18399 "$p" proto 99 || break
done

n1=$(iptables -w 2 -S | grep -c 'vpt4:'); n2=$(ip6tables -w 2 -S | grep -c 'vpt4:')
n3=$(iptables -w 2 -t nat -S | grep -c 'vpt4:'); n4=$(ip -4 rule show | grep -cE '^(17690|17691):')
echo "residue v4=$n1 v6=$n2 nat=$n3 policy=$n4"
[ "$n1$n2$n3$n4" = "0000" ] || { echo FAIL; exit 1; }
mv "$J" "$J.stale-$tag"
echo DEADLOCK_CLEARED
echo "--- ordinary hotspot untouched? ---"
dumpsys tethering | sed -n '/^  Tether state:/,/^  Hardware offload:/p'