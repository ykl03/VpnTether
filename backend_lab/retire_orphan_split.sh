#!/system/bin/sh
# Retire an orphaned split session whose hotspot the platform already destroyed.
# Every deletion is derived from a rule that carries our exact tag, then re-parsed by the
# shell from its printed form, so quoting is preserved (the same trick del_tagged uses).
set -u
J=/data/local/tmp/vpntether/session.env
[ -f "$J" ] || { echo 'no record'; exit 1; }
tag=$(sed -n 's/^TAG=//p' "$J")
ap=$(sed -n 's/^AP=//p' "$J")
vpn=$(sed -n 's/^VPN=//p' "$J")
case "$tag" in vpt4:[a-f0-9][a-f0-9][a-f0-9][a-f0-9][a-f0-9][a-f0-9][a-f0-9][a-f0-9][a-f0-9][a-f0-9][a-f0-9][a-f0-9]) ;; *) echo 'bad tag'; exit 1;; esac

sec=$(dumpsys tethering | sed -n '/^  Tether state:/,/^  Hardware offload:/p')
[ "$(printf '%s\n' "$sec" | grep -c '  Hardware offload:')" = 1 ] || { echo 'REFUSE unreadable tether'; exit 1; }

clean_table() {
  tb=$1
  shift
  for ch in "$@"; do
    n=0
    while [ $n -lt 600 ]; do
      n=$((n+1))
      if [ -n "$tb" ]; then
        ln=$(iptables -w 2 -t "$tb" -S "$ch" 2>/dev/null | grep -F -- "$tag" | head -1)
      else
        ln=$(iptables -w 2 -S "$ch" 2>/dev/null | grep -F -- "$tag" | head -1)
      fi
      [ -n "$ln" ] || break
      case "$ln" in "-A $ch "*) ;; *) echo "REFUSE unexpected form in $ch"; return 1;; esac
      rest=$(printf '%s' "$ln" | sed "s/^-A $ch //" | tr -d '"')
      if [ -n "$tb" ]; then
        iptables -w 2 -t "$tb" -D "$ch" $rest || { echo "FAIL nat $ch"; return 1; }
      else
        iptables -w 2 -D "$ch" $rest || { echo "FAIL $ch"; return 1; }
      fi
    done
  done
}

clean_v6() {
  for ch in "$@"; do
    n=0
    while [ $n -lt 600 ]; do
      n=$((n+1))
      ln=$(ip6tables -w 2 -S "$ch" 2>/dev/null | grep -F -- "$tag" | head -1)
      [ -n "$ln" ] || break
      case "$ln" in "-A $ch "*) ;; *) echo "REFUSE unexpected v6 form"; return 1;; esac
      rest=$(printf '%s' "$ln" | sed "s/^-A $ch //" | tr -d '"')
      ip6tables -w 2 -D "$ch" $rest || { echo "FAIL v6 $ch"; return 1; }
    done
  done
}

clean_table "" INPUT FORWARD OUTPUT VPT4_A4 VPT4_G4 VPT4_I4 || exit 1
clean_table nat PREROUTING POSTROUTING || exit 1
clean_v6 OUTPUT INPUT FORWARD || exit 1

for ch in VPT4_A4 VPT4_I4 VPT4_G4; do
  iptables -w 2 -S "$ch" >/dev/null 2>&1 || continue
  [ "$(iptables -w 2 -S "$ch" | grep -c '^-A ')" = 0 ] && iptables -w 2 -X "$ch"
done

ip -4 rule del priority 17690 2>/dev/null
ip -4 rule del priority 17691 2>/dev/null
while ip -4 route show table 18399 proto 99 2>/dev/null | grep -q .; do
  p=$(ip -4 route show table 18399 proto 99 | head -1 | awk '{print $1}')
  [ -n "$p" ] || break
  ip -4 route del table 18399 "$p" proto 99 || break
done

n1=$(iptables -w 2 -S | grep -c 'vpt4:')
n2=$(ip6tables -w 2 -S | grep -c 'vpt4:')
n3=$(iptables -w 2 -t nat -S | grep -c 'vpt4:')
n4=$(ip -4 rule show | grep -cE '^(17690|17691):')
n5=$(ip -4 route show table 18399 | wc -l)
echo "residue v4=$n1 v6=$n2 nat=$n3 policy=$n4 table=$n5"
[ "$n1$n2$n3$n4" = "0000" ] || { echo FAIL; exit 1; }
[ "$n5" = 0 ] || { echo 'FAIL table'; exit 1; }
mv "$J" "$J.orphaned-$tag"
echo ORPHAN_RETIRED