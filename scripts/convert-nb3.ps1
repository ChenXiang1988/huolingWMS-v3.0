# =============================================================================
# convert-nb3.ps1
# 将 Navicat 备份文件 (.nb3) 转换为标准 MySQL SQL 脚本。
#
# .nb3 格式说明：
#   - 本质是一个 tar 归档，内含：
#     * meta.json                  —— 顶层清单（Schema 名 + 对象列表 + UUID 映射）
#     * <uuid>.meta.json.gz        —— 每个对象的元数据（Name/Type/DDL/Fields/TriggerDDL）
#     * <uuid>.data.00000.sql.gz   —— 表数据（纯 VALUES 元组，无 INSERT 头）
#
# 用法：
#   powershell -ExecutionPolicy Bypass -File convert-nb3.ps1 `
#       -Nb3Path  <输入 .nb3 路径> `
#       -OutSql   <输出 .sql 路径>
# =============================================================================
param(
    [Parameter(Mandatory = $true)][string]$Nb3Path,
    [Parameter(Mandatory = $true)][string]$OutSql
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression

function Read-GzText([string]$Path) {
    $fs = [System.IO.File]::OpenRead($Path)
    try {
        $gz = New-Object System.IO.Compression.GZipStream($fs, [System.IO.Compression.CompressionMode]::Decompress)
        $sr = New-Object System.IO.StreamReader($gz, [System.Text.Encoding]::UTF8)
        try { return $sr.ReadToEnd() } finally { $sr.Close() }
    }
    finally { $fs.Close() }
}

# 1. 解包 tar 到临时目录
$tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("nb3_" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp | Out-Null
try {
    & tar -xf $Nb3Path -C $tmp 2>$null
    if ($LASTEXITCODE -ne 0) { throw "tar 解包失败: $Nb3Path" }

    $metaPath = Join-Path $tmp 'meta.json'
    if (-not (Test-Path $metaPath)) { throw "未找到顶层 meta.json" }

    $top = [System.IO.File]::ReadAllText($metaPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
    $schema = $top.Schema

    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine("-- =====================================================================")
    [void]$sb.AppendLine("-- 自动生成的数据库脚本")
    [void]$sb.AppendLine("-- 来源: $Nb3Path")
    [void]$sb.AppendLine("-- Schema: $schema")
    [void]$sb.AppendLine("-- =====================================================================")
    [void]$sb.AppendLine("SET NAMES utf8mb4;")
    [void]$sb.AppendLine("SET FOREIGN_KEY_CHECKS = 0;")
    [void]$sb.AppendLine("")

    # 2. 按类型分组，保证依赖顺序：Table(+Trigger) -> View -> Procedure
    $tables = @($top.Objects | Where-Object { $_.Type -eq 'Table' })
    $views  = @($top.Objects | Where-Object { $_.Type -eq 'View' })
    $procs  = @($top.Objects | Where-Object { $_.Type -eq 'Procedure' })

    function Append-Object($obj) {
        $mPath = Join-Path $tmp ($obj.UUID + '.meta.json.gz')
        $dPath = Join-Path $tmp ($obj.UUID + '.data.00000.sql.gz')
        $meta = Read-GzText $mPath | ConvertFrom-Json

        $ddl = [string]$meta.DDL
        if ($ddl) {
            [void]$sb.AppendLine($ddl.TrimEnd())
            [void]$sb.AppendLine(";")
            [void]$sb.AppendLine("")
        }

        # 触发器（若存在），用 DELIMITER 包裹
        if ($meta.TriggerDDL -and $meta.TriggerDDL.Count -gt 0) {
            foreach ($tr in $meta.TriggerDDL) {
                [void]$sb.AppendLine("DELIMITER ;;")
                [void]$sb.AppendLine($tr.TrimEnd() + " ;;")
                [void]$sb.AppendLine("DELIMITER ;")
                [void]$sb.AppendLine("")
            }
        }

        # 表数据
        if ($obj.Type -eq 'Table' -and (Test-Path $dPath)) {
            $data = Read-GzText $dPath
            $data = $data.Trim()
            if ($data) {
                # 数据文件为多行 VALUES 元组 "(...)\n(...)"，转成单条 INSERT
                $rows = $data -replace '\r\n', "`n"
                $rows = $rows -replace '\n+', "`n"
                $rows = $rows.TrimEnd("`n")
                $values = ($rows -split "`n") -join ', '
                # 字段列表
                $fields = ($meta.Fields | ForEach-Object { "``$_``" }) -join ', '
                [void]$sb.AppendLine("INSERT INTO ``$($meta.Name)`` ($fields) VALUES $values;")
                [void]$sb.AppendLine("")
            }
        }
    }

    foreach ($o in $tables) { Append-Object $o }
    foreach ($o in $views)  { Append-Object $o }
    foreach ($o in $procs)  {
        # 存储过程 DDL 内部分号需要 DELIMITER 包裹
        $mPath = Join-Path $tmp ($o.UUID + '.meta.json.gz')
        $meta = Read-GzText $mPath | ConvertFrom-Json
        $ddl = [string]$meta.DDL
        if ($ddl) {
            [void]$sb.AppendLine("DELIMITER ;;")
            [void]$sb.AppendLine($ddl.TrimEnd() + " ;;")
            [void]$sb.AppendLine("DELIMITER ;")
            [void]$sb.AppendLine("")
        }
    }

    [void]$sb.AppendLine("SET FOREIGN_KEY_CHECKS = 1;")

    # 3. 写出（UTF-8 无 BOM）
    $enc = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($OutSql, $sb.ToString(), $enc)
    Write-Output "OK: 已生成 $OutSql  ($([math]::Round((Get-Item $OutSql).Length/1KB,1)) KB)"
}
finally {
    if (Test-Path $tmp) { Remove-Item -Recurse -Force $tmp }
}
