$ErrorActionPreference = 'Stop'
$source = Split-Path -Parent $MyInvocation.MyCommand.Path
$files = @('mokuskerek.html','mokuskerek.ico','mascot-header-hd.png','mascot-guide-hd.png','vendor/pdfjs/pdf.min.mjs','vendor/pdfjs/pdf.worker.min.mjs','vendor/pdfjs/LICENSE','vendor/pdf-lib/pdf-lib.mjs','vendor/pdf-lib/LICENSE.txt','Start-Mokuskerek.ps1')
foreach ($file in $files) {
    if (!(Test-Path -LiteralPath (Join-Path $source $file) -PathType Leaf)) {
        throw "Missing $file. Extract the entire ZIP, not just the installer."
    }
}
$dest = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Mokuskerek-PDF'
[void][IO.Directory]::CreateDirectory($dest)
foreach ($file in $files) {
    $target = Join-Path $dest $file
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
    Copy-Item -LiteralPath (Join-Path $source $file) -Destination $target -Force
}
# Create a multi-resolution ICO from the original examination mascot.
Add-Type -AssemblyName System.Drawing
$img = [Drawing.Image]::FromFile((Join-Path $dest 'mascot-header-hd.png'))
$frames = @()
try {
    foreach ($n in @(16,24,32,48,64,128,256)) {
        $bmp = [Drawing.Bitmap]::new($n,$n,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $g = [Drawing.Graphics]::FromImage($bmp)
        $mem = [IO.MemoryStream]::new()
        try {
            $g.Clear([Drawing.Color]::Transparent)
            $g.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $scale = [Math]::Min($n/$img.Width,$n/$img.Height)
            $w = [int][Math]::Round($img.Width*$scale)
            $h = [int][Math]::Round($img.Height*$scale)
            $g.DrawImage($img,[Drawing.Rectangle]::new([int](($n-$w)/2),[int](($n-$h)/2),$w,$h))
            $bmp.Save($mem,[Drawing.Imaging.ImageFormat]::Png)
            $frames += [pscustomobject]@{Size=$n;Bytes=$mem.ToArray()}
        } finally { $mem.Dispose(); $g.Dispose(); $bmp.Dispose() }
    }
} finally { $img.Dispose() }
$icon = Join-Path $dest 'Mokuskerek-Tetelhuzo.ico'
$writer = [IO.BinaryWriter]::new([IO.File]::Create($icon))
try {
    $writer.Write([uint16]0); $writer.Write([uint16]1); $writer.Write([uint16]$frames.Count)
    $offset = 6+16*$frames.Count
    foreach ($f in $frames) {
        $dim = [byte]($f.Size % 256)
        $writer.Write($dim); $writer.Write($dim); $writer.Write([byte]0); $writer.Write([byte]0)
        $writer.Write([uint16]1); $writer.Write([uint16]32)
        $writer.Write([uint32]$f.Bytes.Length); $writer.Write([uint32]$offset)
        $offset += $f.Bytes.Length
    }
    foreach ($f in $frames) { $writer.Write([byte[]]$f.Bytes) }
} finally { $writer.Dispose() }
$desktop = [Environment]::GetFolderPath('DesktopDirectory')
$shell = New-Object -ComObject WScript.Shell
# Preserve the old shortcut and its file-based journal.
$name = 'M' + [char]0xF3 + 'kusker' + [char]0xE9 + 'k - PDF.lnk'
$link = Join-Path $desktop $name
$shortcut = $shell.CreateShortcut($link)
$shortcut.TargetPath = Join-Path $PSHOME 'powershell.exe'
$shortcut.Arguments = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path $dest 'Start-Mokuskerek.ps1') + '"'
$shortcut.WorkingDirectory = $dest
$shortcut.IconLocation = "$icon,0"
$shortcut.Description = 'Mokuskerek - offline Neptun PDF'
$shortcut.Save()
if (!(Test-Path -LiteralPath $link)) { throw 'Shortcut creation failed.' }
Write-Host "Installed: $dest"
Write-Host "Desktop: $name"
Write-Host 'The old installation and browser journal have not been deleted.'
