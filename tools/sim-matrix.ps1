#requires -Version 7
<#
.SYNOPSIS
Walks every screen of the widget in the Connect IQ simulator and writes one
contact sheet (PNG) per device and language.

.DESCRIPTION
For each device: builds a simulator binary, restarts the simulator, optionally
logs worst-case drinks, then for each language opens the glance, the four
screens and the menus and screenshots each one.

The script takes over the mouse while it runs (the simulator ignores synthetic
input), so leave the machine alone until it finishes. About 90 seconds per
device and language.

Test builds use a 1000 mg default daily limit so that the intake line shows its
widest value; resources/properties.xml is restored afterwards.

-Demo builds with store.jungle instead (demo/DemoData.mc: two weeks of
believable drinks, the 400 mg default limit), clears the app data before each
language so the drinks are named in that language, and also saves every screen
cropped to the display as an opaque square (a round screen's rows are
extended to the corners in their own colour, as the store shows them), under
<OutDir>\store\<device>-<lang>\ for the store listing. On fenix6 the demo build
takes the simulator down when it seeds (the release build runs fine there);
use vivoactive5.

Known limits: watches without glances (vivoactive4) show the widget as a page of
the widget loop, where paging leaves it, so only the summary and the add menu
are captured there. A press that changes nothing on screen is repeated once; if
a sheet still ends up out of step, rerun that device.

.EXAMPLE
pwsh tools/sim-matrix.ps1 -Devices fr255s,fenix9pro51mm -Langs en,de,fr,fi -Seed

.EXAMPLE
pwsh tools/sim-matrix.ps1 -Devices vivoactive5 -Langs en,cs,fi -Demo
#>
param(
    # Keep vivoactive4 last: the next device loaded after it throws the app and its data away.
    [string[]]$Devices = @('fr255s', 'fenix9pro51mm', 'fenix6', 'vivoactive5', 'vivoactive4'),
    [string[]]$Langs = @('en', 'de', 'fr', 'fi'),
    [string]$OutDir = (Join-Path $PSScriptRoot '..\bin\sim-matrix'),
    [string]$Key = 'D:/Garmin/Key/developer_key',
    # Delete the simulator's app data and log four of the last preset (Pre-Workout, 800 mg)
    # on the first device. The simulator keeps one data file for the app, so the
    # other devices see the same drinks; put a watch with an UP button first.
    [switch]$Seed,
    # Store screenshots: demo data instead of worst-case drinks (see .DESCRIPTION).
    [switch]$Demo,
    # Reuse the binaries from a previous run.
    [switch]$NoBuild
)

# "pwsh -File ... -Langs en,fi" delivers one string; accept that form too.
$Devices = @($Devices | ForEach-Object { $_ -split ',' })
$Langs = @($Langs | ForEach-Object { $_ -split ',' })

. "$PSScriptRoot\sim-lib.ps1"
# monkeydo keeps this script's output pipe open; never leave it behind.
trap { Stop-SimApp; break }
$root = (Resolve-Path "$PSScriptRoot\..").Path
$binDir = Join-Path $root 'bin\sim'
New-Item -ItemType Directory -Force $OutDir, $binDir | Out-Null
$OutDir = (Resolve-Path $OutDir).Path
$langMenu = @{ en = 'English (eng)'; de = 'German (deu)'; fr = 'French (fre)'; fi = 'Finnish (fin)'; cs = 'Czech (ces)' }
$unknown = $Langs | Where-Object { -not $langMenu.ContainsKey($_) }
if ($Demo -and $Seed) { throw '-Demo brings its own drinks; leave out -Seed' }
if ($unknown) { throw "unknown language code: $($unknown -join ', ')" }

