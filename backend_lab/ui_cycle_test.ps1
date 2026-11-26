param([switch]$InspectOnly,[switch]$StartActive,[switch]$EnableOnly,[switch]$DisableOnly)
$ErrorActionPreference='Stop'
$adb='D:\iQOO_Neo11_Backup\adbtools\adb.exe'
function Ui {
    $text=(& $adb shell 'uiautomator dump /data/local/tmp/vt-ui-cycle.xml >/dev/null && cat /data/local/tmp/vt-ui-cycle.xml; rm -f /data/local/tmp/vt-ui-cycle.xml') -join ''
    $m=[regex]::Match($text,'<hierarchy.*</hierarchy>'); if(!$m.Success){return}
    [xml]$doc=$m.Value
    $label=([string][char]0x5171)+[char]0x4eab+' VPN '+[char]0x7f51+[char]0x7edc
    $row=$doc.SelectSingleNode('//node[@content-desc="'+$label+'"]'); if(!$row){return}
    $s=$row.SelectSingleNode('.//node[contains(@resource-id,":id/switch_btn")]')
    $child=$s.SelectSingleNode('.//node[@class="android.widget.Switch"]')
    $r=[regex]::Matches($s.bounds,'\d+'); if($r.Count -ne 4){return}
    [pscustomobject]@{check=$row.checked; child=$child.checked; enabled=$row.enabled; summary=$row.SelectSingleNode('.//node[contains(@resource-id,":id/summary")]').text; x=([int]$r[0].Value+[int]$r[2].Value)/2; y=([int]$r[1].Value+[int]$r[3].Value)/2}
}
function Kernel {
    $raw=& $adb shell 'su -c "dumpsys tethering"'; if($LASTEXITCODE){throw 'dumpsys failed'}
    $rules=& $adb shell 'su -c "ip -4 rule show"'; if($LASTEXITCODE){throw 'policy read failed'}
    $filter=& $adb shell 'su -c "iptables -w 2 -S"'; if($LASTEXITCODE){throw 'filter read failed'}
    $start=-1; for($i=0;$i -lt $raw.Count;$i++){if($raw[$i] -match '^  Tether state:'){ $start=$i; break }}
    if($start -lt 0){throw 'Missing live tether state'}
    $tether=($raw[($start+1)..($start+4)] | Select-String '^\s+\S+ - (?:TetheredState|LocalHotspotState) - lastError = \d+' | ForEach-Object {$_.Line.Trim()}) -join '; '
    [pscustomobject]@{tether=$tether; policy=@($rules | Select-String '^(17690|17691):').Count; rules=@($filter | Select-String 'vpt4:').Count}
}
function Show($label,$u,$k) { if($u){Write-Host "$label checked=$($u.check)/$($u.child) enabled=$($u.enabled) summary=$($u.summary) tether=$($k.tether) policy=$($k.policy) rules=$($k.rules)"}else{Write-Host "$label settings row not visible tether=$($k.tether) policy=$($k.policy) rules=$($k.rules)"} }
if($InspectOnly){Show 'inspect' (Ui) (Kernel); exit}
& $adb shell 'am start -n com.android.settings/.Settings\$VivoTetherSettingsActivity'
$targets=if($EnableOnly){@('on')}elseif($DisableOnly){@('off')}elseif($StartActive){@('off','on')}else{@('on','off','on')}
foreach($target in $targets) {
    $u=Ui; $k=Kernel; Show "before-$target" $u $k
    if(!$u -or $u.enabled -ne 'true' -or ($target -eq 'on' -and ($k.rules -ne 0 -or $k.policy -ne 0 -or $k.tether)) -or ($target -eq 'off' -and ($u.child -ne 'true' -or $k.tether -notmatch 'LocalHotspotState' -or $k.policy -ne 2))) {throw 'Unexpected state; will not tap'}
    & $adb shell "input tap $($u.x) $($u.y)"; if($LASTEXITCODE){throw 'tap failed'}
    $end=[DateTime]::UtcNow.AddSeconds(45); $done=$false
    do {
        $u=Ui; $k=Kernel; Show "after-$target" $u $k
        if($u -and $u.enabled -eq 'true') {
            if($target -eq 'on' -and $u.child -eq 'true' -and $k.tether -match 'LocalHotspotState' -and $k.policy -eq 2 -and $k.rules -ge 9 -and $u.summary -notmatch '\u7b49\u5f85|\u672a\u786e\u8ba4|\u672a\u6838\u5b9e'){$done=$true}
            if($target -eq 'off' -and $u.child -eq 'false' -and !$k.tether -and $k.policy -eq 0 -and $k.rules -eq 0){$done=$true}
        }
        if(!$done){Start-Sleep -Seconds 3}
    } while(!$done -and [DateTime]::UtcNow -lt $end)
    if(!$done){throw "UI and kernel did not converge: $target"}
}
