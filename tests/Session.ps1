# Run from a fresh PowerShell process. Uses an empty temporary library, never the real game.
param([Parameter(Mandatory=$true)][string]$Archive)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/../CouchPair/Setup.ps1"
$Archive = (Resolve-Path -LiteralPath $Archive).ProviderPath
Assert-FileHash $Archive $ArchiveHash
Add-Type -TypeDefinition ([IO.File]::ReadAllText("$ModSource/CouchPads.cs"))
function Expect([bool]$Condition, [string]$Message) {
    if (!$Condition) { throw $Message }
}
function Expect-Error([scriptblock]$Action, [string]$Match) {
    try { & $Action } catch {
        if ($_.Exception.Message -notmatch $Match) { throw }
        return
    }
    throw "Expected an error matching $Match"
}
$root = Join-Path ([IO.Path]::GetTempPath()) ('CouchPair-' + [guid]::NewGuid().ToString('N'))
$steam = "$root/steam"
$lib = "$root/library with spaces [1]"
$data = "$root/local"
$save = "$root/saved"
$acf = "$lib/steamapps/appmanifest_2870790.acf"
$bin = "$lib/steamapps/common/Dumpster Gang/RaccoonGame/Binaries/Win64"
try {
    foreach ($directory in "$steam/steamapps", $bin, "$save/SaveGames", "$save/Config") {
        $null = [IO.Directory]::CreateDirectory($directory)
    }
    $bin = (Resolve-Path -LiteralPath $bin).ProviderPath
    [IO.File]::WriteAllText("$steam/steamapps/libraryfolders.vdf", ('"path" "' + $lib.Replace('\','\\') + '"'))
    [IO.File]::WriteAllText("$bin/$GameProcess.exe", 'fixture')
    $manifest = @'
"AppState"
{
    "appid" "2870790"
    "installdir" "Dumpster Gang"
    "StateFlags" "4"
    "buildid" "27175098"
}
'@
    [IO.File]::WriteAllText($acf, $manifest)
    $game = Find-SteamGame $steam
    Expect ($game.Bin -eq $bin) 'Wrong library'
    Assert-Compatible $game
    [IO.File]::WriteAllText($acf, $manifest.Replace('27175098', '9999'))
    Expect-Error { Assert-Compatible (Find-SteamGame $steam) } 'only build'
    [IO.File]::WriteAllText($acf, $manifest.Replace('"4"', '"6"'))
    Expect-Error { Assert-Compatible (Find-SteamGame $steam) } 'pending change'
    [IO.File]::WriteAllText($acf, $manifest)
    Write-Host 'PASS  Library discovery, version check, pending update'

    [IO.File]::WriteAllText("$save/SaveGames/a.sav", 'fixture')
    [IO.File]::WriteAllText("$save/Config/b.ini", 'fixture')
    Backup-Game $save $data
    $backup = (Get-ChildItem -LiteralPath "$data/Backups" -Directory | Select-Object -First 1).FullName
    foreach ($path in 'SaveGames/a.sav', 'Config/b.ini') {
        Expect ([IO.File]::ReadAllText("$backup/$path") -eq 'fixture') 'Backup did not preserve content'
    }
    Write-Host 'PASS  Save and configuration backup'

    [IO.File]::WriteAllText("$root/bad.zip", 'unverified')
    Expect-Error { New-Session $bin "$root/bad.zip" } 'SHA-256'
    [IO.File]::WriteAllText("$bin/dwmapi.dll", 'unrelated')
    Expect-Error { New-Session $bin $Archive } 'Found dwmapi'
    Expect-Error { Disable-Session $bin $data } 'Found dwmapi'
    Expect ([IO.File]::ReadAllText("$bin/dwmapi.dll") -eq 'unrelated') 'Foreign loader changed'
    [IO.File]::Delete("$bin/dwmapi.dll")
    $null = [IO.Directory]::CreateDirectory("$bin/ue4ss")
    Expect-Error { New-Session $bin $Archive } 'Found ue4ss'
    [IO.Directory]::Delete("$bin/ue4ss")
    Write-Host 'PASS  Refuses corrupt download and foreign loaders'

    $session = New-Session $bin $Archive
    [IO.Directory]::Move("$session/ue4ss","$bin/ue4ss")
    Disable-Session $bin $data
    Assert-Clean $bin
    $session = New-Session $bin $Archive
    Enable-Session $bin
    Assert-FileHash "$bin/dwmapi.dll" $ProxyHash
    Assert-FileHash "$bin/ue4ss/UE4SS.dll" $EngineHash
    $mod = "$bin/ue4ss/Mods/CouchPair"
    $lua = [IO.File]::ReadAllText("$mod/Scripts/main.lua")
    Expect ($lua.Contains(("$mod/pads.bin").Replace('\','/'))) 'Reader and Lua paths differ'
    Expect (!$lua.Contains('@COUCHPAIR_PAD_FILE@')) 'Unexpanded template'
    [IO.File]::WriteAllBytes("$mod/pads.bin", [byte[]]::new(36))
    [IO.File]::WriteAllText("$bin/ue4ss/UE4SS.log",'fixture')
    $id = [IO.File]::ReadAllText("$session/id")
    [IO.File]::WriteAllText("$bin/ue4ss/CouchPair-session.txt", 'wrong')
    Expect-Error { Disable-Session $bin $data } 'ownership'
    [IO.File]::WriteAllText("$bin/ue4ss/CouchPair-session.txt", $id)
    [IO.File]::AppendAllText("$bin/dwmapi.dll", 'changed')
    Expect-Error { Disable-Session $bin $data } 'SHA-256'
    $file = [IO.File]::OpenWrite("$bin/dwmapi.dll")
    try { $file.SetLength($file.Length - 7) } finally { $file.Close() }
    [IO.File]::WriteAllText($acf, $manifest.Replace('27175098', '9999'))
    Disable-Session $bin $data
    Disable-Session $bin $data
    Expect ([IO.File]::ReadAllText("$data/Logs/$id.log") -eq 'fixture') 'Log lost'
    Expect ([IO.Directory]::GetFileSystemEntries($bin).Length -eq 1) 'Unclean directory'
    Write-Host 'PASS  Half-installed recovery, mismatched session, changed loader, restore after update'

    $session = New-Session $bin $Archive
    Enable-Session $bin
    [IO.File]::WriteAllText("$bin/ue4ss/extra.txt", 'preserve')
    Disable-Session $bin $data
    $kept = Get-ChildItem -LiteralPath $bin -Force -Directory | Where-Object { $_.Name -like '.CouchPair-closed-*' }
    Expect ([IO.File]::ReadAllText("$($kept.FullName)/ue4ss/extra.txt") -eq 'preserve') 'Unexpected file deleted'
    Expect ([IO.File]::ReadAllText("$bin/$GameProcess.exe") -eq 'fixture') 'Executable changed'
    Write-Host 'PASS  Preserves extra files and leaves original executable intact'
} finally {
    if ([IO.Directory]::Exists($root)) { [IO.Directory]::Delete($root,$true) }
}
