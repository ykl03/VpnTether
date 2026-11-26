#!/system/bin/sh
# Locate the injected "共享 VPN 网络" row and its switch, so a tap can be aimed precisely.
uiautomator dump /data/local/tmp/loc.xml >/dev/null 2>&1
cat /data/local/tmp/loc.xml | tr '>' '>\n' | grep -i -E '共享 VPN 网络|share_vpn' 
echo "---all clickable nodes near the row---"
cat /data/local/tmp/loc.xml | tr '>' '>\n' | grep -oE 'text="[^"]*" resource-id="[^"]*" class="[^"]*"[^>]*bounds="[^"]*"' | grep -i -E '共享|Switch|checkbox' | head -20
echo "---full node list with bounds---"
cat /data/local/tmp/loc.xml | tr '>' '>\n' | grep -oE '(text|class|bounds|checkable|checked|clickable)="[^"]*"' | paste - - - - - - 2>/dev/null | head -40
rm -f /data/local/tmp/loc.xml
echo DONE