if (-not $NoBuild) {
    $props = Join-Path $root 'resources\properties.xml'
    # A run that was killed mid-build leaves the 1000 mg default behind; never build on top of that.
    git -C $root diff --quiet -- resources/properties.xml
    if ($LASTEXITCODE -ne 0) { throw 'resources/properties.xml has uncommitted changes; restore it first (git checkout -- resources/properties.xml)' }
    $orig = Get-Content $props -Raw
    $limit = '<property id="dailyLimit" type="number">400</property>'
    if (-not $orig.Contains($limit)) { throw 'dailyLimit default not found in resources/properties.xml' }
    try {
        # Store screenshots keep the real 400 mg default.
        if (-not $Demo) { Set-Content $props $orig.Replace($limit, $limit.Replace('400', '1000')) -NoNewline }
        $jungle = Join-Path $root ($Demo ? 'store.jungle' : 'monkey.jungle')
        foreach ($d in $Devices) {
            $o = & (Join-Path (Get-SimSdk) 'bin\monkeyc.bat') -f $jungle -d $d -y $Key -o (Join-Path $binDir "$d.prg") 2>&1
            if ($LASTEXITCODE -ne 0 -or -not ($o -match 'BUILD SUCCESSFUL')) { throw "build failed for ${d}: $($o | Select-Object -Last 3)" }
        }
    } finally { Set-Content $props $orig -NoNewline }
}

# The display alone, square and opaque, as the store shows it.
function Save-DisplayCrop([string]$From, [string]$File, $Disp, [bool]$Round) {
    $src = [System.Drawing.Image]::FromFile($From)
    $out = New-Object System.Drawing.Bitmap $Disp.width, $Disp.height, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($out)
    $g.DrawImage($src, (New-Object System.Drawing.Rectangle 0, 0, $Disp.width, $Disp.height),
                 (New-Object System.Drawing.Rectangle $Disp.x, $Disp.y, $Disp.width, $Disp.height), 'Pixel')
    $g.Dispose(); $src.Dispose()
    if ($Round) { Square-RoundDisplay $out }
    $out.Save($File, [System.Drawing.Imaging.ImageFormat]::Png); $out.Dispose()
}

# Outside the circle the simulator shows the bezel; paint each row out to the
# square's edges with that row's most common colour just inside the rim (navy
# background, black menu title, white menu body). The most common colour, not
# the pixel at the rim, so text or a line that touches the rim is not smeared.
function Square-RoundDisplay([System.Drawing.Bitmap]$Bmp) {
    $w = $Bmp.Width; $h = $Bmp.Height; $r = $w / 2.0; $inset = 4
    # Rows whose span is narrower than this are painted whole: the simulator's
    # circle is a little smaller than the display, so the bezel shows through there.
    $minChord = [int]($w / 5)
    # The circle's inner span on each row, $inset pixels in from its anti-aliased rim.
    $span = foreach ($y in 0..($h - 1)) {
        $dy = $y + 0.5 - $h / 2.0
        $half = [Math]::Sqrt([Math]::Max(0, $r * $r - $dy * $dy))
        , @(([int][Math]::Ceiling($r - $half) + $inset), ([int][Math]::Floor($r + $half) - 1 - $inset))
    }
    # 1. Each row's colour: the most common one in a band along the rim, so a chart
    #    filling the middle of the row does not leak out and text at the rim is not smeared.
    $color = New-Object 'int[]' $h; $wide = New-Object 'bool[]' $h
    for ($y = 0; $y -lt $h; $y++) {
        $left, $right = $span[$y]
        if ($right - $left -lt $minChord) { continue }
        $wide[$y] = $true; $count = @{}
        for ($x = $left; $x -lt $left + 16; $x++) { $count[$Bmp.GetPixel($x, $y).ToArgb()]++ }
        for ($x = $right - 15; $x -le $right; $x++) { $count[$Bmp.GetPixel($x, $y).ToArgb()]++ }
        $color[$y] = ($count.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1).Key
    }
    # 2. Majority vote over 13 rows: a stray of a few rows (the edge of a highlight bar,
    #    letters at the rim in several anti-aliased shades) loses; a straight edge such
    #    as the menu title's stays where it is.
    $first = [Array]::IndexOf($wide, $true); $last = [Array]::LastIndexOf($wide, $true)
    $voted = $color.Clone()
    for ($y = $first; $y -le $last; $y++) {
        $count = @{}
        for ($k = [Math]::Max($first, $y - 6); $k -le [Math]::Min($last, $y + 6); $k++) { $count[$color[$k]]++ }
        $best = ($count.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1)
        # A tie keeps the row's own colour, so an edge does not move.
        if ($count[$color[$y]] -lt $best.Value) { $voted[$y] = $best.Key }
    }
    $color = $voted
    # 3. Paint: outside the span on wide rows, the whole row near the top and bottom.
    for ($y = 0; $y -lt $h; $y++) {
        if ($wide[$y]) {
            $c = [System.Drawing.Color]::FromArgb($color[$y]); $left, $right = $span[$y]
            for ($x = 0; $x -lt $left; $x++) { $Bmp.SetPixel($x, $y, $c) }
            for ($x = $right + 1; $x -lt $w; $x++) { $Bmp.SetPixel($x, $y, $c) }
        } else {
            $c = [System.Drawing.Color]::FromArgb($color[($y -lt $first) ? $first : $last])
            for ($x = 0; $x -lt $w; $x++) { $Bmp.SetPixel($x, $y, $c) }
        }
    }
}

