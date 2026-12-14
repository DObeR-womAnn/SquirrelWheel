$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$port = 48731
$url = "http://127.0.0.1:$port"
$identity = 'SquirrelWheel-local-v1'
$routes = @{
    '/' = 'mokuskerek.html'
    '/mokuskerek.html' = 'mokuskerek.html'
    '/mascot-header-hd.png' = 'mascot-header-hd.png'
    '/mascot-guide-hd.png' = 'mascot-guide-hd.png'
    '/mokuskerek.ico' = 'mokuskerek.ico'
    '/vendor/pdfjs/pdf.min.mjs' = 'vendor/pdfjs/pdf.min.mjs'
    '/vendor/pdfjs/pdf.worker.min.mjs' = 'vendor/pdfjs/pdf.worker.min.mjs'
    '/vendor/pdf-lib/pdf-lib.mjs' = 'vendor/pdf-lib/pdf-lib.mjs'
}
function Show-Failure([string]$message) {
    Add-Type -AssemblyName System.Windows.Forms
    [void][Windows.Forms.MessageBox]::Show($message,'Mokuskerek')
}
function Open-App { Start-Process "$url/mokuskerek.html" }
$listener = $null
try {
    foreach ($rel in $routes.Values) {
        if (!(Test-Path -LiteralPath (Join-Path $root $rel) -PathType Leaf)) {
            throw "Hianyzik: $rel. Futtasd ujra a teljes telepitot."
        }
    }
    $listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback,$port)
    try { $listener.Start() } catch {
        try {
            $health = Invoke-WebRequest -UseBasicParsing -Uri "$url/__mokuskerek_health" -TimeoutSec 3
            if ($health.Content.Trim() -eq $identity) { Open-App; return }
        } catch {}
        throw "A helyi $port port foglalt. Zard be a masik programot; a vizsganaplo megorzesehez nem valtunk portot."
    }
    Open-App
    while ($true) {
        $client = $listener.AcceptTcpClient()
        try {
            $client.ReceiveTimeout = 3000
            $client.SendTimeout = 10000
            $stream = $client.GetStream()
            $reader = [IO.StreamReader]::new($stream,[Text.Encoding]::ASCII,$false,1024,$true)
            try {
                $line = $reader.ReadLine()
                if (!$line -or $line.Length -gt 4096) { continue }
                $parts = $line.Split(' ')
                if ($parts.Length -ne 3) { continue }
                $hostValue = ''
                $closed = $false
                for ($i=0; $i -lt 100; $i++) {
                    $header = $reader.ReadLine()
                    if ($null -eq $header) { break }
                    if ($header -eq '') { $closed = $true; break }
                    if ($header -match '^Host:\s*(.+)$') { $hostValue = $Matches[1].Trim() }
                }
                $status = '404 Not Found'; $type = 'text/plain; charset=utf-8'
                $data = [Text.Encoding]::UTF8.GetBytes('Not found')
                $path = $parts[1].Split('?')[0]
                if (!$closed -or $hostValue -ne "127.0.0.1:$port") {
                    $status = '400 Bad Request'
                } elseif ($parts[0] -notin @('GET','HEAD')) {
                    $status = '405 Method Not Allowed'
                } elseif ($path -eq '/__mokuskerek_health') {
                    $status = '200 OK'; $data = [Text.Encoding]::UTF8.GetBytes($identity)
                } elseif ($routes.ContainsKey($path)) {
                    $rel = $routes[$path]
                    $data = [IO.File]::ReadAllBytes((Join-Path $root $rel))
                    $status = '200 OK'
                    $type = switch ([IO.Path]::GetExtension($rel)) {
                        '.html' { 'text/html; charset=utf-8' }
                        '.mjs' { 'text/javascript; charset=utf-8' }
                        '.png' { 'image/png' }
                        '.ico' { 'image/x-icon' }
                        default { 'application/octet-stream' }
                    }
                }
                $response = "HTTP/1.1 $status`r`nContent-Type: $type`r`nContent-Length: $($data.Length)`r`nConnection: close`r`nCache-Control: no-store`r`nX-Content-Type-Options: nosniff`r`nReferrer-Policy: no-referrer`r`n`r`n"
                $head = [Text.Encoding]::ASCII.GetBytes($response)
                $stream.Write($head,0,$head.Length)
                if ($parts[0] -ne 'HEAD') { $stream.Write($data,0,$data.Length) }
                $stream.Flush()
            } finally { $reader.Dispose() }
        } catch {} finally { $client.Close() }
    }
} catch { Show-Failure $_.Exception.Message } finally { if ($listener) { $listener.Stop() } }
