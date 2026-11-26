param([switch]$StopOnly, [switch]$LongPress, [switch]$VpnSharing)
$ErrorActionPreference='Stop'
$adb='D:\iQOO_Neo11_Backup\adbtools\adb.exe'
$label=(-join (@(0x70ed,0x70b9,0x5171,0x4eab) | ForEach-Object {[char]$_}))
function RunAdb([string[]]$Arguments) {
    $result=& $adb @Arguments
    if($LASTEXITCODE){throw "ADB failed: $($Arguments -join ' ')"}
    return $result
}
function ReadTile {
    $xml=(RunAdb @('shell','uiautomator dump /data/local/tmp/vpt-tile-cycle.xml >/dev/null && cat /data/local/tmp/vpt-tile-cycle.xml; rc=$?; rm -f /data/local/tmp/vpt-tile-cycle.xml; exit $rc')) -join ''
    $m=[regex]::Match($xml,'<hierarchy.*</hierarchy>'); if(!$m.Success){throw 'No accessibility hierarchy'}
    $n=([xml]$m.Value).SelectSingleNode('//node[@package="com.android.systemui" and @clickable="true" and @content-desc="'+$label+'"]')
    if(!$n -and $StopOnly){
        $old=(-join (@(0x5171,0x4eab) | ForEach-Object {[char]$_}))+' VPN '+(-join (@(0x7f51,0x7edc) | ForEach-Object {[char]$_}))
        $n=([xml]$m.Value).SelectSingleNode('//node[@package="com.android.systemui" and @clickable="true" and @content-desc="'+$old+'"]')
    }
    if(!$n){throw 'Tile not visible; did the control center close?'}
    $b=[regex]::Matches($n.bounds,'\d+'); if($b.Count -ne 4){throw 'Bad tile bounds'}
    [pscustomobject]@{checked=$n.checked; enabled=$n.enabled; x=[int](([int]$b[0].Value+[int]$b[2].Value)/2); y=[int](([int]$b[1].Value+[int]$b[3].Value)/2)}
}
function ReadAp {
    $d=(RunAdb @('shell','dumpsys','tethering')) -join "`n"
    $m=[regex]::Match($d,'(?ms)^  Tether state:[^\S\r\n]*\r?\n(.*?)^  Hardware offload:'); if(!$m.Success){throw 'Cannot read live tether state'}
    if($m.Groups[1].Value -match '(?m)^ +\S+ - (TetheredState|LocalHotspotState) - lastError = 0\b'){return $Matches[1]}
    return 'Off'
}
function AwaitState($expectedAp,$expectedColour) {
    $deadline=[datetime]::UtcNow.AddSeconds(35)
    do {
        $t=ReadTile; $ap=ReadAp
        "AP=$ap TILE_CHECKED=$($t.checked) TILE_ENABLED=$($t.enabled)"
        if($ap -eq $expectedAp -and $t.checked -eq $expectedColour -and $t.enabled -eq 'true'){return}
    } while([datetime]::UtcNow -lt $deadline)
    throw "Did not converge without reopening: expected $expectedAp / $expectedColour"
}
RunAdb @('shell','cmd','statusbar','expand-settings') | Out-Null
$t=ReadTile
if($LongPress){
    RunAdb @('shell','input','swipe',$t.x,$t.y,$t.x,$t.y,'1000') | Out-Null
    $deadline=[datetime]::UtcNow.AddSeconds(8)
    do {
        $top=RunAdb @('shell','dumpsys','activity','activities') | Select-String 'topResumedActivity' | Select-Object -First 1
        if($top -match 'com.android.settings/\.Settings\$VivoTetherSettingsActivity'){"LONG_PRESS_OK $top"; exit 0}
    } while([datetime]::UtcNow -lt $deadline)
    throw "Long press did not open personal hotspot: $top"
}
if($StopOnly){
    if((ReadAp) -ne 'TetheredState'){throw 'No ordinary test hotspot to close'}
    RunAdb @('shell','input','tap',$t.x,$t.y) | Out-Null
    AwaitState Off false
    exit 0
}
if((ReadAp) -ne 'Off' -or $t.checked -ne 'false'){throw 'Expected idle baseline'}
$wanted=if($VpnSharing){'LocalHotspotState'}else{'TetheredState'}
RunAdb @('shell','input','tap',$t.x,$t.y) | Out-Null
AwaitState $wanted true
if($VpnSharing){
    $journal=RunAdb @('shell','su','0','cat','/data/local/tmp/vpntether/session.env')
    $tag=($journal | Where-Object {$_ -match '^TAG=vpt4:[a-f0-9]{12}$'}) -replace '^TAG=',''
    $ap=($journal | Where-Object {$_ -match '^AP=[A-Za-z0-9_][A-Za-z0-9_.-]{0,14}$'}) -replace '^AP=',''
    if(!$tag -or !$ap){throw 'Missing verified VPN session journal'}
    $log=RunAdb @('shell','su','0','tail','-2','/data/local/tmp/vpntether/arm.out')
    if(-not ($log -match ('^SNAPSHOT TAG='+[regex]::Escape($tag)+' ')) -or -not ($log -contains 'VPTOK')){throw 'No matching VPTOK'}
    $chain=RunAdb @('shell','su','0','iptables','-w','2','-S','VPT4_G4')
    if(-not ($chain -match ([regex]::Escape($tag)+'"? -j VPT4_A4$'))){throw 'VPN gate is not open for the current session'}
    $ipv6=RunAdb @('shell','su','0','cat',('/proc/sys/net/ipv6/conf/'+$ap+'/disable_ipv6'))
    if($ipv6 -notcontains '1'){throw 'Downstream IPv6 is not disabled'}
    'VPN_GATE_VERIFIED'
}
$t=ReadTile
RunAdb @('shell','input','tap',$t.x,$t.y) | Out-Null
AwaitState Off false
'CLICK_CYCLE_OK_NO_PANEL_REOPEN'
