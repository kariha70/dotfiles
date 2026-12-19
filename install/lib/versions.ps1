# Standalone installers own a cache. Child scripts share the bootstrap's dictionary.
if (-not (Get-Variable -Name DotfilesVersionsCache -ErrorAction Ignore)) {
    $script:DotfilesVersionsCache = @{}
}

function Get-VersionsMap {
    param([string]$VersionsFile = "$PSScriptRoot/../versions.ps1")
    $path = (Resolve-Path -LiteralPath $VersionsFile).ProviderPath
    if (-not $DotfilesVersionsCache.ContainsKey($path)) {
        $map = & $path
        if ($map -isnot [System.Collections.IDictionary]) {
            throw "Versions file did not return a dictionary: $path"
        }
        $DotfilesVersionsCache[$path] = $map
    }
    return $DotfilesVersionsCache[$path]
}

function Get-VersionValue {
    param(
        [Parameter(Mandatory)][string]$Key,
        [string]$VersionsFile = "$PSScriptRoot/../versions.ps1"
    )
    $versions = Get-VersionsMap -VersionsFile $VersionsFile
    if (-not $versions.Contains($Key)) {
        throw "Missing version key '$Key' in $VersionsFile"
    }
    return [string]$versions[$Key]
}
