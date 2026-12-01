[CmdletBinding()]
param([ValidateSet('default', '1920x1080', '1280x720')][string]$Mode = '1280x720',
    [string]$ReviewDir = 'build/p010-r01/windows')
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
Remove-Item -LiteralPath $logPath -ErrorAction SilentlyContinue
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
        $target = New-Object PreviewDesktop+Point
        $target.X = $point.X+[int]($offsetX+$x*$scale)
        $target.Y = $point.Y+[int]($offsetY+$y*$scale)
        if ([PreviewDesktop]::GetAncestor([PreviewDesktop]::WindowFromPoint($target),2) -ne $process.MainWindowHandle) {
            throw "Test point $x,$y occluded; refusing OS input"
        }
        [PreviewDesktop]::SetCursorPos($target.X,$target.Y) | Out-Null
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
    $count = {
        param([string]$pattern)
        @(Select-String -LiteralPath $logPath -Pattern $pattern).Count
    }
    $escape = {
        & $guard
        [PreviewDesktop]::keybd_event(0x1B,0,0,[UIntPtr]::Zero)
        [PreviewDesktop]::keybd_event(0x1B,0,2,[UIntPtr]::Zero)
        Start-Sleep -Milliseconds 200
    }
    & $move 561 282
    Start-Sleep -Milliseconds 200
    & $expect 'INSPECTION_TOOLTIP inspection_00'
    & $capture 'tooltip'
    & $click 561 282
    & $expect 'INSPECTOR_OPEN inspection_00'
    & $click 561 418
    & $expect 'INSPECTOR_OPEN inspection_06'
    $slotClicks = @(Select-String -LiteralPath $logPath -Pattern '^SLOT_CLICK ').Count
    & $click 1100 418
    if (@(Select-String -LiteralPath $logPath -Pattern '^SLOT_CLICK ').Count -ne $slotClicks) { throw 'Inspector click leaked to battlefield' }
    & $move 1400 760
    & $guard
    [PreviewDesktop]::mouse_event(0x800,0,0,-12000,[UIntPtr]::Zero)
    Start-Sleep -Milliseconds 400
    $lastScroll = (Select-String -LiteralPath $logPath -Pattern '^INSPECTOR_SCROLL [1-9][0-9]*$' | Select-Object -Last 1).Line
    if (-not $lastScroll) { throw 'Mouse wheel did not scroll the audit' }
    & $click 1320 138
    & $expect 'INSPECTOR_REFRESH inspection_06'
    $scrollAfterRefresh = (Select-String -LiteralPath $logPath -Pattern '^INSPECTOR_SCROLL ' | Select-Object -Last 1).Line
    if ($scrollAfterRefresh -ne $lastScroll) { throw 'Refresh lost the scroll position' }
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
                $logicalExtra = @(($offsetX / $scale), ($offsetY / $scale))
                & $click ([double]$parts[2] - $logicalExtra[0]) ([double]$parts[3] - $logicalExtra[1])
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
    # Positive control at the exact battlefield point covered by the raised card.
    $closedCount = & $count '^INSPECTOR_CLOSED$'
    $raisedX = if ($Mode -eq 'default') { 904 } else { 921 }
    & $move $raisedX 582
    Start-Sleep -Milliseconds 250
    $tooltipCount = & $count '^INSPECTION_TOOLTIP '
    if ($tooltipCount -lt 2) { throw 'Covered Creature did not show a tactical tooltip before raising the hand' }
    & $move 904 880
    Start-Sleep -Milliseconds 400
    & $move $raisedX 582
    Start-Sleep -Milliseconds 250
    $handTarget = (Select-String -LiteralPath $logPath -Pattern '^SLOT_REVIEW_HAND ' | Select-Object -Last 1).Line
    if ($handTarget -ne 'SLOT_REVIEW_HAND 4') { throw "Raised card lost pointer ownership: $handTarget" }
    $slotClicks = & $count '^SLOT_CLICK '
    $openedCount = & $count '^INSPECTOR_OPEN '
    & $click $raisedX 582
    if ((& $count '^SLOT_CLICK ') -ne $slotClicks -or (& $count '^INSPECTOR_OPEN ') -ne $openedCount -or
        (& $count '^INSPECTION_TOOLTIP ') -ne $tooltipCount) { throw 'Raised card leaked battlefield input or tooltip' }
    & $capture 'raised-hand'
    & $click $raisedX 582 -Right
    & $expect 'INSPECTOR_OPEN hand_4'
    & $escape
    $closedCount++
    if ($process.HasExited -or (& $count '^INSPECTOR_CLOSED$') -ne $closedCount) { throw 'ESC did not close the raised hand inspector' }
    foreach ($target in @(@(501,1,'spell'),@(616,2,'weapon'),@(961,5,'protection'))) {
        & $move 960 500
        Start-Sleep -Milliseconds 250
        & $move $target[0] 880
        Start-Sleep -Milliseconds 300
        & $click $target[0] 880 -Right
        & $expect ("INSPECTOR_OPEN hand_" + $target[1])
        if ($target[1] -eq 1) { & $capture $target[2] }
        & $escape
        $closedCount++
        if ($process.HasExited -or (& $count '^INSPECTOR_CLOSED$') -ne $closedCount) { throw 'ESC did not close hand inspection' }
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
    Write-Output "PASS $Mode client ${width}x${height}: OS tooltip and Creature switch, scroll/refresh retention, both attachments and Back, raised-hand isolation and right-click, Spell/Weapon/Protection, End Turn mouse/Space, ESC close then exit 0"
} finally {
    if (-not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
    $process.Dispose()
}


