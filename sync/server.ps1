# KFF Sync server: src\ qovlugundaki .lua fayllarini Studio plugin-e verir
param([int]$Port = 34881)

$ErrorActionPreference = 'Stop'
$Root = Join-Path (Split-Path $PSScriptRoot -Parent) 'src'
if (-not (Test-Path -LiteralPath $Root)) { New-Item -ItemType Directory -Path $Root | Out-Null }
$Root = (Resolve-Path -LiteralPath $Root).Path

$md5 = [System.Security.Cryptography.MD5]::Create()
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Get-LuaFiles {
    Get-ChildItem -LiteralPath $Root -Recurse -File | Where-Object { $_.Extension -in '.lua', '.luau' } | Sort-Object FullName
}

function Get-Rel($f) {
    $f.FullName.Substring($Root.Length).TrimStart('\').Replace('\', '/')
}

function Get-Version {
    $s = (Get-LuaFiles | ForEach-Object { "$(Get-Rel $_)|$($_.LastWriteTimeUtc.Ticks)|$($_.Length)" }) -join "`n"
    [BitConverter]::ToString($md5.ComputeHash($utf8.GetBytes([string]$s))).Replace('-', '')
}

function Get-Tree {
    $items = @(Get-LuaFiles | ForEach-Object {
        [pscustomobject]@{ path = (Get-Rel $_); source = [IO.File]::ReadAllText($_.FullName, [Text.Encoding]::UTF8) }
    })
    ConvertTo-Json -InputObject $items -Depth 3 -Compress
}

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$Port/")
$listener.Start()
Write-Host "[KFF Sync] $Root  ->  http://localhost:$Port"

try {
    while ($listener.IsListening) {
        $ctx = $listener.GetContext()
        $status = 200
        try {
            switch ($ctx.Request.Url.AbsolutePath) {
                '/version' { $body = Get-Version }
                '/tree' {
                    $body = Get-Tree
                    Write-Host "[KFF Sync] $(Get-Date -Format HH:mm:ss) Studio-ya gonderildi"
                }
                default { $body = 'KFF Sync OK' }
            }
        } catch {
            $status = 503
            $body = "$_"
        }
        try {
            $bytes = $utf8.GetBytes([string]$body)
            $ctx.Response.StatusCode = $status
            $ctx.Response.ContentType = 'application/json; charset=utf-8'
            $ctx.Response.ContentLength64 = $bytes.Length
            $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
            $ctx.Response.Close()
        } catch {}
    }
} finally {
    $listener.Stop()
}
