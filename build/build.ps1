param(
    [switch]$SkipSteamPublish
)

$ErrorActionPreference = 'Stop'
$projectRoot = Resolve-Path (Join-Path $PSScriptRoot '..')
$godotBin = 'godot-mono'
$presets = @('Windows Desktop', 'Linux', 'macOS')
$macExportStage = $null

Push-Location $projectRoot
try {
    & $godotBin --headless --path . -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://src -c --ignoreHeadlessMode
    if ($LASTEXITCODE -ne 0) {
        throw "GdUnit4 tests failed with exit code $LASTEXITCODE."
    }

    foreach ($preset in $presets) {
        if ($preset -eq 'macOS') {
            $macExportStage = Join-Path ([System.IO.Path]::GetTempPath()) "marble-game-3-$([guid]::NewGuid().ToString('N'))"
            New-Item -ItemType Directory -Path $macExportStage | Out-Null
            $stagedApp = Join-Path $macExportStage 'marblegame.app'
            & $godotBin --headless --path . --export-release $preset $stagedApp
        }
        else {
            & $godotBin --headless --path . --export-release $preset
        }
        if ($LASTEXITCODE -ne 0) {
            throw "Godot export failed for preset '$preset' with exit code $LASTEXITCODE."
        }

        if ($preset -eq 'macOS') {
            $macExportDirectory = Join-Path $projectRoot 'build\godot\exports\macOS'
            $stagedCommand = Join-Path $macExportStage 'marblegame.command'
            New-Item -ItemType Directory -Path $macExportDirectory -Force | Out-Null

            $macApp = Join-Path $macExportDirectory 'marblegame.app'
            $macCommand = Join-Path $macExportDirectory 'marblegame.command'
            if (Test-Path -LiteralPath $macApp) {
                Remove-Item -LiteralPath $macApp -Recurse -Force
            }
            if (Test-Path -LiteralPath $macCommand) {
                Remove-Item -LiteralPath $macCommand -Force
            }

            Move-Item -LiteralPath $stagedApp -Destination $macExportDirectory
            Move-Item -LiteralPath $stagedCommand -Destination $macExportDirectory
            Remove-Item -LiteralPath $macExportStage -Recurse -Force
            $macExportStage = $null
        }
    }

    if (-not $SkipSteamPublish) {
        if (-not $env:STEAMCMD) {
            throw 'Set STEAMCMD to the SteamCMD executable before publishing.'
        }

        $steamCmd = $env:STEAMCMD
        if ($steamCmd -match '^/([A-Za-z])/(.+)$') {
            $steamCmd = "$($matches[1].ToUpperInvariant()):\$($matches[2].Replace('/', '\'))"
        }
        if (-not (Test-Path -LiteralPath $steamCmd -PathType Leaf)) {
            throw "SteamCMD executable not found at '$steamCmd'."
        }

        $buildNumberFile = Join-Path $projectRoot 'build_number.txt'
        $buildNumber = [int](Get-Content $buildNumberFile -Raw)
        Set-Content -Path $buildNumberFile -Value ($buildNumber + 1) -Encoding Ascii

        $appVdf = Join-Path $projectRoot 'build\steam\playtest_app.vdf'
        & $steamCmd +login marble_game_developer +run_app_build $appVdf +quit
        if ($LASTEXITCODE -ne 0) {
            throw "SteamCMD upload failed with exit code $LASTEXITCODE."
        }
    }
}
finally {
    if ($macExportStage -and (Test-Path -LiteralPath $macExportStage)) {
        Remove-Item -LiteralPath $macExportStage -Recurse -Force
    }
    Pop-Location
}