# Copyright (C) 2026 Fungusfriend
# SPDX-License-Identifier: GPL-3.0-or-later

<#
.SYNOPSIS
    Draws the chat window title-bar icons (Focus, Sound, Help) as 32x32 white-on-transparent PNGs.
.DESCRIPTION
    The game tints them with the chat's fade alpha (ISChat:makeFade), so they're plain white.
    Output: Contents\mods\FungalRPChat\42\media\ui\FungalRPChat\Icon_*.png. Re-run after changing a drawing.
#>
[CmdletBinding()]
param(
    [string]$OutDir = (Join-Path $PSScriptRoot '..\Contents\mods\FungalRPChat\42\media\ui\FungalRPChat')
)

Add-Type -AssemblyName System.Drawing
$null = New-Item -ItemType Directory -Force -Path $OutDir

function New-Icon([string]$Name, [scriptblock]$Draw) {
    $bmp = New-Object System.Drawing.Bitmap 32, 32, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $g.Clear([System.Drawing.Color]::Transparent)
    $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::White), 2.6
    $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
    $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
    $brush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::White)
    & $Draw $g $pen $brush
    $path = Join-Path $OutDir "Icon_$Name.png"
    $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $pen.Dispose(); $brush.Dispose(); $g.Dispose(); $bmp.Dispose()
    Write-Host "wrote $path"
}

# Focus: a ring with crosshair ticks and a centre dot.
New-Icon 'Focus' {
    param($g, $pen, $brush)
    $g.DrawEllipse($pen, 7, 7, 18, 18)
    $g.DrawLine($pen, 16, 2, 16, 8)
    $g.DrawLine($pen, 16, 24, 16, 30)
    $g.DrawLine($pen, 2, 16, 8, 16)
    $g.DrawLine($pen, 24, 16, 30, 16)
    $g.FillEllipse($brush, 13.5, 13.5, 5, 5)
}

# Sound: a speaker with two sound waves.
New-Icon 'Sound' {
    param($g, $pen, $brush)
    $pts = [System.Drawing.PointF[]]@(
        (New-Object System.Drawing.PointF 4, 12), (New-Object System.Drawing.PointF 9, 12),
        (New-Object System.Drawing.PointF 16, 6), (New-Object System.Drawing.PointF 16, 26),
        (New-Object System.Drawing.PointF 9, 20), (New-Object System.Drawing.PointF 4, 20))
    $g.FillPolygon($brush, $pts)
    $g.DrawArc($pen, 14, 10, 8, 12, -55, 110)
    $g.DrawArc($pen, 13, 5, 15, 22, -55, 110)
}

# Help: a question mark in a ring.
New-Icon 'Help' {
    param($g, $pen, $brush)
    $g.DrawEllipse($pen, 3, 3, 26, 26)
    $font = New-Object System.Drawing.Font 'Arial', 15, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
    $fmt = New-Object System.Drawing.StringFormat
    $fmt.Alignment = [System.Drawing.StringAlignment]::Center
    $fmt.LineAlignment = [System.Drawing.StringAlignment]::Center
    $g.DrawString('?', $font, $brush, (New-Object System.Drawing.RectangleF 0, 1, 32, 32), $fmt)
    $font.Dispose(); $fmt.Dispose()
}
