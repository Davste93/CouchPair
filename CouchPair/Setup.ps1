# Windows PowerShell 5.1 and PowerShell 7. The caller sets ErrorActionPreference to Stop.
$SupportedBuild = '27175098'
$LoaderURL = 'https://github.com/UE4SS-RE/RE-UE4SS/releases/download/v4.0.0/UE4SS_v4.0.0.zip'
$ArchiveHash = '251AD0D1381A241750E036F5918CBF2B5D7EC58EBC608CB2DD09D459D0C81E45'
$ProxyHash = '21FAFB3E49958E2B16721D57D5C1AF3EFCAAAE6D91A430BB6124A67E80F5FB42'
$EngineHash = '3843D81A8280096B0DE3C750EEBF15507E374C250DC551CBF07E7BE7ACC1E2BA'
$GameProcess = 'RaccoonGame-Win64-Shipping'
$ModSource = $PSScriptRoot

function Assert-FileHash([string]$Path, [string]$Expected) {
    if (!(Test-Path -LiteralPath $Path -PathType Leaf) -or
        (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -ne $Expected) {
        throw "SHA-256 mismatch or missing file at $Path. No replacement will be attempted."
    }
}

function Find-SteamGame([string]$SteamRoot) {
    if (!$SteamRoot) {
        $SteamRoot = (Get-ItemProperty -LiteralPath 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
    }
    if (!$SteamRoot) { throw 'Steam was not found. Open Steam and sign in first.' }
    $libraries = @($SteamRoot)
    $vdf = Join-Path $SteamRoot 'steamapps/libraryfolders.vdf'
    if (Test-Path -LiteralPath $vdf -PathType Leaf) {
        foreach ($line in [IO.File]::ReadAllLines($vdf)) {
            if ($line -match '^\s*"(?:path|\d+)"\s+"([^"]+)"') {
                $libraries += $Matches[1].Replace('\\','\')
            }
        }
    }

    $found = @{}
    foreach ($library in $libraries) {
        $manifest = Join-Path $library 'steamapps/appmanifest_2870790.acf'
        if (!(Test-Path -LiteralPath $manifest -PathType Leaf)) { continue }
        $text = [IO.File]::ReadAllText($manifest)
        if ($text -notmatch '(?im)^\s*"appid"\s+"2870790"') { continue }
        if ($text -notmatch '(?im)^\s*"installdir"\s+"([^"/\\:]+)"') { continue }
        $folder = $Matches[1]
        if ($folder -ne 'Dumpster Gang') { continue }
        $bin = Join-Path $library "steamapps/common/$folder/RaccoonGame/Binaries/Win64"
        if (!(Test-Path -LiteralPath "$bin/$GameProcess.exe" -PathType Leaf)) { continue }
        $bin = (Resolve-Path -LiteralPath $bin).ProviderPath
        $build = if ($text -match '(?im)^\s*"buildid"\s+"(\d+)"') { $Matches[1] } else { 'unknown' }
        $flags = if ($text -match '(?im)^\s*"StateFlags"\s+"(\d+)"') { $Matches[1] } else { 'unknown' }
        $found[$bin] = [pscustomobject]@{ Bin = $bin; Build = $build; Flags = $flags }
    }
    if ($found.Count -ne 1) {
        throw 'Expected one installed Steam copy of Dumpster Gang. Check Steam > Settings > Storage.'
    }
    return @($found.Values)[0]
}

function Assert-Compatible($Game) {
    if ($Game.Build -ne $SupportedBuild) {
        throw "Steam build $($Game.Build) detected. This release supports only build $SupportedBuild."
    }
    if ($Game.Flags -ne '4') { throw 'Steam has a pending change. Finish any updates and close the game.' }
    if ($Game.Bin -match '[^\x20-\x7E]') {
        throw 'This alpha requires a Steam game path containing only ASCII characters for the Lua input reader.'
    }
}

function Assert-GameClosed {
    if (Get-Process -Name 'RaccoonGame*','DumpsterGang*' -ErrorAction SilentlyContinue) {
        throw 'Close Dumpster Gang before continuing.'
    }
}

function Assert-Clean([string]$Bin) {
    foreach ($name in 'dwmapi.dll','ue4ss','.CouchPair-session') {
        if (Test-Path -LiteralPath "$Bin/$name") {
            throw "Found $name in Win64. If a CouchPair session was interrupted, use Restore Original.cmd. Leave unrelated mods in place."
        }
    }
}

function Get-LoaderArchive([string]$Data) {
    $cache = Join-Path $Data 'Cache'
    $archive = Join-Path $cache 'UE4SS_v4.0.0.zip'
    if (!(Test-Path -LiteralPath $archive)) {
        Write-Host "CouchPair needs the third-party UE4SS v4.0.0 loader from $LoaderURL"
        Write-Host "You can also put the official ZIP at $archive"
        if ((Read-Host 'Download it now? [y/N]') -notin 'y','yes') { throw 'Download cancelled.' }
        $null = [IO.Directory]::CreateDirectory($cache)
        $part = "$archive.$([guid]::NewGuid()).part"
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            Invoke-WebRequest -UseBasicParsing -Uri $LoaderURL -OutFile $part
            Assert-FileHash $part $ArchiveHash
            [IO.File]::Move($part, $archive)
        } finally {
            if ([IO.File]::Exists($part)) { [IO.File]::Delete($part) }
        }
    }
    Assert-FileHash $archive $ArchiveHash
    return $archive
}

function Backup-Game([string]$Saved, [string]$Data) {
    $backup = Join-Path $Data ('Backups/' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
    foreach ($dir in 'SaveGames','Config') {
        $source = Join-Path $Saved $dir
        if (Test-Path -LiteralPath $source -PathType Container) {
            $null = [IO.Directory]::CreateDirectory($backup)
            Copy-Item -LiteralPath $source -Destination (Join-Path $backup $dir) -Recurse -Force
        }
    }
    if (Test-Path -LiteralPath $backup) { Write-Host "Backed up saves and settings to $backup" }
}

# Build an inactive directory on the game's own volume. No loader is active
# until the final file move. Directory.Move and File.Move refuse overwrites.
function New-Session([string]$Bin, [string]$Archive) {
    Assert-Clean $Bin
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $token = [guid]::NewGuid().ToString('N')
    $temp = Join-Path $Bin ".CouchPair-stage-$token"
    $session = Join-Path $Bin '.CouchPair-session'
    $null = [IO.Directory]::CreateDirectory($temp)
    try {
        # Verify the same private copy that is about to be extracted.
        [IO.File]::Copy($Archive, "$temp/loader.zip")
        Assert-FileHash "$temp/loader.zip" $ArchiveHash
        [IO.Compression.ZipFile]::ExtractToDirectory("$temp/loader.zip", $temp)
        [IO.File]::Delete("$temp/loader.zip")
        Assert-FileHash "$temp/dwmapi.dll" $ProxyHash
        Assert-FileHash "$temp/ue4ss/UE4SS.dll" $EngineHash

        $mods = "$temp/ue4ss/Mods"
        $active = @([IO.File]::ReadAllLines("$ModSource/mods.txt") | Where-Object { $_ -match ':\s*1\s*$' })
        if ($active.Count -ne 1 -or $active[0] -cne 'CouchPair : 1') { throw 'Unexpected mod list.' }
        [IO.File]::Copy("$ModSource/mods.txt", "$mods/mods.txt", $true)
        $null = [IO.Directory]::CreateDirectory("$mods/CouchPair/Scripts")
        $script = [IO.File]::ReadAllText("$ModSource/main.lua")
        $pads = (Join-Path $Bin 'ue4ss/Mods/CouchPair/pads.bin').Replace('\','/')
        if (!$script.Contains('@COUCHPAIR_PAD_FILE@') -or $pads -match '["\r\n]') { throw 'Cannot set reader path.' }
        [IO.File]::WriteAllText("$mods/CouchPair/Scripts/main.lua", $script.Replace('@COUCHPAIR_PAD_FILE@', $pads))

        [IO.File]::WriteAllText("$temp/id", $token)
        [IO.File]::WriteAllText("$temp/ue4ss/CouchPair-session.txt", $token)
        $files = foreach ($file in Get-ChildItem -LiteralPath "$temp/ue4ss" -File -Recurse -Force) {
            [pscustomobject]@{
                Path = $file.FullName.Substring($temp.Length + 1).Replace('\','/')
                Hash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
            }
        }
        [IO.File]::WriteAllText("$temp/files.json", (ConvertTo-Json -InputObject $files))
        [IO.Directory]::Move($temp, $session)
    } finally {
        if ([IO.Directory]::Exists($temp)) { [IO.Directory]::Delete($temp, $true) }
    }
    return $session
}

function Enable-Session([string]$Bin) {
    $session = Join-Path $Bin '.CouchPair-session'
    if ((Test-Path -LiteralPath "$Bin/ue4ss") -or (Test-Path -LiteralPath "$Bin/dwmapi.dll")) {
        throw 'A different loader appeared during setup. Stopped.'
    }
    [IO.Directory]::Move("$session/ue4ss", "$Bin/ue4ss")
    [IO.File]::Move("$session/dwmapi.dll", "$Bin/dwmapi.dll")
}

# Recurse only into ordinary directories. Keep unknown, changed and linked
# files in an inactive directory instead of deleting a user's additions.
function Clear-SessionFiles([string]$Root, [string]$Folder, [hashtable]$Owned) {
    foreach ($item in Get-ChildItem -LiteralPath $Folder -Force) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        if ($item.PSIsContainer) {
            Clear-SessionFiles $Root $item.FullName $Owned
            if (![IO.Directory]::GetFileSystemEntries($item.FullName).Length) {
                [IO.Directory]::Delete($item.FullName)
            }
        } else {
            $name = $item.FullName.Substring($Root.Length + 1).Replace('\','/')
            if (($name -eq 'ue4ss/Mods/CouchPair/pads.bin' -and $item.Length -eq 36) -or
                ($Owned.ContainsKey($name) -and (Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash -eq $Owned[$name])) {
                [IO.File]::Delete($item.FullName)
            }
        }
    }
}

function Disable-Session([string]$Bin, [string]$Data) {
    Assert-GameClosed
    $session = Join-Path $Bin '.CouchPair-session'
    if (!(Test-Path -LiteralPath $session)) { Assert-Clean $Bin; return }
    foreach ($path in $session, "$session/id", "$session/files.json", "$session/ue4ss",
                       "$Bin/ue4ss", "$Bin/ue4ss/CouchPair-session.txt", "$Bin/dwmapi.dll") {
        if ((Test-Path -LiteralPath $path) -and
            ((Get-Item -LiteralPath $path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Unexpected link at $path. Manual inspection required."
        }
    }
    $token = [IO.File]::ReadAllText("$session/id")
    if ($token -cnotmatch '^[a-f0-9]{32}$') { throw 'Invalid session marker.' }
    $owned = @{}
    foreach ($entry in (ConvertFrom-Json -InputObject ([IO.File]::ReadAllText("$session/files.json")))) {
        $owned[$entry.Path] = $entry.Hash
    }
    if (Test-Path -LiteralPath "$Bin/ue4ss") {
        if ((Test-Path -LiteralPath "$session/ue4ss") -or
            [IO.File]::ReadAllText("$Bin/ue4ss/CouchPair-session.txt") -cne $token) {
            throw 'Loader ownership could not be verified. No changes made.'
        }
        if (Test-Path -LiteralPath "$Bin/dwmapi.dll") {
            if (Test-Path -LiteralPath "$session/dwmapi.dll") { throw 'Unexpected additional loader.' }
            Assert-FileHash "$Bin/dwmapi.dll" $ProxyHash
            [IO.File]::Move("$Bin/dwmapi.dll", "$session/dwmapi.dll")
        }
        [IO.Directory]::Move("$Bin/ue4ss", "$session/ue4ss")
    }
    if (Test-Path -LiteralPath "$Bin/dwmapi.dll") { throw 'Unowned loader found. Inspect Win64 before playing.' }

    # Detach the journal before housekeeping. An interrupted cleanup can
    # now leave only inert files, never a partial active installation.
    $retired = Join-Path $Bin ".CouchPair-closed-$token"
    [IO.Directory]::Move($session, $retired)
    $owned['dwmapi.dll'] = $ProxyHash
    [IO.File]::Delete("$retired/id")
    [IO.File]::Delete("$retired/files.json")
    $log = "$retired/ue4ss/UE4SS.log"
    if ((Test-Path -LiteralPath $log -PathType Leaf) -and
        !((Get-Item -LiteralPath $log -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        $null = [IO.Directory]::CreateDirectory("$Data/Logs")
        [IO.File]::Copy($log, "$Data/Logs/$token.log")
        [IO.File]::Delete($log)
    }
    Clear-SessionFiles $retired $retired $owned
    if ([IO.Directory]::GetFileSystemEntries($retired).Length) {
        Write-Warning "Kept changed or additional files in $retired"
    } else {
        [IO.Directory]::Delete($retired)
    }
    Assert-Clean $Bin
}
