Set-ExecutionPolicy -ExecutionPolicy Bypass -Scope Process
$ErrorActionPreference = "Stop"

$RepoRoot     = $PSScriptRoot
$BackendRoot  = Join-Path $RepoRoot "backend"
$FrontendRoot = Join-Path $RepoRoot "frontend"

function Step($m) {
    Write-Host ""
    Write-Host "==> $m" -ForegroundColor Cyan
}

function Get-SolutionFile {
    param([string]$Path)

    $searchPath = Join-Path $Path "*"
    $solution = Get-ChildItem -Path $searchPath -File -Include *.slnx,*.sln -ErrorAction SilentlyContinue | Select-Object -First 1

    if ($solution) {
        return $solution.FullName
    }

    Write-Host "Creating new solution file..." -ForegroundColor Gray
    
    $oldEap = $ErrorActionPreference
    $ErrorActionPreference = "SilentlyContinue"

    dotnet new sln --name ArchitecturalIntelligencePlatform --output $Path --type slnx 2>$null
    
    if ($LASTEXITCODE -ne 0) {
        dotnet new sln --name ArchitecturalIntelligencePlatform --output $Path > $null 2>&1
    }

    $ErrorActionPreference = $oldEap

    $solution = Get-ChildItem -Path $searchPath -File -Include *.slnx,*.sln | Select-Object -First 1

    if (-not $solution) {
        throw "No solution file (.sln/.slnx) found."
    }

    return $solution.FullName
}

function EnsureProject($template,$name,$output) {
    if (!(Test-Path $output)) {
        dotnet new $template -n $name -o $output
        if ($LASTEXITCODE -ne 0) {
            throw "Failed creating $name"
        }
    }
}

New-Item -ItemType Directory -Force -Path $BackendRoot,$FrontendRoot | Out-Null

Push-Location $BackendRoot

Step "Resolving solution"
$SolutionFile = Get-SolutionFile $BackendRoot

Step "Creating backend projects"
EnsureProject web Aip.Api src/Aip.Api
EnsureProject classlib Aip.Application src/Aip.Application
EnsureProject classlib Aip.Domain src/Aip.Domain
EnsureProject classlib Aip.Infrastructure src/Aip.Infrastructure
EnsureProject classlib Aip.Database src/Aip.Database
EnsureProject classlib Aip.Contracts src/Aip.Contracts
EnsureProject classlib Aip.SharedKernel src/Aip.SharedKernel
EnsureProject classlib Aip.AI src/Aip.AI

EnsureProject xunit Aip.UnitTests tests/Aip.UnitTests
EnsureProject xunit Aip.ArchitectureTests tests/Aip.ArchitectureTests
EnsureProject xunit Aip.IntegrationTests tests/Aip.IntegrationTests

Step "Adding projects to solution"
$current = (dotnet sln "$SolutionFile" list 2>$null) -join "`n"

Get-ChildItem -Recurse -Filter *.csproj | ForEach-Object {
    if ($current -notmatch [regex]::Escape($_.FullName)) {
        dotnet sln "$SolutionFile" add $_.FullName | Out-Null
    }
}

Pop-Location

Step "Scaffolding Frontend (Vue 3 + TypeScript)"
Push-Location $FrontendRoot

if (Get-Command npm -ErrorAction SilentlyContinue) {
    $env:npm_config_yes = "true"
    
    # Pipes an 'n' (No) response directly into the prompt to dismiss the installation offer automatically
    cmd /c "echo n | npm create vite@latest . -- --template vue-ts"
    
    Remove-Item Env:\npm_config_yes
} else {
    Write-Host "Warning: npm could not be found. Please install Node.js to initialize the frontend folder." -ForegroundColor Yellow
}

Pop-Location

Step "Creating Auxiliary Repository Folders"
@(
"docs/adr",
"docs/architecture",
"docs/specifications",
"docs/vision",
"docs/backlog",
"docs/onboarding",
"docs/engineering",
"docker/compose",
"scripts",
"tools/Aip.Generator"
) | ForEach-Object {
    New-Item -ItemType Directory -Force -Path (Join-Path $RepoRoot $_) | Out-Null
}

Write-Host ""
Write-Host "Initialization complete. Both Backend and Frontend are fully scaffolded!" -ForegroundColor Green