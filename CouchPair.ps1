#requires -Version 5.1
[CmdletBinding()]
param(
    [ValidateSet('Play','Restore','Check')][string]$Mode = 'Check',
    [string]$SteamRoot
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/CouchPair/Setup.ps1"

try {
    $game = Find-SteamGame $SteamRoot
    $data = Join-Path $env:LOCALAPPDATA 'CouchPair'
    $bin = $game.Bin
    Write-Host "Dumpster Gang build $($game.Build) in $bin"
    Assert-GameClosed

    # Restore must still work when Steam has updated the game.
    if ($Mode -eq 'Restore') {
        Disable-Session $bin $data
        Write-Host 'CouchPair is off.'
        return
    }

    Assert-Compatible $game
    Assert-Clean $bin
    Add-Type -TypeDefinition ([IO.File]::ReadAllText("$PSScriptRoot/CouchPair/CouchPads.cs"))
    if ($Mode -eq 'Check') {
        Write-Host 'Supported game build, clean loader paths, and controller reader compiled.'
        return
    }
    if (!(Get-Process -Name steam -ErrorAction SilentlyContinue)) { throw 'Open Steam first.' }
    Write-Host 'Use Play Solo only. Keep this window open until the game exits.'
    $archive = Get-LoaderArchive $data
    Backup-Game (Join-Path $env:LOCALAPPDATA 'RaccoonGame/Saved') $data
    Assert-GameClosed
    $current = Find-SteamGame $SteamRoot
    Assert-Compatible $current
    if ($current.Bin -ne $bin) { throw 'Steam library changed during setup.' }
    $null = New-Session $bin $archive
    try {
        Enable-Session $bin
        Write-Host 'Choose Play Solo. Exit the burrow, walk away, then press Ctrl+Y.'
        Write-Host 'When the screen splits, press A on the second controller.'
        Start-Process 'steam://rungameid/2870790'
        $deadline = (Get-Date).AddMinutes(3)
        do {
            Start-Sleep -Milliseconds 500
            $process = Get-Process -Name $GameProcess -ErrorAction SilentlyContinue | Select-Object -First 1
            if ((Get-Date) -gt $deadline) { throw 'Steam launch timed out.' }
        } until ($process)
        if ($process.Path -ne (Join-Path $bin "$GameProcess.exe")) { throw 'Unexpected game executable path.' }
        Write-Host 'Controller reader running. Return to the game window.'
        [CouchPads]::Run((Join-Path $bin 'ue4ss/Mods/CouchPair/pads.bin'), $process.Id)
        while (Get-Process -Name 'RaccoonGame*','DumpsterGang*' -ErrorAction SilentlyContinue) {
            Start-Sleep -Seconds 1
        }
    } finally {
        Disable-Session $bin $data
        Write-Host 'CouchPair is off.'
    }
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    Write-Host 'If a session was interrupted, close the game and run Restore Original.cmd before playing online.'
    exit 1
}
