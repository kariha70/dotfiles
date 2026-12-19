function Invoke-DownloadFile {
    param(
        [Parameter(Mandatory)][string]$Url,
        [Parameter(Mandatory)][string]$Destination
    )
    Invoke-WebRequest -Uri $Url -OutFile $Destination
}

function Assert-Sha256 {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$ExpectedHash,
        [string]$Label = ''
    )
    if ([string]::IsNullOrWhiteSpace($ExpectedHash)) {
        throw "Missing expected SHA256 for $Label."
    }
    $actualHash = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
    if ($actualHash -ne $ExpectedHash) {
        throw "SHA256 mismatch for $Label. Expected $ExpectedHash but got $actualHash"
    }
}
