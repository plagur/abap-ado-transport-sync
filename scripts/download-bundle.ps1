<#
.SYNOPSIS
  Creates a user-friendly downloadable directory & ZIP archive matching the
  exact Git structure, with all SE24/SEGW diagrams co-located beside their
  ABAP and VS Code ADT / abapGit files.

.EXAMPLE
  .\scripts\download-bundle.ps1
  .\scripts\download-bundle.ps1 -OutputDir "$HOME\Downloads\abap-ado-transport-sync"
#>
param(
  [string]$OutputDir
)

$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
if (-not $OutputDir) {
  $OutputDir = Join-Path $RepoRoot "dist\abap-ado-transport-sync"
}
$ZipPath = "$OutputDir.zip"

if (Test-Path $OutputDir) { Remove-Item -Recurse -Force $OutputDir }
if (Test-Path $ZipPath)   { Remove-Item -Force $ZipPath }
New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null

Copy-Item (Join-Path $RepoRoot ".abapgit.xml") $OutputDir
Copy-Item (Join-Path $RepoRoot "README.md")    $OutputDir
Copy-Item -Recurse (Join-Path $RepoRoot ".vscode")   (Join-Path $OutputDir ".vscode")
Copy-Item -Recurse (Join-Path $RepoRoot "docs")      (Join-Path $OutputDir "docs")
Copy-Item -Recurse (Join-Path $RepoRoot "pipelines") (Join-Path $OutputDir "pipelines")
Copy-Item -Recurse (Join-Path $RepoRoot "viewer")    (Join-Path $OutputDir "viewer")
Copy-Item -Recurse (Join-Path $RepoRoot "src")       (Join-Path $OutputDir "src")

Compress-Archive -Path $OutputDir -DestinationPath $ZipPath -Force

Write-Host "Ready!"
Write-Host "  Directory : $OutputDir"
Write-Host "  ZIP bundle: $ZipPath"
