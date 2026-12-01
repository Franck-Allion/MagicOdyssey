[CmdletBinding()]
param([string]$Mode = '1280x720', [string]$ReviewDir = 'build/windows/p010')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
# Share the established Win32 declarations and foreground safety contract.
$existingHarness = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'playtest_windows.ps1') -Raw
$declarations = [regex]::Match($existingHarness, "(?s)Add-Type @'\r?\n(.*?)\r?\n'@").Groups[1].Value
Add-Type -TypeDefinition $declarations
[PreviewDesktop]::SetProcessDPIAware() | Out-Null
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$outDir = Join-Path $repoRoot $ReviewDir
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$testDir = Join-Path $env:TEMP ('MagicOdyssey-p010-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $testDir | Out-Null
$testExe = Join-Path $testDir 'MagicOdyssey.exe'
Copy-Item -LiteralPath (Join-Path $repoRoot 'build/windows/MagicOdyssey.exe') -Destination $testExe
$logPath = Join-Path $outDir "desktop-$Mode.log"
$start = New-Object System.Diagnostics.ProcessStartInfo
$start.FileName = $testExe
$start.WorkingDirectory = $testDir
$start.UseShellExecute = $true
$start.Arguments = '--log-file "' + $logPath + '" -- --preview-inspector=full --preview-cards=mixed --preview-hand=10 --preview-slots --preview-utility'
if ($Mode -ne 'default') { $start.Arguments += " --preview-size=$Mode" }
$process = [System.Diagnostics.Process]::Start($start)
try {
    $deadline = [DateTime]::UtcNow.AddSeconds(30)
    while ([DateTime]::UtcNow -lt $deadline -and -not $process.HasExited) {
        if ((Test-Path $logPath) -and (Select-String -LiteralPath $logPath -SimpleMatch 'COMBAT_PREVIEW_READY' -Quiet)) { break }
        Start-Sleep -Milliseconds 200
    }
    if (-not (Select-String -LiteralPath $logPath -SimpleMatch 'INSPECTOR_REVIEW_READY' -Quiet)) { throw 'Inspection preview did not initialize' }
    $process.Refresh()
    [PreviewDesktop]::SetForegroundWindow($process.MainWindowHandle) | Out-Null
    Start-Sleep -Milliseconds 400
    $rect = New-Object PreviewDesktop+Rect
    $point = New-Object PreviewDesktop+Point
    [PreviewDesktop]::GetClientRect($process.MainWindowHandle, [ref]$rect) | Out-Null
    [PreviewDesktop]::ClientToScreen($process.MainWindowHandle, [ref]$point) | Out-Null
    $width = $rect.Right - $rect.Left
    $height = $rect.Bottom - $rect.Top
    if ([PreviewDesktop]::GetForegroundWindow() -ne $process.MainWindowHandle) {
        [PreviewDesktop]::SetWindowPos($process.MainWindowHandle, [IntPtr](-1), 0,0,0,0,0x0053) | Out-Null
        Start-Sleep -Milliseconds 250
        $focus = New-Object PreviewDesktop+Point
        $focus.X = $point.X + [int]($width * 0.5)
        $focus.Y = $point.Y + 40
        if ([PreviewDesktop]::GetAncestor([PreviewDesktop]::WindowFromPoint($focus),2) -ne $process.MainWindowHandle) { throw 'Test window occluded; refusing OS input' }
        [PreviewDesktop]::SetCursorPos($focus.X,$focus.Y) | Out-Null
        [PreviewDesktop]::mouse_event(2,0,0,0,[UIntPtr]::Zero)
        [PreviewDesktop]::mouse_event(4,0,0,0,[UIntPtr]::Zero)
    }
    $guard = {
        $foreground = [PreviewDesktop]::GetForegroundWindow()
        [uint32]$foregroundProcess = 0
        [PreviewDesktop]::GetWindowThreadProcessId($foreground,[ref]$foregroundProcess) | Out-Null
        if ($foregroundProcess -ne $process.Id) { throw "Foreground lost to PID $foregroundProcess; refusing OS input" }
    }
    & $guard
    if ($Mode -ne 'default' -and "${width}x${height}" -ne $Mode) { throw 'Incorrect client size' }
    $scale = [Math]::Min($width/1920.0,$height/1080.0)
    $offsetX = ($width-1920*$scale)*0.5
    $offsetY = ($height-1080*$scale)*0.5
    $move = {
        param([double]$x,[double]$y)
        & $guard
        [PreviewDesktop]::SetCursorPos($point.X+[int]($offsetX+$x*$scale),$point.Y+[int]($offsetY+$y*$scale)) | Out-Null
    }
    $click = {
        param([double]$x,[double]$y,[switch]$Right)
        & $move $x $y
        Start-Sleep -Milliseconds 80
        & $guard
        [PreviewDesktop]::mouse_event($(if($Right){8}else{2}),0,0,0,[UIntPtr]::Zero)
        Start-Sleep -Milliseconds 50
        & $move $x $y
        [PreviewDesktop]::mouse_event($(if($Right){16}else{4}),0,0,0,[UIntPtr]::Zero)
        Start-Sleep -Milliseconds 250
    }
    $capture = {
        param([string]$name)
        & $guard
        $bitmap = New-Object System.Drawing.Bitmap($width,$height)
        $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
        try {
            $graphics.CopyFromScreen($point.X,$point.Y,0,0,$bitmap.Size)
            $bitmap.Save((Join-Path $outDir "$Mode-$name.png"))
        } finally { $graphics.Dispose(); $bitmap.Dispose() }
    }
    $expect = {
        param([string]$event)
        if (-not (Select-String -LiteralPath $logPath -SimpleMatch $event -Quiet)) { throw "Missing event $event" }
    }
    $escape = {
        & $guard
        [PreviewDesktop]::keybd_event(0x1B,0,0,[UIntPtr]::Zero)
        [PreviewDesktop]::keybd_event(0x1B,0,2,[UIntPtr]::Zero)
        Start-Sleep -Milliseconds 200
    }
    & $capture 'closed'
    & $move 561 282
    Start-Sleep -Milliseconds 200
    & $expect 'INSPECTION_TOOLTIP inspection_00'
    & $capture 'tooltip'
    & $click 561 282
    & $expect 'INSPECTOR_OPEN inspection_00'
    & $capture 'unmodified'
    & $click 561 418
    & $expect 'INSPECTOR_OPEN inspection_06'
    & $capture 'buffed'
    & $click 1320 138
    & $expect 'INSPECTOR_REFRESH inspection_06'
    & $capture 'refreshed'
    $slotClicks = @(Select-String -LiteralPath $logPath -Pattern '^SLOT_CLICK ').Count
    & $click 1100 418
    if (@(Select-String -LiteralPath $logPath -Pattern '^SLOT_CLICK ').Count -ne $slotClicks) { throw 'Inspector click leaked to battlefield' }
    & $move 1400 760
    & $guard
    [PreviewDesktop]::mouse_event(0x800,0,0,-12000,[UIntPtr]::Zero)
    Start-Sleep -Milliseconds 400
    & $expect 'INSPECTOR_SCROLL '
    & $capture 'scrolled-effects'
    foreach ($source in @('runic_blade_01','bastion_armor_01')) {
        & $move 1400 760
        & $guard
        [PreviewDesktop]::mouse_event(0x800,0,0,12000,[UIntPtr]::Zero)
        Start-Sleep -Milliseconds 150
        $found = $false
        for ($step = 0; $step -lt 24; $step++) {
            $beforeMatches = @(Select-String -LiteralPath $logPath -Pattern ("^INSPECTOR_ATTACHMENT " + $source + " ")).Count
            & $guard
            [PreviewDesktop]::mouse_event(0x800,0,0,-120,[UIntPtr]::Zero)
            Start-Sleep -Milliseconds 100
            $matchesForSource = @(Select-String -LiteralPath $logPath -Pattern ("^INSPECTOR_ATTACHMENT " + $source + " "))
            if ($matchesForSource.Count -gt $beforeMatches) {
                $parts = $matchesForSource[-1].Line.Split(' ')
                # Telemetry is in the same logical reference space at fixed 16:9 modes.
                $logicalExtraX = ($width / $scale - 1920) * 0.5
                & $capture ($source + '-button')
                & $click ([double]$parts[2] - $logicalExtraX) ([double]$parts[3])
                & $expect ("INSPECTOR_OPEN " + $source)
                & $capture $source
                & $click 1400 138
                $latestInspection = (Select-String -LiteralPath $logPath -Pattern '^INSPECTOR_OPEN ' | Select-Object -Last 1).Line
                if ($latestInspection -ne 'INSPECTOR_OPEN inspection_06') { throw 'Back did not restore the original creature' }
                $found = $true
                break
            }
        }
        if (-not $found) { throw "Attached equipment not exposed by native scrolling: $source" }
    }
    & $click 1520 138
    if ($process.HasExited) { throw 'Close button exited the preview' }
    & $expect 'INSPECTOR_CLOSED'
    foreach ($target in @(@(501,1,'spell'),@(616,2,'weapon'),@(961,5,'protection'))) {
        & $move 960 500
        Start-Sleep -Milliseconds 250
        & $move $target[0] 880
        Start-Sleep -Milliseconds 300
        & $click $target[0] 880 -Right
        & $expect ("INSPECTOR_OPEN hand_" + $target[1])
        & $capture $target[2]
        & $escape
        if ($process.HasExited) { throw 'ESC incorrectly exited nested review' }
    }
    & $move 1760 915.73
    & $click 1760 915.73
    & $expect 'UTILITY_PREVIEW_ACTIVATED'
    & $guard
    [PreviewDesktop]::keybd_event(0x20,0,0,[UIntPtr]::Zero)
    [PreviewDesktop]::keybd_event(0x20,0,2,[UIntPtr]::Zero)
    Start-Sleep -Milliseconds 200
    if (@(Select-String -LiteralPath $logPath -Pattern '^UTILITY_PREVIEW_ACTIVATED$').Count -ne 2) { throw 'End Turn keyboard activation missing' }
    & $escape
    if (-not $process.WaitForExit(5000)) { throw 'Final ESC did not exit' }
    if ($process.ExitCode -ne 0) { throw "Exit $($process.ExitCode)" }
    Write-Output "PASS $Mode client ${width}x${height}: OS hover, creature switch, refresh, scrolling, hand categories, input isolation, End Turn mouse/Space, ESC close then exit 0"
} finally {
    if (-not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
    $process.Dispose()
}


