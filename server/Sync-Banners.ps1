# Sync-Banners.ps1: copies new website banners from the public GitHub repo IanEndres/uklive-banners
# onto the live sites. It runs every 5 minutes from Task Scheduler.
#
# Safety: it can only write main.jpg, Ad2.jpg and Ad3.jpg in the mainads, ads2 and ads3 folders of the two sites.
# Each file must be a JPEG of the exact slot size and match the SHA-256 in manifest.json.
# The old file is backed up outside the web root first. Nothing else is read or changed.

$ErrorActionPreference = 'Stop'
$Repo  = 'IanEndres/uklive-banners'
$Home_ = Join-Path $env:USERPROFILE 'BannerTool'
$State = Join-Path $Home_ 'last-commit.txt'
$Log   = Join-Path $Home_ 'sync-log.txt'
$Bak   = Join-Path $Home_ 'backups'

$Sites = @{
  'uk'   = 'C:\inetpub\wwwroot\www.uklotterylive.com\images'
  'euro' = 'C:\inetpub\wwwroot\www.euromillionslive.com\images'
}
$Slots = @{
  'main' = @{ Folder = 'mainads'; W = 620; H = 200 }
  'Ad2'  = @{ Folder = 'ads2';    W = 180; H = 300 }
  'Ad3'  = @{ Folder = 'ads3';    W = 180; H = 300 }
}

function Write-Log($msg) { Add-Content -Path $Log -Value ("{0:yyyy-MM-dd HH:mm:ss}  {1}" -f (Get-Date), $msg) }
function Get-Sha256([byte[]]$bytes) {
  $sha = [System.Security.Cryptography.SHA256]::Create()
  ($sha.ComputeHash($bytes) | ForEach-Object { $_.ToString('x2') }) -join ''
}

New-Item -ItemType Directory -Force -Path $Home_, $Bak | Out-Null
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.Drawing

try {
  $headers = @{ 'User-Agent' = 'uklive-banner-sync'; 'Accept' = 'application/vnd.github+json' }
  $commit = (Invoke-RestMethod -Headers $headers -Uri "https://api.github.com/repos/$Repo/commits/main").sha
  if ((Test-Path $State) -and ((Get-Content $State -Raw).Trim() -eq $commit)) { exit 0 }

  $raw = "https://raw.githubusercontent.com/$Repo/$commit"
  $manifest = Invoke-RestMethod -Headers $headers -Uri "$raw/manifest.json"
  $wc = New-Object System.Net.WebClient
  $wc.Headers.Add('User-Agent', 'uklive-banner-sync')
  $allOk = $true

  foreach ($b in $manifest.banners) {
    $label = "$($b.site)/$($b.slot)"
    try {
      if (-not $Sites.ContainsKey($b.site) -or -not $Slots.ContainsKey($b.slot)) { throw "not an allowed site/slot" }
      if ($b.path -ne "$($b.site)/$($b.slot).jpg") { throw "unexpected path $($b.path)" }
      $slot   = $Slots[$b.slot]
      $target = Join-Path (Join-Path $Sites[$b.site] $slot.Folder) "$($b.slot).jpg"
      $want   = ([string]$b.sha256).ToLower()

      if ((Test-Path $target) -and ((Get-Sha256 ([IO.File]::ReadAllBytes($target))) -eq $want)) { continue }

      $bytes = $wc.DownloadData("$raw/$($b.path)")
      if ((Get-Sha256 $bytes) -ne $want) { throw "hash mismatch" }
      if ($bytes.Length -lt 2 -or $bytes[0] -ne 0xFF -or $bytes[1] -ne 0xD8) { throw "not a JPEG" }
      $ms = New-Object IO.MemoryStream(,$bytes)
      $img = [System.Drawing.Image]::FromStream($ms)
      $w = $img.Width; $h = $img.Height; $img.Dispose(); $ms.Dispose()
      if ($w -ne $slot.W -or $h -ne $slot.H) { throw "size ${w}x${h}, must be $($slot.W)x$($slot.H)" }

      if (Test-Path $target) {
        Copy-Item $target (Join-Path $Bak ("{0}-{1}-{2:yyyyMMdd-HHmmss}.jpg" -f $b.site, $b.slot, (Get-Date)))
      }
      $tmp = "$target.new"
      [IO.File]::WriteAllBytes($tmp, $bytes)
      Move-Item -Force $tmp $target
      Write-Log "UPDATED $label ($($want.Substring(0,12)))"
    } catch {
      $allOk = $false
      Write-Log "SKIPPED $label : $($_.Exception.Message)"
    }
  }
  if ($allOk) { Set-Content -Path $State -Value $commit } # retry next run if anything failed
} catch {
  Write-Log "ERROR $($_.Exception.Message)"
}
