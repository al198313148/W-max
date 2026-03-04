@echo off
setlocal enabledelayedexpansion

:: 设置文件路径
set "filePath=D:\awalife_config\TestAnalyzeProcess\SpeciesConfig.json"
set "backupPath=%filePath%.bak"
set "startUIPath=D:\awalife\FormedElementAnalysis\startUI.bat"

:: 检查文件是否存在
if not exist "%filePath%" (
    echo 错误：文件不存在 "%filePath%"
    pause
    exit /b 1
)

:: 备份原文件
echo 正在备份文件到 %backupPath% ...
copy "%filePath%" "%backupPath%" >nul
if errorlevel 1 (
    echo 备份失败，请检查权限或磁盘空间。
    pause
    exit /b 1
)

echo 正在分析 JSON 文件并修改 IsSmallFocusMaxToAi 字段为 false ...
echo.

:: 使用 PowerShell 直接执行修改
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "$ErrorActionPreference = 'Stop';" ^
    "$file = '%filePath:\=\\%%';" ^
    "$content = Get-Content $file -Raw -Encoding UTF8;" ^
    "Write-Host '文件加载成功，开始解析...';" ^
    "$json = $content | ConvertFrom-Json;" ^
    "$groupKeys = @{" ^
        "'血液新血and双血' = @('Blood_New_Cat_Left','Blood_New_Cat_Right','Blood_New_Dog_Left','Blood_New_Dog_Right');" ^
        "'粪便' = @('Faeces_Cat_Left','Faeces_Cat_Right','Faeces_Dog_Left','Faeces_Dog_Right');" ^
        "'粪便增强' = @('Faeces_CatPro_Left','Faeces_CatPro_Right','Faeces_DogPro_Left','Faeces_DogPro_Right');" ^
        "'尿液' = @('Urine_Cat_Left','Urine_Cat_Right','Urine_Dog_Left','Urine_Dog_Right')" ^
    "};" ^
    "$keyToGroup = @{};" ^
    "foreach ($g in $groupKeys.Keys) { foreach ($k in $groupKeys[$g]) { $keyToGroup[$k] = $g } };" ^
    "$groupStats = @{};" ^
    "foreach ($g in $groupKeys.Keys) { $groupStats[$g] = @{ Total = 0; FalseCount = 0 } };" ^
    "$modifiedCount = 0;" ^
    "function TraverseAndModify { param($obj) " ^
        "if ($null -eq $obj) { return };" ^
        "if ($obj -is [array]) { foreach ($item in $obj) { TraverseAndModify $item } }" ^
        "elseif ($obj -is [PSCustomObject]) {" ^
            "if ($obj.PSObject.Properties.Name -contains 'Key') {" ^
                "$keyValue = $obj.Key;" ^
                "if ($keyToGroup.ContainsKey($keyValue)) {" ^
                    "$group = $keyToGroup[$keyValue];" ^
                    "$currentValue = $obj.IsSmallFocusMaxToAi;" ^
                    "Write-Host ('键 {0} 的当前 IsSmallFocusMaxToAi = {1}' -f $keyValue, $currentValue);" ^
                    "$groupStats[$group].Total++;" ^
                    "if ($currentValue -eq $false) {" ^
                        "Write-Host '  已经是 false，无需修改' -ForegroundColor Yellow;" ^
                        "$groupStats[$group].FalseCount++;" ^
                    "} else {" ^
                        "$obj.IsSmallFocusMaxToAi = $false;" ^
                        "Write-Host '  已修改为 false' -ForegroundColor Green;" ^
                        "$groupStats[$group].FalseCount++;" ^
                        "$script:modifiedCount++;" ^
                    "}" ^
                "}" ^
            "};" ^
            "foreach ($prop in $obj.PSObject.Properties) { TraverseAndModify $prop.Value }" ^
        "}" ^
    "};" ^
    "TraverseAndModify $json;" ^
    "if ($modifiedCount -gt 0) {" ^
        "$json | ConvertTo-Json -Depth 10 | Set-Content $file -Encoding UTF8;" ^
        "Write-Host ('`n成功修改 {0} 个字段，已保存到文件。' -f $modifiedCount) -ForegroundColor Green;" ^
    "} else {" ^
        "Write-Host '`n没有字段需要修改（可能所有目标字段已经是 false 或不存在）。' -ForegroundColor Cyan;" ^
    "};" ^
    "Write-Host '`n分组修改状态：';" ^
    "foreach ($g in $groupKeys.Keys) {" ^
        "$stats = $groupStats[$g];" ^
        "if ($stats.Total -eq 0) { Write-Host ('{0} （未找到任何匹配项）' -f $g) -ForegroundColor Yellow }" ^
        "elseif ($stats.FalseCount -eq $stats.Total) { Write-Host ('{0} （√）' -f $g) -ForegroundColor Green }" ^
        "else { Write-Host ('{0} （部分未修改：{1}/{2}）' -f $g, $stats.FalseCount, $stats.Total) -ForegroundColor Red }" ^
    "}"

if %errorlevel% equ 0 (
    echo.
    echo 操作完成。请检查上方输出确认修改情况。
) else (
    echo.
    echo 修改过程中出现错误，请根据错误信息排查。
)

:: 关闭相关进程
echo.
echo 正在关闭相关进程...
powershell -NoProfile -Command "Get-Process | Where-Object { $_.ProcessName -eq 'FormedElementAnalysis' -or $_.ProcessName -eq 'TestAnalyzeProcess' -or $_.ProcessName -like 'rpc_*' } | Stop-Process -Force -ErrorAction SilentlyContinue"
echo 进程关闭操作完成。

:: 启动 startUI.bat
echo.
echo 正在启动 startUI.bat ...
if exist "%startUIPath%" (
    start "" "%startUIPath%"
    echo startUI.bat 已启动。
) else (
    echo 警告：找不到 startUI.bat 文件，请检查路径：%startUIPath%
)

pause