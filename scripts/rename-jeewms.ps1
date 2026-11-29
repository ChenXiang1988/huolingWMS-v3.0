# =============================================================================
# rename-huolingwms.ps1
# 批量替换项目内所有 huolingwms 相关标识为 huolingwms / huolingWMS / 货灵WMS。
#
# 替换规则（长字符串优先，避免子串误伤）：
#   huolingwms_nacos      -> huolingwms_nacos   (库名)
#   huoling-wms      -> huoling-wms        (目录名)
#   huolingwms-mysql-data -> huolingwms-mysql-data (容器/卷名)
#   huolingwms-*          -> huolingwms-*       (容器/镜像名)
#   货灵WMS      -> 货灵WMS            (界面显示名)
#   huolingWMS / huolingWMS   -> huolingWMS         (品牌名)
#   huolingwms            -> huolingwms         (包名/URL 前缀/其余)
# =============================================================================
param(
    [string]$Root = 'D:\projrct\HL\code\WMS'
)

$ErrorActionPreference = 'Stop'

$extensions = @('*.java','*.xml','*.vue','*.js','*.yml','*.yaml','*.properties','*.ps1','*.conf','*.json','*.html','*.sql')

# 长字符串优先（有序列表，避免哈希表大小写不敏感问题）
$replacements = New-Object System.Collections.Generic.List[object]
$replacements.Add([pscustomobject]@{ Old = 'huolingwms_nacos';      New = 'huolingwms_nacos' })
$replacements.Add([pscustomobject]@{ Old = 'huoling-wms';      New = 'huoling-wms' })
$replacements.Add([pscustomobject]@{ Old = 'huolingwms-mysql-data'; New = 'huolingwms-mysql-data' })
$replacements.Add([pscustomobject]@{ Old = 'huolingwms-gateway';    New = 'huolingwms-gateway' })
$replacements.Add([pscustomobject]@{ Old = 'huolingwms-nacos';      New = 'huolingwms-nacos' })
$replacements.Add([pscustomobject]@{ Old = 'huolingwms-xxljob';     New = 'huolingwms-xxljob' })
$replacements.Add([pscustomobject]@{ Old = 'huolingwms-busin';      New = 'huolingwms-busin' })
$replacements.Add([pscustomobject]@{ Old = 'huolingwms-system';     New = 'huolingwms-system' })
$replacements.Add([pscustomobject]@{ Old = 'huolingwms-mysql';      New = 'huolingwms-mysql' })
$replacements.Add([pscustomobject]@{ Old = 'huolingwms-redis';      New = 'huolingwms-redis' })
$replacements.Add([pscustomobject]@{ Old = 'huolingwms-web';        New = 'huolingwms-web' })
$replacements.Add([pscustomobject]@{ Old = '货灵WMS';      New = '货灵WMS' })
$replacements.Add([pscustomobject]@{ Old = 'huolingWMS';            New = 'huolingWMS' })
$replacements.Add([pscustomobject]@{ Old = 'huolingWMS';            New = 'huolingWMS' })
$replacements.Add([pscustomobject]@{ Old = 'huolingwms';            New = 'huolingwms' })

$files = Get-ChildItem -Path $Root -Recurse -File -Include $extensions -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -notmatch 'node_modules|\\dist\\|\\target\\' }

$utf8Bom = New-Object System.Text.UTF8Encoding($true)
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$changed = 0
foreach ($f in $files) {
    $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
    $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)

    $content = if ($hasBom) {
        [System.Text.Encoding]::UTF8.GetString($bytes, 3, $bytes.Length - 3)
    } else {
        [System.Text.Encoding]::UTF8.GetString($bytes)
    }

    $original = $content
    foreach ($r in $replacements) {
        $content = $content.Replace($r.Old, $r.New)
    }

    if ($content -ne $original) {
        $enc = if ($hasBom) { $utf8Bom } else { $utf8NoBom }
        [System.IO.File]::WriteAllText($f.FullName, $content, $enc)
        $changed++
    }
}

Write-Output "处理文件总数: $($files.Count)"
Write-Output "发生替换的文件数: $changed"
