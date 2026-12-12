# Tells the ESP board that the cabinet PC is on, and which MAME game is running.
# One program replaces the batch files + SerialSend: only one process uses the COM port.
# Written for PowerShell 2.0 (Windows 7) syntax.
# STATUS: not yet tested on the cabinet or with a real serial port.
#
# Lines sent (9600 8N1):  "#ON"                      every 5 s
#                         "<short_name>;<title>"     on change, and every 30 s
#                         "nothing_ingame;rom_selection" when no game is running
param(
    [string]$Port = 'COM3',
    [int]$Baud = 9600,
    [string[]]$ProcessName = @('mame64.exe', 'mame.exe'),
    # Optional: output of "mame64.exe -listfull > games.txt". Improves detection, adds titles.
    [string]$GameList = '',
    # Print the lines instead of opening the serial port.
    [switch]$DryRun,
    # Stop after this many seconds (0 = run forever). For tests.
    [int]$Seconds = 0
)

$titles = @{}
if ($GameList -ne '') {
    if (Test-Path $GameList) {
        foreach ($row in (Get-Content $GameList)) {
            if ($row -match '^(\S+)\s+"(.*)"\s*$') { $titles[$matches[1]] = $matches[2] }
        }
    } else {
        Write-Warning "Game list not found: $GameList"
    }
}

# MAME options that take a value: the word after them is not the game name.
$valueOptions = '-rompath', '-cfg_directory', '-inipath', '-nvram_directory', '-video',
    '-screen', '-resolution', '-aspect', '-sound', '-samplerate', '-ctrlr', '-snapshot_directory'

function Get-GameName([string]$commandLine) {
    $words = @([regex]::Matches($commandLine, '"[^"]*"|\S+') | ForEach-Object { $_.Value.Trim('"') })
    for ($i = 1; $i -lt $words.Count; $i++) {
        $word = $words[$i]
        if ($word -notmatch '^[a-z0-9_]{1,20}$') { continue }
        if ($valueOptions -contains $words[$i - 1]) { continue }
        if ($titles.Count -gt 0 -and -not $titles.ContainsKey($word)) { continue }
        return $word
    }
    return $null
}

function Get-RunningGame {
    foreach ($exe in $ProcessName) {
        $process = Get-WmiObject Win32_Process -Filter "Name='$exe'" | Select-Object -First 1
        if ($process -and $process.CommandLine) { return Get-GameName $process.CommandLine }
    }
    return $null
}

$script:serial = $null

function Send-Line([string]$text) {
    if ($DryRun) { Write-Output ("{0:HH:mm:ss} {1}" -f (Get-Date), $text); return }
    try {
        if (-not $script:serial) {
            $script:serial = New-Object System.IO.Ports.SerialPort $Port, $Baud
            # Keep DTR/RTS low so that opening the port does not reset anything.
            $script:serial.DtrEnable = $false
            $script:serial.RtsEnable = $false
            $script:serial.WriteTimeout = 1000
            $script:serial.Open()
        }
        $script:serial.Write("$text`r`n")
    } catch {
        # Adapter unplugged or port busy: drop it and reopen on the next line.
        if ($script:serial) { $script:serial.Dispose(); $script:serial = $null }
    }
}

$start = Get-Date
$lastBeat = [DateTime]::MinValue
$lastSent = [DateTime]::MinValue
$lastLine = ''

while ($Seconds -eq 0 -or ((Get-Date) - $start).TotalSeconds -lt $Seconds) {
    $now = Get-Date
    if (($now - $lastBeat).TotalSeconds -ge 5) {
        Send-Line '#ON'
        $lastBeat = $now
    }

    $game = Get-RunningGame
    if ($game) {
        $title = $titles[$game]
        if (-not $title) { $title = $game }
        $line = "$game;$title"
    } else {
        $line = 'nothing_ingame;rom_selection'
    }

    # Repeated every 30 s so that a restarted board learns the game again.
    if ($line -ne $lastLine -or ($now - $lastSent).TotalSeconds -ge 30) {
        Send-Line $line
        $lastLine = $line
        $lastSent = $now
    }
    Start-Sleep -Seconds 1
}

if ($script:serial) { $script:serial.Dispose() }
