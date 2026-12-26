Add-Type -AssemblyName System.Drawing
$srcPath = 'F:\VERTA_REBUILD\verta\assets\workers\source_sheet.png'
$src = [System.Drawing.Bitmap]::FromFile($srcPath)
$cellW = 72; $cellH = 104; $frameW = 64; $frameH = 96; $cols = 12; $rows = 8
function Write-ModelAtlas($name, $female) {
    $out = [System.Drawing.Bitmap]::new($cellW * $cols, $cellH * $rows, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($out); $g.Clear([System.Drawing.Color]::Transparent); $g.Dispose()
    $baseY = if ($female) { 512 } else { 0 }
    $strips = @(
        @{row=0; x=225; y=$baseY+88; n=8; step=70},
        @{row=1; x=225; y=$baseY+235; n=8; step=70},
        @{row=2; x=812; y=$baseY+88; n=6; step=60; w=60},
        @{row=3; x=1174; y=$baseY+88; n=6; step=60; w=60},
        @{row=4; x=816; y=$baseY+235; n=4; step=85},
        @{row=5; x=1175; y=$baseY+235; n=4; step=85},
        @{row=6; x=229; y=$baseY+382; n=12; step=54; w=50},
        @{row=7; x=884; y=$baseY+382; n=12; step=53; w=50}
    )
    foreach ($strip in $strips) {
        for ($i=0; $i -lt $strip.n; $i++) {
            $sx = $strip.x + $i * $strip.step; $sw = if ($strip.ContainsKey("w")) { $strip.w } else { $frameW }
            $sy = $strip.y
            $cell = [System.Drawing.Bitmap]::new($frameW, $frameH, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
            for ($y=0; $y -lt $frameH; $y++) {
                for ($x=0; $x -lt $sw; $x++) {
                    $c = $src.GetPixel($sx+$x, $sy+$y)
                    if ($c.A -lt 230) { $c = [System.Drawing.Color]::FromArgb(0, $c.R, $c.G, $c.B) }
                    $cell.SetPixel($x, $y, $c)
                }
            }
            $destX = $i * $cellW + [int](($cellW-$sw)/2); $destY = $strip.row * $cellH + 4
            $g = [System.Drawing.Graphics]::FromImage($out); $g.DrawImageUnscaled($cell, $destX, $destY); $g.Dispose(); $cell.Dispose()
        }
    }
    $out.Save("F:\VERTA_REBUILD\verta\assets\workers\${name}_atlas.png", [System.Drawing.Imaging.ImageFormat]::Png)
    $out.Dispose()
}
Write-ModelAtlas 'male' $false
Write-ModelAtlas 'female' $true
$src.Dispose()



