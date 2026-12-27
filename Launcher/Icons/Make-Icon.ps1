# Builds a .ico from a tracker sprite with a text badge in the bottom-right corner.
# Usage: Make-Icon.ps1 -Sprite <png> -Badge "K30" -Out <ico> [-BadgeColor "#C0392B"]
param([string]$Sprite, [string]$Badge, [string]$Out, [string]$BadgeColor = '#C0392B', [string]$Preview)
Add-Type -AssemblyName System.Drawing
$src = [Drawing.Image]::FromFile($Sprite)
$frames = @()
foreach ($size in 256, 64, 48, 32, 16) {
    $bmp = New-Object Drawing.Bitmap $size, $size
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.Clear([Drawing.Color]::Transparent)
    $g.InterpolationMode = 'NearestNeighbor'; $g.PixelOffsetMode = 'Half'
    $g.DrawImage($src, 0, 0, $size, $size)
    if ($Badge -and $size -ge 32) {
        $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
        $font = New-Object Drawing.Font('Arial Black', [float]($size * 0.21), [Drawing.FontStyle]::Bold, [Drawing.GraphicsUnit]::Pixel)
        $ts = $g.MeasureString($Badge, $font)
        $pad = [Math]::Max(1, $size * 0.03)
        $w = $ts.Width + $pad; $h = $ts.Height * 0.95
        $x = $size - $w - 1; $y = $size - $h - 1
        $rect = New-Object Drawing.RectangleF $x, $y, $w, $h
        $path = New-Object Drawing.Drawing2D.GraphicsPath
        $r = $h * 0.35
        $path.AddArc($x, $y, $r, $r, 180, 90); $path.AddArc($x + $w - $r, $y, $r, $r, 270, 90)
        $path.AddArc($x + $w - $r, $y + $h - $r, $r, $r, 0, 90); $path.AddArc($x, $y + $h - $r, $r, $r, 90, 90); $path.CloseFigure()
        $g.FillPath((New-Object Drawing.SolidBrush ([Drawing.ColorTranslator]::FromHtml($BadgeColor))), $path)
        $g.DrawPath((New-Object Drawing.Pen ([Drawing.Color]::White), ([Math]::Max(1, $size / 64))), $path)
        $sf = New-Object Drawing.StringFormat; $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'
        $g.DrawString($Badge, $font, [Drawing.Brushes]::White, $rect, $sf)
    }
    $g.Dispose()
    if ($size -eq 256 -and $Preview) { $bmp.Save($Preview, [Drawing.Imaging.ImageFormat]::Png) }
    $ms = New-Object IO.MemoryStream; $bmp.Save($ms, [Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
    $frames += , @($size, $ms.ToArray())
}
$src.Dispose()
# ICO container with PNG-encoded frames
$fs = [IO.File]::Create($Out); $bw = New-Object IO.BinaryWriter $fs
$bw.Write([UInt16]0); $bw.Write([UInt16]1); $bw.Write([UInt16]$frames.Count)
$offset = 6 + 16 * $frames.Count
foreach ($f in $frames) {
    $s = if ($f[0] -ge 256) { 0 } else { $f[0] }
    $bw.Write([byte]$s); $bw.Write([byte]$s); $bw.Write([byte]0); $bw.Write([byte]0)
    $bw.Write([UInt16]1); $bw.Write([UInt16]32); $bw.Write([UInt32]$f[1].Length); $bw.Write([UInt32]$offset)
    $offset += $f[1].Length
}
foreach ($f in $frames) { $bw.Write($f[1]) }
$bw.Close()
