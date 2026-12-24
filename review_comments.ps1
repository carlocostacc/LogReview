$dataDir = Join-Path $PSScriptRoot 'DataBase'
[System.IO.Directory]::CreateDirectory($dataDir) | Out-Null
$projects = @("neutron", "nova", "cinder")

foreach ($project in $projects) {

    $changes = Import-Csv -LiteralPath (Join-Path $dataDir "${project}_changes.csv") -ErrorAction Stop
    $counter = 0

    $comments = foreach ($change in $changes) {

        $changeID = $change._number
        $counter++

        Write-Host "[$project] Processing $counter/$($changes.Count) - Change $changeID"

        $url = "https://review.opendev.org/changes/$changeID/comments"

        try {
            $response = Invoke-WebRequest -Uri $url -UseBasicParsing -ErrorAction Stop

            $data = $response.Content.Substring(4) | ConvertFrom-Json

            foreach ($file in $data.PSObject.Properties) {

                foreach ($comment in $file.Value) {

                    [PSCustomObject]@{
                        Project     = $project
                        ChangeID    = $changeID
                        Subject     = $change.subject
                        FilePath    = $file.Name
                        Line        = $comment.line
                        PatchSet    = $comment.patch_set
                        CommentID   = $comment.id
                        ReplyTo     = $comment.in_reply_to
                        Author      = $comment.author.name
                        Message     = $comment.message
                        Date        = $comment.updated
                        Unresolved  = $comment.unresolved
                        CommitID    = $comment.commit_id
                        ReviewURL   = "https://review.opendev.org/c/openstack/$project/+/$changeID"
                    }
                }
            }
        }
        catch {
            Write-Warning "Failed to retrieve change $changeID : $_"
            "$project,$changeID" | Add-Content -LiteralPath (Join-Path $dataDir "failed_requests.txt")
        }

        Start-Sleep -Milliseconds 500
    }

    $comments | Export-Csv -LiteralPath (Join-Path $dataDir "${project}_comments.csv") -NoTypeInformation -Encoding UTF8

    Write-Host "$project completed - $(@($comments).Count) comments collected" -ForegroundColor Green
}