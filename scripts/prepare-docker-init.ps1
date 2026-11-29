# =============================================================================
# prepare-docker-init.ps1
# Generate MySQL init SQL files for Docker first-boot import.
#
# DB name strategy (matches what the code actually connects to, zero code change):
#   - huolingwms_nacos   <- base-nacos.nb3    (Nacos config/registry, root/${DB_PASSWORD:root})
#   - base-boot          <- huolingwms.nb3    (business DB, root/root)
#   - base-xxl_job       <- tables_xxl_job.sql(XXL-Job DB, root/${DB_PASSWORD:root})
# =============================================================================
param(
    [string]$ProjectRoot = 'D:\projrct\HL\code\WMS'
)

$ErrorActionPreference = 'Stop'
$enc = New-Object System.Text.UTF8Encoding($false)
$BT = [char]96   # backtick char, avoids PowerShell escape conflicts

$initDir = Join-Path $ProjectRoot 'docker\mysql\init'
New-Item -ItemType Directory -Force -Path $initDir | Out-Null

# 1) create databases
$db = "CREATE DATABASE IF NOT EXISTS ${BT}huolingwms_nacos${BT}  DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;`n" +
      "CREATE DATABASE IF NOT EXISTS ${BT}base-boot${BT}     DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;`n" +
      "CREATE DATABASE IF NOT EXISTS ${BT}base-xxl_job${BT}  DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;`n"
[System.IO.File]::WriteAllText((Join-Path $initDir '00_create_databases.sql'), $db, $enc)

# 2) helper: prepend "USE db;" header to an SQL file
function Add-UseHeader([string]$src, [string]$dst, [string]$dbName) {
    $content = [System.IO.File]::ReadAllText($src, [System.Text.Encoding]::UTF8)
    $header = "USE ${BT}$dbName${BT};`nSET NAMES utf8mb4;`nSET FOREIGN_KEY_CHECKS = 0;`n`n"
    $body = $content -replace '(?m)^SET NAMES utf8mb4;\r?\n', ''
    $body = $body -replace '(?m)^SET FOREIGN_KEY_CHECKS = 0;\r?\n', ''
    $body = $body -replace '(?m)^SET FOREIGN_KEY_CHECKS = 1;\r?\n', ''
    [System.IO.File]::WriteAllText($dst, ($header + $body + "`nSET FOREIGN_KEY_CHECKS = 1;`n"), $enc)
    Write-Output ("  generated {0} ({1} KB)" -f (Split-Path $dst -Leaf), [math]::Round((Get-Item $dst).Length/1KB,1))
}

Write-Output 'Generating init SQL...'

# 3) Nacos DB
Add-UseHeader (Join-Path $ProjectRoot 'huoling-wms\db\base-nacos.sql') (Join-Path $initDir '01_nacos.sql') 'huolingwms_nacos'

# 3.1) fix business-service connection addresses inside Nacos config center (127.0.0.1 -> container names)
$nacosFile = Join-Path $initDir '01_nacos.sql'
$nc = [System.IO.File]::ReadAllText($nacosFile, [System.Text.Encoding]::UTF8)
$nc = $nc -replace 'jdbc:mysql://127\.0\.0\.1:3306/base-boot', 'jdbc:mysql://mysql:3306/base-boot'
$nc = $nc -replace 'host: 127\.0\.0\.1', 'host: redis'
$nc = $nc -replace 'address: 127\.0\.0\.1:6379', 'address: redis:6379'
[System.IO.File]::WriteAllText($nacosFile, $nc, $enc)
Write-Output '  fixed business connection addresses in 01_nacos.sql (127.0.0.1 -> mysql/redis)'

# 4) business DB
Add-UseHeader (Join-Path $ProjectRoot 'huoling-wms\db\huolingwms.sql') (Join-Path $initDir '02_baseboot.sql') 'base-boot'

# 5) XXL-Job DB (original script uses db name xxl_job, rename to base-xxl_job)
$xxlSrc = Join-Path $ProjectRoot 'huoling-wms\java\base-cloud-module\base-cloud-xxljob\doc\db\tables_xxl_job.sql'
$xxl = [System.IO.File]::ReadAllText($xxlSrc, [System.Text.Encoding]::UTF8)
$xxl = $xxl.Replace("${BT}xxl_job${BT}", "${BT}base-xxl_job${BT}")
$createDbLine = 'CREATE database if NOT EXISTS ' + $BT + 'base-xxl_job' + $BT + ' default character set utf8mb4 collate utf8mb4_unicode_ci;'
$xxl = $xxl.Replace($createDbLine, '-- db renamed to base-xxl_job (created by 00_create_databases.sql)')
$useLine = 'use ' + $BT + 'base-xxl_job' + $BT + ';'
$xxl = $xxl.Replace($useLine, '')
$setNamesLine = 'SET NAMES utf8mb4;'
$xxl = $xxl.Replace($setNamesLine, 'USE ' + $BT + 'base-xxl_job' + $BT + ';' + [char]10 + $setNamesLine)
[System.IO.File]::WriteAllText((Join-Path $initDir '03_xxljob.sql'), $xxl, $enc)
Write-Output ("  generated 03_xxljob.sql ({0} KB)" -f [math]::Round((Get-Item (Join-Path $initDir '03_xxljob.sql')).Length/1KB,1))

Write-Output ''
Write-Output ("All done. Init dir: $initDir")
Get-ChildItem $initDir -File | Select-Object Name, @{n='KB';e={[math]::Round($_.Length/1KB,1)}} | Format-Table -AutoSize
