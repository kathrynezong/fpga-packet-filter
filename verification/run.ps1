$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$build = Join-Path $root 'sim_build'
New-Item -ItemType Directory -Force -Path $build | Out-Null

function Invoke-Checked {
    param([string]$Program, [string[]]$Arguments)
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Program exited with $LASTEXITCODE" }
}

Push-Location $build
try {
    if (-not (Test-Path work)) { Invoke-Checked vlib @('work') }
    $sources = @(
        Get-ChildItem (Join-Path $root 'rtl') -Filter '*.sv' |
            ForEach-Object FullName
        Get-ChildItem (Join-Path $root 'verification/unit') -Filter '*.sv' |
            ForEach-Object FullName
    )
    Invoke-Checked python @((Join-Path $root 'verification/generate_vectors.py'), 'classifier_vectors.txt')
    Invoke-Checked vlog (@('-sv') + $sources)
    foreach ($bench in @('uart_echo_tb', 'top_tb', 'uart_frame_echo_tb', 'ipv4_classifier_tb')) {
        $output = & vsim -c -onfinish stop "work.$bench" -do 'run -all; quit -code 0'
        $output | Write-Output
        if ($LASTEXITCODE -ne 0 -or ($output -join "`n") -notmatch 'PASS:' -or
            ($output -match 'Fatal:|Error:')) {
            throw "Simulation failed: $bench"
        }
    }
} finally {
    Pop-Location
}
