$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$env:PYTHONIOENCODING = "utf-8"

if (Test-Path ".\.venv\Scripts\python.exe") {
    $pythonCmd = ".\.venv\Scripts\python.exe"
} elseif (Get-Command py -ErrorAction SilentlyContinue) {
    $pythonCmd = "py"
} else {
    $pythonCmd = "python"
}

$binPath = "copy_array.bin"
$srcDump = "dump_stage3_src.xml"
$dstDump = "dump_stage3_dst.xml"
$expectedValues = @("10", "20", "30", "40", "50")

try {
    & $pythonCmd src/main.py tests/copy_array.yaml $binPath
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Assembler failed."
        exit 1
    }

    $null = & $pythonCmd src/interpreter.py $binPath $srcDump 100:104
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Interpreter failed (source range)."
        exit 1
    }

    & $pythonCmd src/interpreter.py $binPath $dstDump 200:204
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Interpreter failed (destination range)."
        exit 1
    }

    [xml]$srcDoc = Get-Content $srcDump -Raw -Encoding UTF8
    [xml]$dstDoc = Get-Content $dstDump -Raw -Encoding UTF8
    $srcCells = @($srcDoc.memory.cell)
    $dstCells = @($dstDoc.memory.cell)

    $srcList = ($srcCells | ForEach-Object { $_.InnerText }) -join ", "
    $dstList = ($dstCells | ForEach-Object { $_.InnerText }) -join ", "
    Write-Host "Initial array (100..104): [$srcList]"
    Write-Host "Copied array  (200..204): [$dstList]"
    Write-Host (Get-Content $dstDump -Raw -Encoding UTF8)

    if ($dstCells.Count -ne $expectedValues.Count) {
        Write-Error "Unexpected cell count in XML dump."
        exit 1
    }

    for ($i = 0; $i -lt $expectedValues.Count; $i++) {
        $expectedAddr = [string](200 + $i)
        $actualAddr = $dstCells[$i].address
        $actualVal = $dstCells[$i].InnerText
        if ($actualAddr -ne $expectedAddr -or
            $actualVal -ne $expectedValues[$i]) {
            Write-Error "Mismatch at addr=$actualAddr val=$actualVal."
            exit 1
        }
    }

    Write-Host "Stage 3 test passed."
}
finally {
    foreach ($tmpFile in @($binPath, $srcDump, $dstDump)) {
        if (Test-Path $tmpFile) {
            Remove-Item $tmpFile -Force
        }
    }
}