function Save-Sheet([string]$File, [string]$Dir, [string[]]$Names, $Disp) {
    $cell = [Math]::Min(300, $Disp.width); $pad = 8; $label = 22; $cols = 5
    $rows = [Math]::Ceiling($Names.Count / $cols)
    $sheet = New-Object System.Drawing.Bitmap ($cols * ($cell + $pad) + $pad), ($rows * ($cell + $label + $pad) + $pad)
    $g = [System.Drawing.Graphics]::FromImage($sheet); $g.Clear([System.Drawing.Color]::FromArgb(40, 40, 40))
    $g.InterpolationMode = 'HighQualityBicubic'
    $font = New-Object System.Drawing.Font 'Segoe UI', 10
    for ($i = 0; $i -lt $Names.Count; $i++) {
        $src = [System.Drawing.Image]::FromFile("$Dir\$($Names[$i]).png")
        $x = $pad + ($i % $cols) * ($cell + $pad); $y = $pad + [Math]::Floor($i / $cols) * ($cell + $label + $pad)
        $g.DrawString($Names[$i], $font, [System.Drawing.Brushes]::White, $x, $y)
        $g.DrawImage($src, (New-Object System.Drawing.Rectangle $x, ($y + $label), $cell, $cell),
                     (New-Object System.Drawing.Rectangle $Disp.x, $Disp.y, $Disp.width, $Disp.height), 'Pixel')
        $src.Dispose()
    }
    $g.Dispose(); $sheet.Save($File); $sheet.Dispose()
}

# Every device's binary is pushed under one name, so they all use one data file.
$runPrg = Join-Path $binDir 'run\HLMATRIX.prg'
$simFs = "$env:TEMP\com.garmin.connectiq\GARMIN"
New-Item -ItemType Directory -Force (Split-Path $runPrg) | Out-Null

