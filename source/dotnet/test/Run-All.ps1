# Runs every scenario in 64-bit and 32-bit Windows PowerShell, the two side by side (they share nothing but the
# clipboard, where only text is put back). Within one bitness the scenarios share a browser folder, so they run in turn.
# Windows flash on the screen.
$one = {
    param($folder, $port, $scenarios, $script)
    foreach ($scenario in $scenarios) {
        "=== $folder $scenario"
        $clock = [Diagnostics.Stopwatch]::StartNew()
        & "$env:windir\$folder\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -STA -ExecutionPolicy Bypass -File $script -Scenario $scenario -Port $port
        "exit code $LASTEXITCODE after $([math]::Round($clock.Elapsed.TotalSeconds, 1)) s"
    }
}
$jobs = @(
    Start-Job $one -ArgumentList 'System32', 9333, @('main', 'missing-runtime', 'files', 'built-program', 'shadow-copy', 'no-poll', 'exit-while-open', 'dropped', 'idle', 'domain', 'cold', 'preload', 'preload-then-open', 'exit-after-preload'), "$PSScriptRoot\Test-Host.ps1"
    Start-Job $one -ArgumentList 'SysWOW64', 9444, @('missing-runtime', 'files', 'built-program', 'shadow-copy', 'no-poll', 'exit-while-open', 'dropped', 'idle', 'domain', 'cold', 'preload', 'preload-then-open', 'exit-after-preload', 'main'), "$PSScriptRoot\Test-Host.ps1"
)
$lines = $jobs | ForEach-Object { $_ | Receive-Job -Wait -AutoRemoveJob }
$lines
Get-ChildItem $env:TEMP -Filter 'ColorPickerHostTest-*' -Directory | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
"PASS: $(@($lines -match '^PASS').Count)  FAIL: $(@($lines -match '^FAIL').Count)  scenarios that ended with an error: $(@($lines -match '^exit code [^0]').Count)"
