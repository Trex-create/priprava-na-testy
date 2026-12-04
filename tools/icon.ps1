param([string]$OutDir)
Add-Type -AssemblyName System.Drawing

function New-RoundRect([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
  $p = New-Object System.Drawing.Drawing2D.GraphicsPath
  $d = 2 * $r
  $p.AddArc($x, $y, $d, $d, 180, 90)
  $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
  $p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
  $p.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
  $p.CloseFigure()
  return $p
}

function Draw-Icon([string]$file, [bool]$withBg, [float]$scale) {
  $S = 1024
  $bmp = New-Object System.Drawing.Bitmap $S, $S
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = 'AntiAlias'
  $g.InterpolationMode = 'HighQualityBicubic'
  $g.Clear([System.Drawing.Color]::Transparent)

  $blue = [System.Drawing.Color]::FromArgb(255, 0x1D, 0x33, 0x78)
  $red = [System.Drawing.Color]::FromArgb(255, 0xC8, 0x30, 0x2B)
  $rule = [System.Drawing.Color]::FromArgb(255, 0xD6, 0xE0, 0xF0)
  $margin = [System.Drawing.Color]::FromArgb(255, 0xE8, 0xA3, 0xA0)
  $marker = [System.Drawing.Color]::FromArgb(200, 0xFF, 0xE4, 0x5E)
  $paper = [System.Drawing.Color]::FromArgb(255, 0xFA, 0xFB, 0xFD)

  if ($withBg) {
    $bgPath = New-RoundRect 0 0 $S $S 200
    $g.FillPath((New-Object System.Drawing.SolidBrush $blue), $bgPath)
  }

  # vse dalsi kreslime v souradnicich 1024 a zmensime kolem stredu
  $g.TranslateTransform($S / 2, $S / 2)
  $g.ScaleTransform($scale, $scale)
  $g.TranslateTransform(-$S / 2, -$S / 2)

  # stin a list papiru
  $shadow = New-RoundRect 262 182 520 680 34
  $g.FillPath((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(70, 0, 0, 0))), $shadow)
  $sheet = New-RoundRect 242 160 520 680 34
  $g.FillPath((New-Object System.Drawing.SolidBrush $paper), $sheet)

  # cervena linka okraje
  $g.DrawLine((New-Object System.Drawing.Pen $margin, 8), 322, 160, 322, 840)

  # radky s odpovedmi: kolecka A B C, jedno vybarvene
  $rowsY = @(290, 420, 550)
  $chosen = @(1, 0, 2)
  $penBlue = New-Object System.Drawing.Pen $blue, 12
  $brushBlue = New-Object System.Drawing.SolidBrush $blue
  for ($i = 0; $i -lt 3; $i++) {
    $y = $rowsY[$i]
    $g.DrawLine((New-Object System.Drawing.Pen $rule, 6), 322, $y + 62, 762, $y + 62)
    for ($j = 0; $j -lt 3; $j++) {
      $cx = 410 + $j * 120
      if ($j -eq $chosen[$i]) {
        $g.FillEllipse($brushBlue, $cx - 40, $y - 40, 80, 80)
      } else {
        $g.DrawEllipse($penBlue, $cx - 36, $y - 36, 72, 72)
      }
    }
  }

  # zvyraznovac a radek textu dole
  $g.FillRectangle((New-Object System.Drawing.SolidBrush $marker), 360, 650, 300, 56)
  $g.DrawLine((New-Object System.Drawing.Pen $rule, 6), 322, 742, 762, 742)
  $penText = New-Object System.Drawing.Pen $blue, 14
  $penText.StartCap = 'Round'; $penText.EndCap = 'Round'
  $g.DrawLine($penText, 372, 678, 640, 678)

  # velka cervena fajfka pres roh listu
  $penTick = New-Object System.Drawing.Pen $red, 64
  $penTick.StartCap = 'Round'; $penTick.EndCap = 'Round'; $penTick.LineJoin = 'Round'
  $pts = [System.Drawing.PointF[]]@(
    (New-Object System.Drawing.PointF 560, 700),
    (New-Object System.Drawing.PointF 660, 800),
    (New-Object System.Drawing.PointF 850, 560))
  $g.DrawLines($penTick, $pts)

  $g.Dispose()
  $bmp.Save($file, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}

New-Item -ItemType Directory -Force $OutDir | Out-Null
Draw-Icon (Join-Path $OutDir 'app_icon.png') $true 0.86
Draw-Icon (Join-Path $OutDir 'app_icon_foreground.png') $false 1.0