function StopSim { Stop-SimApp; Get-Process simulator -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 1 }
# File > Reset All App Data leaves the logged drinks in place, so delete the
# simulator's storage and settings files instead (all sideloaded apps share
# them). A settings file left by an older build would keep its property defaults.
function ClearAppData {
    Remove-Item "$simFs\APPS\DATA\*.DAT", "$simFs\APPS\DATA\*.IDX", "$simFs\APPS\DATA\*.IMT", "$simFs\APPS\SETTINGS\*.SET", "$simFs\Settings\*-settings.*" `
        -ErrorAction SilentlyContinue -Confirm:$false
}
$seedNow = [bool]$Seed
foreach ($Device in $Devices) {
    Copy-Item (Join-Path $binDir "$Device.prg") $runPrg -Force
    $prg = $runPrg
    $dev = Get-SimDevice $Device
    $disp = $dev.display.location
    $hasKey = @{}; foreach ($k in $dev.keys) { if ($k.behavior -and -not $k.isHold) { $hasKey[$k.id] = $true } }
    $compiler = Get-Content "$env:APPDATA\Garmin\ConnectIQ\Devices\$Device\compiler.json" -Raw | ConvertFrom-Json
    $hasGlance = [bool]($compiler.appTypes | Where-Object type -eq 'glance')

    $oneBit = $compiler.bitsPerPixel -eq 1

    # The simulator now and then ignores a press. Every press in the walk changes
    # the screen, so press once more when nothing moved.
    function Press([scriptblock]$Action) {
        $null = Close-SimDialogs
        $before = Get-SimSignature
        & $Action
        # Menus on the larger AMOLED watches take longer than 300 ms to start moving;
        # repeating too early sends the press twice.
        foreach ($i in 1..6) {
            Start-Sleep -Milliseconds 250
            if (-not (Test-SimSameScreen $before (Get-SimSignature))) { return }
        }
        & $Action
    }
    # "Select" and "Next" are PowerShell aliases; keep the Press prefix.
    function PressNext     { Press { if ($hasKey['down'])  { Send-SimButton $Device down }  else { Send-SimSwipe $Device 72 25 } } }
    function PressSelect   { Press { if ($hasKey['enter']) { Send-SimButton $Device enter } else { Send-SimTap $Device 50 50 } } }
    # In a menu, touch-only watches need a tap on the first row.
    function PressMenuItem { Press { if ($hasKey['down'])  { Send-SimButton $Device enter } else { Send-SimTap $Device 50 42 } } }
    function PressBack     { Press { Send-SimButton $Device esc } }
    # History's chart bars are the only ACCENT green in the upper half of the
    # screen; the log draws none. Loose bounds, since MIP watches show fewer colors.
    # Instinct 2 / 2X have no colors: there History's first day row is a white bar
    # from y 120 to 137, which no cursor row of the log covers.
    function Test-HistoryShown {
        $file = Join-Path $env:TEMP 'sim-matrix-probe.png'
        Save-SimShot $file
        $bmp = [System.Drawing.Bitmap]::FromFile($file); $n = 0
        try {
            if ($oneBit) {
                $white = foreach ($y in 117, 122, 136, 148) {
                    $w = 0
                    for ($x = 40; $x -lt 136; $x++) { if ($bmp.GetPixel($disp.x + $x, $disp.y + $y).G -gt 128) { $w++ } }
                    $w -gt 48
                }
                return -not $white[0] -and $white[1] -and $white[2] -and -not $white[3]
            }
            for ($y = $disp.y + $disp.height * 15 / 100; $y -lt $disp.y + $disp.height * 55 / 100; $y += 2) {
                for ($x = $disp.x + $disp.width * 10 / 100; $x -lt $disp.x + $disp.width * 90 / 100; $x += 2) {
                    $c = $bmp.GetPixel([int]$x, [int]$y)
                    if ($c.G -gt 150 -and $c.G - $c.R -gt 80 -and $c.B -lt $c.G) { $n++ }
                    # Amber or red bar: a day near or over the limit (after -Seed it is the only bar).
                    elseif ($c.R -gt 180 -and $c.B -lt 100 -and $c.R - $c.B -gt 120) { $n++ }
                }
            }
        } finally { $bmp.Dispose() }
        $n -ge 15
    }
    # On a button watch DOWN moves the log cursor and pages to History only past
    # the last row, so press until the chart shows.
    function PressToHistory {
        if (-not $hasKey['down']) { PressNext; return }
        foreach ($i in 1..30) {
            Send-SimButton $Device down; Start-Sleep -Milliseconds 400; $null = Close-SimDialogs
            if (Test-HistoryShown) { return }
        }
        throw "History did not appear after 30 presses of DOWN"
    }
    function Shot([string]$Name) {
        Start-Sleep -Milliseconds 500; $null = Close-SimDialogs
        Save-SimShot "$script:dir\$Name.png"; $script:shots += $Name
        if ($Demo) { Save-DisplayCrop "$script:dir\$Name.png" "$script:storeDir\$Name.png" $disp ($dev.display.shape -eq 'round') }
    }
    # Loads the device too, which the language list needs.
    function Launch([string]$Mode) {
        if ($hasGlance) {
            # A restarted simulator lists Glance Launch Mode only once a glance device is
            # loaded, and does not always come back with this one; starting the app loads it.
            $item = "Settings > Glance Launch Mode > Launch in $Mode Mode"
            if (-not (Get-SimMenu | Where-Object Path -eq $item)) { Start-SimApp $prg $Device; $null = Close-SimDialogs }
            Invoke-SimMenu $item
        }
        Start-SimApp $prg $Device; $null = Close-SimDialogs
    }

    if ($seedNow) {
        $seedNow = $false
        StopSim; ClearAppData
        Restart-Sim; Launch 'Normal'
        # Default drink names are seeded in the current language; start over in English.
        Invoke-SimMenu 'Settings > Language > English (eng)'
        Invoke-SimMenu 'File > Kill App'; Start-Sleep 1; ClearAppData
        Launch 'Normal'
        foreach ($n in 1..4) {
            PressSelect
            Press { if ($hasKey['up']) { Send-SimButton $Device up } else { Send-SimSwipe $Device 30 75 } }
            # The "no data connection" box can take a moment to appear and would swallow the next press.
            PressMenuItem; Start-Sleep 2; $null = Close-SimDialogs; Start-Sleep 1; $null = Close-SimDialogs
        }
    }

    foreach ($lang in $Langs) {
        $script:dir = "$OutDir\$Device-$lang"; New-Item -ItemType Directory -Force $dir | Out-Null; $script:shots = @()
        Restart-Sim; Launch 'Normal'
        Invoke-SimMenu "Settings > Language > $($langMenu[$lang])"
        if ($Demo) {
            # Start from empty data in this language: the full view seeds the demo
            # drinks and presets with this language's names, then the walk begins.
            $script:storeDir = "$OutDir\store\$Device-$lang"; New-Item -ItemType Directory -Force $storeDir | Out-Null
            Invoke-SimMenu 'File > Kill App'; Start-Sleep 1; ClearAppData
            Launch 'Normal'; Start-Sleep 2; $null = Close-SimDialogs
        }
        if ($hasGlance -and $hasKey['down']) {
            # Started directly, the simulator treats a button watch's widget as a page of
            # the old widget loop and DOWN leaves it. Open it from the glance list instead,
            # as on the watch: DOWN brings the glance into focus, START opens it.
            Launch 'Glance'; Shot '0-glance'
            PressNext; PressSelect; Start-Sleep 2; Shot '1-summary'
        } elseif ($hasGlance) {
            Launch 'Glance'; Shot '0-glance'
            Launch 'Normal'; Shot '1-summary'
        } else {
            Launch 'Normal'; Shot '1-summary'
        }
        PressSelect; Shot '2-add-menu'
        PressBack
        # Without glances the widget is a page of the widget loop and paging leaves it.
        if ($hasGlance) {
            PressNext; Shot '3-timeline'
            # SELECT cycles the graph window 8h → 12h → 4h → 8h. Not through Press:
            # with a flat curve only the axis labels change, which can fall under
            # Press's same-screen threshold and send a second press (wrong range,
            # and the range is remembered for the next language's walk).
            foreach ($rangeShot in '3b-timeline-12h', '3c-timeline-4h', $null) {
                if ($hasKey['enter']) { Send-SimButton $Device enter } else { Send-SimTap $Device 50 50 }
                Start-Sleep -Milliseconds 1500
                if ($rangeShot) { Shot $rangeShot }
            }
            PressNext; Shot '4-log'
            PressSelect; Shot '5-edit-menu'
            PressMenuItem; Shot '6-edit-time'
            PressBack; PressBack
            PressToHistory; Shot '7-history'
            PressSelect; Shot '8-day-detail'
            PressBack
        }
        Save-Sheet "$OutDir\$Device-$lang.png" $dir $shots $disp
        "$Device $lang : $OutDir\$Device-$lang.png"
    }
}
Stop-SimApp
