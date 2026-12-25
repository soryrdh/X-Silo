$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$ipa = Join-Path $root 'x-silo\artifacts\X-Silo-unsigned.ipa'
$repoName = 'X-Silo'
$tag = 'build-4'
$title = 'X-Silo 2.5 (build 4)'
$notes = 'X-Silo 2.5, build 4. An exact copy of Cellu build 131 (60.0): the same 47-row Safari user agent pool with 4 identities each (188 variants), frozen OS tokens on iOS 26 and 27 rows, canvas and audio noise, and all current fixes. The account login is removed: X-Silo needs no account, opens straight to the shelf and notes, has no sign-in page or account settings, and the exit check uses the X-Silo server directly. X-Silos keep their phone and their place in the shelf. Unsigned IPA for sideloading.'

$accounts = @(
    @('aloayeigueh-stack', 'github-old.txt'),
    @('n2dckjj6nn-arch',   'github-new.txt'),
    @('ALoayyeee',         'github-chat-3-2026-12-12.txt'),
    @('soryrdh',           'github-soryrdh.txt')
)

foreach ($a in $accounts) {
    $owner = $a[0]
    $tok = (Get-Content (Join-Path $root ".secrets\$($a[1])") -Raw).Trim()
    $hdr = @{ Authorization = "Bearer $tok"; Accept = 'application/vnd.github+json' }
    "=== $owner ==="

    $existing = $null
    try {
        $existing = Invoke-RestMethod -Uri "https://api.github.com/repos/$owner/$repoName/releases/tags/$tag" -Headers $hdr
        "  release $tag already exists (id $($existing.id)), reusing"
        # The tag can be left from an older build, so the title and the notes are
        # written again: a release whose name says another version is a lie.
        $patch = @{ name = $title; body = $notes; make_latest = 'true' } | ConvertTo-Json -Compress
        $tmpPatch = Join-Path $env:TEMP "relpatch-$owner.json"
        [IO.File]::WriteAllText($tmpPatch, $patch, [Text.Encoding]::ASCII)
        try {
            $existing = Invoke-RestMethod -Uri "https://api.github.com/repos/$owner/$repoName/releases/$($existing.id)" -Method Patch -Headers $hdr -ContentType 'application/json' -InFile $tmpPatch
            "  title set to $($existing.name)"
        } finally {
            Remove-Item $tmpPatch -ErrorAction SilentlyContinue
        }
    } catch { }

    if (-not $existing) {
        $payload = @{ tag_name = $tag; name = $title; body = $notes; draft = $false; prerelease = $false; make_latest = 'true' } | ConvertTo-Json -Compress
        $tmp = Join-Path $env:TEMP "rel-$owner.json"
        [IO.File]::WriteAllText($tmp, $payload, [Text.Encoding]::ASCII)
        try {
            $existing = Invoke-RestMethod -Uri "https://api.github.com/repos/$owner/$repoName/releases" -Method Post -Headers $hdr -ContentType 'application/json' -InFile $tmp
            "  created release $($existing.id) -> $($existing.html_url)"
        } finally {
            Remove-Item $tmp -ErrorAction SilentlyContinue
        }
    }

    $assets = Invoke-RestMethod -Uri "https://api.github.com/repos/$owner/$repoName/releases/$($existing.id)/assets" -Headers $hdr
    $have = $assets | Where-Object { $_.name -eq 'X-Silo-unsigned.ipa' }
    if ($have) {
        "  asset already present: $($have.size) bytes, deleting and replacing"
        Invoke-RestMethod -Uri "https://api.github.com/repos/$owner/$repoName/releases/assets/$($have.id)" -Method Delete -Headers $hdr
    }

    $uploadUrl = "https://uploads.github.com/repos/$owner/$repoName/releases/$($existing.id)/assets?name=X-Silo-unsigned.ipa"
    $up = Invoke-RestMethod -Uri $uploadUrl -Method Post -Headers $hdr -ContentType 'application/octet-stream' -InFile $ipa
    "  uploaded $($up.name) $($up.size) bytes state=$($up.state)"
    "  url: $($up.browser_download_url)"
}


