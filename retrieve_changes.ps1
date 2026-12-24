$ErrorActionPreference = 'Stop'
$dataDir = Join-Path $PSScriptRoot 'DataBase'
[System.IO.Directory]::CreateDirectory($dataDir) | Out-Null
$projects = @("neutron", "nova", "cinder")
$target = 1000
$batchSize = 100

foreach ($project in $projects) {
    $csvPath = Join-Path $dataDir "${project}_changes.csv"
    $changes = [ordered]@{}
    if (Test-Path -LiteralPath $csvPath -PathType Leaf) {
        foreach ($row in (Import-Csv -LiteralPath $csvPath)) {
            $id = [string]$row._number
            if ($id -notmatch '^[0-9]+$' -or $row.project -ne "openstack/$project") {
                throw "Invalid change in $csvPath. Check the file before retrying."
            }
            $changes[$id] = $row
        }
    }

    $offset = 0
    $seenOnServer = @{}
    while ($changes.Count -lt $target) {
        $url = "https://review.opendev.org/changes/?q=project:openstack/$project+status:merged&n=$batchSize&S=$offset"
        $response = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 90
        $json = $response.Content -replace "^\)\]\}'\s*", ''
        if ($json -notmatch '^\s*\[') {
            throw "[$project] Expected a Gerrit JSON array at offset $offset."
        }
        # Keep the array as an object property on both Windows PowerShell 5.1 and PowerShell 7.
        $page = ConvertFrom-Json -InputObject ('{"items":' + $json + '}')
        $batch = $page.items
        if ($batch.Count -eq 0) { break }

        $before = $seenOnServer.Count
        foreach ($row in $batch) {
            $id = [string]$row._number
            if ($id -notmatch '^[0-9]+$' -or $row.project -ne "openstack/$project") {
                throw "[$project] Unexpected change at offset $offset. CSV left untouched."
            }
            $seenOnServer[$id] = $true
            $changes[$id] = $row
            if ($changes.Count -ge $target) { break }
        }
        if ($seenOnServer.Count -eq $before) {
            throw "[$project] Gerrit repeated previous results at offset $offset. CSV left untouched."
        }
        Write-Host "[$project] Offset $offset | Page $($batch.Count) | Unique changes $($changes.Count)/$target"
        $offset += $batch.Count
        if ($changes.Count -ge $target -or !$batch[-1]._more_changes) { break }
        Start-Sleep -Milliseconds 500
    }

    if ($changes.Count -lt $target) {
        throw "[$project] Only $($changes.Count) of $target changes available. CSV left untouched."
    }
    $changes.Values | Select-Object -First $target -Property _number, project, branch, subject, status, created, updated, submitted |
        Export-Csv -LiteralPath $csvPath -NoTypeInformation -Encoding UTF8
    Write-Host "[$project] Saved $target changes to $csvPath" -ForegroundColor Green
}
