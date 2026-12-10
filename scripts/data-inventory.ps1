# ============================================================================
#  data-inventory.ps1 - knowledge/data inventory across PG, Neo4j and Qdrant
#
#  Produces docs\data-inventory.md with:
#    * PostgreSQL counts: classic_texts (total / distinct books / top books),
#      herbs, prescriptions, syndromes, symptoms, diseases, medical_relations
#      (relation distribution), icd10_codes, drug_labels, lab_reference_ranges
#    * Neo4j node counts by label and relationship counts by type
#    * Qdrant collections and point counts
#    * data_sources registry rows
#    * a coverage matrix split into TCM system / Western system / fusion capabilities
#      / disease relations / ICD / drug labels / lab ranges) with reference
#      targets and explicit gaps
#
#  Missing tables (feature not imported yet) are reported as "N/A" instead of
#  failing, so the inventory can be generated while data imports are running.
#
#  The script only reads data (psql SELECT, cypher-shell MATCH, Qdrant GET).
#
#  Usage:
#    powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\data-inventory.ps1
# ============================================================================

[CmdletBinding()]
param(
    [string]$PgContainer = 'zhongyi-postgres',
    [string]$PgUser      = 'zhongyi',
    [string]$PgDb        = 'zhongyi_db',
    [string]$Neo4jContainer = 'zhongyi-neo4j',
    [string]$Neo4jUser   = 'neo4j',
    [string]$Neo4jPass   = 'zhongyi_neo4j_2026',
    [string]$QdrantBase  = 'http://localhost:7645',
    [string]$ApiBase     = 'http://localhost:7640',
    [string]$ReportPath  = ''
)

$ErrorActionPreference = 'Continue'
$script:Root = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrEmpty($ReportPath)) {
    $ReportPath = Join-Path $script:Root 'docs\data-inventory.md'
}

function Invoke-Psql {
    param([string]$Sql)
    $out = & docker exec $PgContainer psql -U $PgUser -d $PgDb -t -A -F '|' -c $Sql 2>$null
    $code = $LASTEXITCODE
    $lines = @()
    foreach ($line in @($out)) {
        $text = [string]$line
        if ($null -ne $text -and $text.Trim() -ne '') { $lines += $text }
    }
    return [pscustomobject]@{ Ok = ($code -eq 0); Lines = $lines }
}

function Test-Table {
    param([string]$Table)
    $r = Invoke-Psql -Sql ("SELECT to_regclass('public." + $Table + "');")
    if (-not $r.Ok -or $r.Lines.Count -eq 0) { return $false }
    return (-not [string]::IsNullOrEmpty($r.Lines[0].Trim()))
}

function Get-TableCount {
    param([string]$Table)
    if (-not (Test-Table -Table $Table)) { return -1 }
    $r = Invoke-Psql -Sql ("SELECT count(*) FROM " + $Table + ";")
    if (-not $r.Ok -or $r.Lines.Count -eq 0) { return -1 }
    try { return [int]$r.Lines[0].Trim() } catch { return -1 }
}

function Get-TableColumns {
    param([string]$Table)
    $r = Invoke-Psql -Sql ("SELECT column_name FROM information_schema.columns WHERE table_schema='public' AND table_name='" + $Table + "' ORDER BY ordinal_position;")
    if (-not $r.Ok) { return @() }
    return @($r.Lines)
}

function Invoke-Cypher {
    param([string]$Query)
    $out = & docker exec $Neo4jContainer cypher-shell -u $Neo4jUser -p $Neo4jPass --format plain $Query 2>$null
    $code = $LASTEXITCODE
    $lines = @()
    foreach ($line in @($out)) {
        $text = [string]$line
        if ($null -ne $text -and $text.Trim() -ne '') { $lines += $text }
    }
    return [pscustomobject]@{ Ok = ($code -eq 0); Lines = $lines }
}

function Get-QdrantCollections {
    $result = @()
    try {
        $cols = Invoke-RestMethod -Uri ($QdrantBase + '/collections') -TimeoutSec 10
        foreach ($c in @($cols.result.collections)) {
            $name = [string]$c.name
            $points = -1
            try {
                $info = Invoke-RestMethod -Uri ($QdrantBase + '/collections/' + $name) -TimeoutSec 10
                if ($null -ne $info.result -and $null -ne $info.result.points_count) { $points = [int]$info.result.points_count }
            } catch { }
            $result += [pscustomobject]@{ Name = $name; Points = $points }
        }
    } catch { }
    return $result
}

function Format-Count {
    param($Value)
    if ($null -eq $Value -or $Value -lt 0) { return 'N/A' }
    return [string]$Value
}

function Get-StatusAgainstTarget {
    param($Current, [int]$Target)
    if ($null -eq $Current -or $Current -lt 0) { return 'N/A (table not created)' }
    if ($Current -ge $Target) { return 'OK (>= target)' }
    return 'GAP (' + $Current + ' < ' + $Target + ')'
}

# ---------------------------------------------------------------------------
# collect
# ---------------------------------------------------------------------------
$time = Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'
$pgOk = $true
$counts = [ordered]@{}
foreach ($t in @('classic_texts', 'herbs', 'prescriptions', 'syndromes', 'symptoms', 'diseases', 'medical_relations', 'icd10_codes', 'drug_labels', 'lab_reference_ranges', 'cpm_medicines', 'guideline_docs', 'medical_records', 'tongue_image_samples', 'health_topics', 'drug_products', 'drug_interactions', 'icd10cm_codes', 'clinical_consents', 'clinical_audit_events', 'clinical_escalations', 'clinical_consultations', 'clinical_questionnaires', 'clinical_rule_reviews', 'clinical_privacy_requests', 'knowledge_harvest_runs', 'knowledge_staging', 'knowledge_harvest_cursors')) {
    $counts[$t] = Get-TableCount -Table $t
}

# Western-system specific counts (tables/columns appear after task-63/64/65 imports).
$healthTopicsBySource = @()
$healthTopicsByCategory = @()
if ($counts['health_topics'] -ge 0) {
    $r = Invoke-Psql -Sql "SELECT source, count(*) FROM health_topics GROUP BY source ORDER BY count(*) DESC;"
    if ($r.Ok) {
        foreach ($line in $r.Lines) {
            $parts = $line -split '\|'
            if ($parts.Length -ge 2) { $healthTopicsBySource += [pscustomobject]@{ Key = [string]$parts[0]; Count = [string]$parts[1] } }
        }
    }
    $r2 = Invoke-Psql -Sql "SELECT category, count(*) FROM health_topics GROUP BY category ORDER BY count(*) DESC LIMIT 20;"
    if ($r2.Ok) {
        foreach ($line in $r2.Lines) {
            $parts = $line -split '\|'
            if ($parts.Length -ge 2) { $healthTopicsByCategory += [pscustomobject]@{ Key = [string]$parts[0]; Count = [string]$parts[1] } }
        }
    }
}
$westernDiseaseCount = -1
if ($counts['diseases'] -ge 0) {
    $dcols = Get-TableColumns -Table 'diseases'
    if ($dcols -contains 'source') {
        $r = Invoke-Psql -Sql "SELECT count(*) FROM diseases WHERE source LIKE 'western%';"
        if ($r.Ok -and $r.Lines.Count -gt 0) { $westernDiseaseCount = [int]$r.Lines[0].Trim() }
    }
}
if ($westernDiseaseCount -lt 0 -and (Test-Table -Table 'western_diseases')) {
    $westernDiseaseCount = Get-TableCount -Table 'western_diseases'
}
$icd10cmCount = -1
if (Test-Table -Table 'icd10cm_codes') {
    $icd10cmCount = Get-TableCount -Table 'icd10cm_codes'
} elseif ($counts['icd10_codes'] -ge 0) {
    $icols = Get-TableColumns -Table 'icd10_codes'
    if ($icols -contains 'source') {
        $r = Invoke-Psql -Sql "SELECT count(*) FROM icd10_codes WHERE source='icd10cm';"
        if ($r.Ok -and $r.Lines.Count -gt 0) { $icd10cmCount = [int]$r.Lines[0].Trim() }
    }
}
$icd10WhoCount = -1
if ($counts['icd10_codes'] -ge 0) {
    $icols2 = Get-TableColumns -Table 'icd10_codes'
    if ($icols2 -contains 'source') {
        $r = Invoke-Psql -Sql "SELECT count(*) FROM icd10_codes WHERE source IS NULL OR source <> 'icd10cm';"
        if ($r.Ok -and $r.Lines.Count -gt 0) { $icd10WhoCount = [int]$r.Lines[0].Trim() }
    } else {
        $icd10WhoCount = $counts['icd10_codes']
    }
}

# Tongue image datasets (TongueBench / TMC-Tongue / TongueProject / TCM-Vision / Ladder)
$tongueByDataset = @()
$tongueLabelCount = -1
$tongueTotal = $counts['tongue_image_samples']
$tongueStorage = 'N/A'
if ($counts['tongue_image_samples'] -ge 0) {
    $r = Invoke-Psql -Sql "SELECT dataset, count(*) FROM tongue_image_samples GROUP BY dataset ORDER BY count(*) DESC;"
    if ($r.Ok) {
        foreach ($line in $r.Lines) {
            $parts = $line -split '\|'
            if ($parts.Length -ge 2) { $tongueByDataset += [pscustomobject]@{ Dataset = [string]$parts[0]; Images = [string]$parts[1] } }
        }
    }
    $r2 = Invoke-Psql -Sql "SELECT count(DISTINCT labels::text) FROM tongue_image_samples;"
    if ($r2.Ok -and $r2.Lines.Count -gt 0) { $tongueLabelCount = [int]$r2.Lines[0].Trim() }
    $du = & docker exec zhongyi-backend sh -c "du -sh /app/uploads/tongue_datasets 2>/dev/null || du -sh /app/uploads 2>/dev/null" 2>$null
    if ($LASTEXITCODE -eq 0 -and $null -ne $du) {
        $duText = (($du | Out-String).Trim() -split "`n")[0]
        if (-not [string]::IsNullOrEmpty($duText)) { $tongueStorage = $duText.Trim() }
    }
}
$tongueDetected = @()
foreach ($d in $tongueByDataset) { $tongueDetected += [string]$d.Dataset }
$tongueMissing = @()
foreach ($expected in @('tonguebench', 'tmc-tongue', 'tongueproject', 'tcm-vision', 'ladder')) {
    $found = $false
    foreach ($d in $tongueDetected) { if ($d.ToLower() -like ('*' + $expected + '*')) { $found = $true } }
    if (-not $found) { $tongueMissing += $expected }
}

# classic texts details
$classicTitles = @()
$classicTitleCount = -1
$classicTop = @()
if ($counts['classic_texts'] -ge 0) {
    $r = Invoke-Psql -Sql "SELECT count(DISTINCT title) FROM classic_texts;"
    if ($r.Ok -and $r.Lines.Count -gt 0) { $classicTitleCount = [int]$r.Lines[0].Trim() }
    $r2 = Invoke-Psql -Sql "SELECT title, count(*) FROM classic_texts GROUP BY title ORDER BY count(*) DESC LIMIT 15;"
    if ($r2.Ok) {
        foreach ($line in $r2.Lines) {
            $parts = $line -split '\|'
            if ($parts.Length -ge 2) {
                $classicTitles += [string]$parts[0]
                $classicTop += [pscustomobject]@{ Title = [string]$parts[0]; Count = [string]$parts[1] }
            }
        }
    }
}
$baselineBooks = @(
    ([string][char]0x9EC4 + [string][char]0x5E1D + [string][char]0x5185 + [string][char]0x7ECF + '-' + [string][char]0x7D20 + [string][char]0x95EE),
    ([string][char]0x8109 + [string][char]0x7ECF),
    ([string][char]0x91D1 + [string][char]0x532E + [string][char]0x8981 + [string][char]0x7565),
    ([string][char]0x4F24 + [string][char]0x5BD2 + [string][char]0x8BBA),
    ([string][char]0x795E + [string][char]0x519C + [string][char]0x672C + [string][char]0x8349 + [string][char]0x7ECF),
    ([string][char]0x6E29 + [string][char]0x75C5 + [string][char]0x6761 + [string][char]0x8FA8)
)
$newBooks = @($classicTitles | Where-Object { $baselineBooks -notcontains $_ })

# medical_relations distribution
$relationDistribution = @()
if ($counts['medical_relations'] -ge 0) {
    $cols = Get-TableColumns -Table 'medical_relations'
    $relationCol = ''
    foreach ($candidate in @('relation', 'relation_type', 'predicate', 'type', 'edge_type')) {
        if ($cols -contains $candidate) { $relationCol = $candidate; break }
    }
    if (-not [string]::IsNullOrEmpty($relationCol)) {
        $r = Invoke-Psql -Sql ("SELECT " + $relationCol + ", count(*) FROM medical_relations GROUP BY " + $relationCol + " ORDER BY count(*) DESC LIMIT 20;")
        if ($r.Ok) {
            foreach ($line in $r.Lines) {
                $parts = $line -split '\|'
                if ($parts.Length -ge 2) { $relationDistribution += [pscustomobject]@{ Relation = [string]$parts[0]; Count = [string]$parts[1] } }
            }
        }
    }
}

# data_sources
$dataSources = @()
if (Test-Table -Table 'data_sources') {
    $r = Invoke-Psql -Sql "SELECT name, dataset, license, risk_level, record_count FROM data_sources ORDER BY name;"
    if ($r.Ok) {
        foreach ($line in $r.Lines) {
            $parts = $line -split '\|'
            while ($parts.Length -lt 5) { $parts += '' }
            $dataSources += [pscustomobject]@{
                Name = [string]$parts[0]; Dataset = [string]$parts[1]; License = [string]$parts[2];
                Risk = [string]$parts[3]; Records = [string]$parts[4]
            }
        }
    }
} else {
    $pgOk = $false
}

# Neo4j
$neo4jLabels = @()
$neo4jRels = @()
$neo4jOk = $true
$labelResult = Invoke-Cypher -Query "MATCH (n) UNWIND labels(n) AS l RETURN l, count(*) AS c ORDER BY c DESC;"
if ($labelResult.Ok) {
    foreach ($line in $labelResult.Lines) {
        $parts = $line -split ','
        if ($parts.Length -ge 2 -and $parts[0] -notmatch '^l$') {
            $neo4jLabels += [pscustomobject]@{ Label = ($parts[0].Trim() -replace '"', ''); Count = $parts[1].Trim() }
        }
    }
} else { $neo4jOk = $false }
$relResult = Invoke-Cypher -Query "MATCH ()-[r]->() RETURN type(r) AS t, count(*) AS c ORDER BY c DESC;"
if ($relResult.Ok) {
    foreach ($line in $relResult.Lines) {
        $parts = $line -split ','
        if ($parts.Length -ge 2 -and $parts[0] -notmatch '^t$') {
            $neo4jRels += [pscustomobject]@{ Type = ($parts[0].Trim() -replace '"', ''); Count = $parts[1].Trim() }
        }
    }
}

# Qdrant
$qdrant = @(Get-QdrantCollections)

# knowledge stats API (optional cross-check)
$knowledgeStats = $null
try {
    $statsProbe = Invoke-RestMethod -Uri ($ApiBase + '/api/v1/knowledge/stats') -TimeoutSec 10
    if ($null -ne $statsProbe.Data) { $knowledgeStats = $statsProbe.Data }
} catch { }

# ---------------------------------------------------------------------------
# markdown
# ---------------------------------------------------------------------------
$md = New-Object System.Collections.Generic.List[string]
$md.Add('# Knowledge / data inventory')
$md.Add('')
$md.Add('- generated_at: ' + $time)
$md.Add('- sources: PostgreSQL `' + $PgDb + '` / Neo4j (`' + $Neo4jUser + '`) / Qdrant `' + $QdrantBase + '` / API `' + $ApiBase + '`')
$md.Add('- note: tables that do not exist yet are reported as `N/A`; imports may still be running.')
$md.Add('')
$md.Add('## 1. PostgreSQL counts')
$md.Add('')
$md.Add('| table | rows | note |')
$md.Add('|---|---|---|')
$md.Add('| classic_texts | ' + (Format-Count $counts['classic_texts']) + ' | distinct books=' + (Format-Count $classicTitleCount) + ' |')
$md.Add('| herbs | ' + (Format-Count $counts['herbs']) + ' | herbs |')
$md.Add('| prescriptions | ' + (Format-Count $counts['prescriptions']) + ' | prescriptions |')
$md.Add('| syndromes | ' + (Format-Count $counts['syndromes']) + ' | syndromes |')
$md.Add('| symptoms | ' + (Format-Count $counts['symptoms']) + ' | symptoms |')
$md.Add('| diseases | ' + (Format-Count $counts['diseases']) + ' | diseases |')
$md.Add('| medical_relations | ' + (Format-Count $counts['medical_relations']) + ' | medical relations |')
$md.Add('| icd10_codes | ' + (Format-Count $counts['icd10_codes']) + ' | ICD-10 codes |')
$md.Add('| drug_labels | ' + (Format-Count $counts['drug_labels']) + ' | drug labels |')
$md.Add('| lab_reference_ranges | ' + (Format-Count $counts['lab_reference_ranges']) + ' | lab reference ranges |')
$md.Add('| cpm_medicines | ' + (Format-Count $counts['cpm_medicines']) + ' | Chinese patent medicines (CPM) |')
$md.Add('| guideline_docs | ' + (Format-Count $counts['guideline_docs']) + ' | WHO / clinical guideline docs |')
$md.Add('| medical_records | ' + (Format-Count $counts['medical_records']) + ' | TCM case records (TCM case records) |')
$md.Add('| tongue_image_samples | ' + (Format-Count $counts['tongue_image_samples']) + ' | tongue image samples; datasets=' + $tongueByDataset.Count + '; storage=' + $tongueStorage + ' |')
$md.Add('| health_topics | ' + (Format-Count $counts['health_topics']) + ' | western consumer health topics (MedlinePlus / WHO) |')
$md.Add('| drug_products | ' + (Format-Count $counts['drug_products']) + ' | western drug products (openFDA NDC) |')
$md.Add('| drug_interactions | ' + (Format-Count $counts['drug_interactions']) + ' | drug-drug interactions |')
$md.Add('| diseases (western) | ' + (Format-Count $westernDiseaseCount) + ' | diseases with source=western-dataset |')
$md.Add('| icd10_codes (ICD-10-CM) | ' + (Format-Count $icd10cmCount) + ' | ICD-10-CM codes via source=icd10cm |')
$md.Add('| clinical_consents | ' + (Format-Count $counts['clinical_consents']) + ' | informed consent records |')
$md.Add('| clinical_audit_events | ' + (Format-Count $counts['clinical_audit_events']) + ' | audit hash-chain events |')
$md.Add('| clinical_escalations | ' + (Format-Count $counts['clinical_escalations']) + ' | human escalation tickets |')
$md.Add('| clinical_consultations | ' + (Format-Count $counts['clinical_consultations']) + ' | SOAP consultation records |')
$md.Add('| clinical_questionnaires | ' + (Format-Count $counts['clinical_questionnaires']) + ' | PHQ-9 / GAD-7 results |')
$md.Add('| clinical_rule_reviews | ' + (Format-Count $counts['clinical_rule_reviews']) + ' | clinical rule pharmacist review records |')
$md.Add('| clinical_privacy_requests | ' + (Format-Count $counts['clinical_privacy_requests']) + ' | privacy export / delete requests |')
$md.Add('| knowledge_harvest_runs | ' + (Format-Count $counts['knowledge_harvest_runs']) + ' | daily knowledge harvest runs |')
$md.Add('| knowledge_staging | ' + (Format-Count $counts['knowledge_staging']) + ' | harvested items awaiting review / applied |')
$md.Add('| knowledge_harvest_cursors | ' + (Format-Count $counts['knowledge_harvest_cursors']) + ' | per-source incremental cursors |')
$md.Add('')
$md.Add('### 1.1 classic_texts by book (top ' + $classicTop.Count + ')')
$md.Add('')
$md.Add('| book | rows |')
$md.Add('|---|---|')
foreach ($b in $classicTop) { $md.Add('| ' + $b.Title + ' | ' + $b.Count + ' |') }
$md.Add('')
$md.Add('- distinct books: ' + (Format-Count $classicTitleCount))
if ($newBooks.Count -gt 0) {
    $md.Add('- new books vs baseline (the 6 baseline books): ' + ($newBooks -join ', '))
} else {
    $md.Add('- new books vs baseline: none yet (only the 6 baseline books are present)')
}
if ($relationDistribution.Count -gt 0) {
    $md.Add('')
    $md.Add('### 1.2 medical_relations distribution')
    $md.Add('')
    $md.Add('| relation | rows |')
    $md.Add('|---|---|')
    foreach ($rel in $relationDistribution) { $md.Add('| ' + $rel.Relation + ' | ' + $rel.Count + ' |') }
}
$stagingByStatus = @()
$stagingByConflict = @()
$stagingOverdue = -1
$stagingDuplicates = -1
if ($counts['knowledge_staging'] -ge 0) {
    $r = Invoke-Psql -Sql "SELECT status, count(*) FROM knowledge_staging GROUP BY status ORDER BY count(*) DESC;"
    if ($r.Ok) {
        foreach ($line in $r.Lines) {
            $parts = $line -split '\|'
            if ($parts.Length -ge 2) { $stagingByStatus += [pscustomobject]@{ Status = [string]$parts[0]; Count = [string]$parts[1] } }
        }
    }
    $cols = Get-TableColumns -Table 'knowledge_staging'
    if ($cols -contains 'conflict_status') {
        $r2 = Invoke-Psql -Sql "SELECT conflict_status, count(*) FROM knowledge_staging GROUP BY conflict_status ORDER BY count(*) DESC;"
        if ($r2.Ok) {
            foreach ($line in $r2.Lines) {
                $parts = $line -split '\|'
                if ($parts.Length -ge 2) { $stagingByConflict += [pscustomobject]@{ Conflict = [string]$parts[0]; Count = [string]$parts[1] } }
            }
        }
    }
    if ($cols -contains 'review_due_at') {
        $r3 = Invoke-Psql -Sql "SELECT count(*) FROM knowledge_staging WHERE status='pending' AND review_due_at IS NOT NULL AND review_due_at < now();"
        if ($r3.Ok -and $r3.Lines.Count -gt 0) { $stagingOverdue = [int]$r3.Lines[0].Trim() }
    }
    if ($cols -contains 'duplicate_of') {
        $r4 = Invoke-Psql -Sql "SELECT count(*) FROM knowledge_staging WHERE duplicate_of IS NOT NULL OR status='duplicate';"
        if ($r4.Ok -and $r4.Lines.Count -gt 0) { $stagingDuplicates = [int]$r4.Lines[0].Trim() }
    }
}
$harvestBySource = @()
if ($counts['knowledge_staging'] -ge 0) {
    $r = Invoke-Psql -Sql "SELECT source, count(*) FROM knowledge_staging GROUP BY source ORDER BY count(*) DESC LIMIT 20;"
    if ($r.Ok) {
        foreach ($line in $r.Lines) {
            $parts = $line -split '\|'
            if ($parts.Length -ge 2) { $harvestBySource += [pscustomobject]@{ Source = [string]$parts[0]; Count = [string]$parts[1] } }
        }
    }
}
if ($healthTopicsBySource.Count -gt 0 -or $healthTopicsByCategory.Count -gt 0) {
    $md.Add('')
    $md.Add('### 1.3 health_topics distribution (Western consumer health)')
    $md.Add('')
    if ($healthTopicsBySource.Count -gt 0) {
        $md.Add('| source | topics |')
        $md.Add('|---|---|')
        foreach ($h in $healthTopicsBySource) { $md.Add('| ' + $h.Key + ' | ' + $h.Count + ' |') }
        $md.Add('')
    }
    if ($healthTopicsByCategory.Count -gt 0) {
        $md.Add('| category | topics |')
        $md.Add('|---|---|')
        foreach ($h in $healthTopicsByCategory) { $md.Add('| ' + $h.Key + ' | ' + $h.Count + ' |') }
    }
}
if ($harvestBySource.Count -gt 0) {
    $md.Add('')
    $md.Add('### 1.5 knowledge_staging by source')
    $md.Add('')
    $md.Add('| source | items |')
    $md.Add('|---|---|')
    foreach ($h in $harvestBySource) { $md.Add('| ' + $h.Source + ' | ' + $h.Count + ' |') }
}
if ($stagingByStatus.Count -gt 0 -or $stagingByConflict.Count -gt 0 -or $stagingOverdue -ge 0 -or $stagingDuplicates -ge 0) {
    $md.Add('')
    $md.Add('### 1.6 knowledge_staging P4 status / conflict / SLA')
    $md.Add('')
    if ($stagingByStatus.Count -gt 0) {
        $md.Add('| status | items |')
        $md.Add('|---|---|')
        foreach ($h in $stagingByStatus) { $md.Add('| ' + $h.Status + ' | ' + $h.Count + ' |') }
    }
    if ($stagingByConflict.Count -gt 0) {
        $md.Add('')
        $md.Add('| conflict_status | items |')
        $md.Add('|---|---|')
        foreach ($h in $stagingByConflict) { $md.Add('| ' + $h.Conflict + ' | ' + $h.Count + ' |') }
    }
    $md.Add('')
    $md.Add('- overdue pending (SLA breached): ' + (Format-Count $stagingOverdue))
    $md.Add('- duplicate items: ' + (Format-Count $stagingDuplicates))
}
if ($tongueByDataset.Count -gt 0) {
    $md.Add('')
    $md.Add('### 1.4 tongue_image_samples by dataset')
    $md.Add('')
    $md.Add('| dataset | images |')
    $md.Add('|---|---|')
    foreach ($t in $tongueByDataset) { $md.Add('| ' + $t.Dataset + ' | ' + $t.Images + ' |') }
    $md.Add('')
    $md.Add('- distinct label combinations: ' + (Format-Count $tongueLabelCount))
    $md.Add('- image storage size: ' + $tongueStorage)
    if ($tongueMissing.Count -gt 0) { $md.Add('- not imported datasets: ' + ($tongueMissing -join ', ')) }
}
$md.Add('')
$md.Add('## 2. Neo4j graph')
$md.Add('')
if (-not $neo4jOk) {
    $md.Add('Neo4j not reachable - graph stats unavailable.')
} else {
    $md.Add('### 2.1 nodes by label')
    $md.Add('')
    $md.Add('| label | nodes |')
    $md.Add('|---|---|')
    foreach ($l in $neo4jLabels) { $md.Add('| ' + $l.Label + ' | ' + $l.Count + ' |') }
    $md.Add('')
    $md.Add('### 2.2 relationships by type')
    $md.Add('')
    $md.Add('| type | relationships |')
    $md.Add('|---|---|')
    foreach ($r in $neo4jRels) { $md.Add('| ' + $r.Type + ' | ' + $r.Count + ' |') }
}
$md.Add('')
$md.Add('## 3. Qdrant collections')
$md.Add('')
if ($qdrant.Count -eq 0) {
    $md.Add('Qdrant not reachable or no collections.')
} else {
    $md.Add('| collection | points |')
    $md.Add('|---|---|')
    foreach ($q in $qdrant) { $md.Add('| ' + $q.Name + ' | ' + $q.Points + ' |') }
    foreach ($expected in @('tcm_classics', 'tcm_diseases', 'western_medical', 'tcm_cases', 'western_guidelines', 'cpm', 'western_topics')) {
        $found = @($qdrant | Where-Object { $_.Name -eq $expected })
        if ($found.Count -eq 0) { $md.Add('') ; $md.Add('- missing expected collection: ' + $expected) }
    }
}
$md.Add('')
$md.Add('## 4. data_sources registry')
$md.Add('')
if ($dataSources.Count -eq 0) {
    $md.Add('No data_sources rows (or table missing).')
} else {
    $md.Add('| name | dataset | license | risk | records |')
    $md.Add('|---|---|---|---|---|')
    foreach ($d in $dataSources) { $md.Add('| ' + $d.Name + ' | ' + $d.Dataset + ' | ' + $d.License + ' | ' + $d.Risk + ' | ' + $d.Records + ' |') }
}
$md.Add('')
$md.Add('## 5. Coverage matrix (cloud medical = TCM + Western)')

$md.Add('### 5.1 TCM system (TCM)')
$md.Add('')
$md.Add('| domain | current | reference target | status |')
$md.Add('|---|---|---|---|')
$md.Add('| TCM classics (books / rows) | ' + (Format-Count $classicTitleCount) + ' books / ' + (Format-Count $counts['classic_texts']) + ' rows | >=8 books / >=6000 rows | ' + (Get-StatusAgainstTarget $counts['classic_texts'] 6000) + ' |')
$md.Add('| herbs | ' + (Format-Count $counts['herbs']) + ' | >=614 | ' + (Get-StatusAgainstTarget $counts['herbs'] 614) + ' |')
$md.Add('| prescriptions | ' + (Format-Count $counts['prescriptions']) + ' | >=1855 | ' + (Get-StatusAgainstTarget $counts['prescriptions'] 1855) + ' |')
$md.Add('| syndromes | ' + (Format-Count $counts['syndromes']) + ' | >=100 | ' + (Get-StatusAgainstTarget $counts['syndromes'] 100) + ' |')
$md.Add('| symptoms | ' + (Format-Count $counts['symptoms']) + ' | >=200 | ' + (Get-StatusAgainstTarget $counts['symptoms'] 200) + ' |')
$md.Add('| disease / syndrome relations | ' + (Format-Count $counts['medical_relations']) + ' | >=500 | ' + (Get-StatusAgainstTarget $counts['medical_relations'] 500) + ' |')
$md.Add('| medical cases (TCM case records) | ' + (Format-Count $counts['medical_records']) + ' | >=100 | ' + (Get-StatusAgainstTarget $counts['medical_records'] 100) + ' |')
$md.Add('| CPM medicines (Chinese patent medicine) | ' + (Format-Count $counts['cpm_medicines']) + ' | >=10 | ' + (Get-StatusAgainstTarget $counts['cpm_medicines'] 10) + ' |')
$md.Add('| tongue image datasets (TongueBench/TMC-Tongue/TongueProject/TCM-Vision/Ladder) | ' + (Format-Count $tongueTotal) + ' images / ' + $tongueByDataset.Count + ' datasets / ' + (Format-Count $tongueLabelCount) + ' label sets | >=8000 images / >=2 datasets | ' + $(if ($tongueTotal -ge 8000 -and $tongueByDataset.Count -ge 2) { 'OK (>= target)' } elseif ($tongueTotal -gt 0) { 'PARTIAL' } else { 'NOT imported' }) + ' |')
$md.Add('')
$md.Add('### 5.2 Western system (Western)')
$md.Add('')
$md.Add('| domain | current | reference target | status |')
$md.Add('|---|---|---|---|')
$md.Add('| ICD-10 codes (WHO mapping) | ' + (Format-Count $icd10WhoCount) + ' | >=5000 | ' + (Get-StatusAgainstTarget $icd10WhoCount 5000) + ' |')
$md.Add('| ICD-10-CM codes (US clinical) | ' + (Format-Count $icd10cmCount) + ' | >=5000 | ' + (Get-StatusAgainstTarget $icd10cmCount 5000) + ' |')
$md.Add('| western diseases (disease-symptom dataset) | ' + (Format-Count $westernDiseaseCount) + ' | >=100 | ' + (Get-StatusAgainstTarget $westernDiseaseCount 100) + ' |')
$md.Add('| health topics (MedlinePlus / WHO) | ' + (Format-Count $counts['health_topics']) + ' | >=800 | ' + (Get-StatusAgainstTarget $counts['health_topics'] 800) + ' |')
$md.Add('| drug labels (openFDA labels) | ' + (Format-Count $counts['drug_labels']) + ' | >=1000 | ' + (Get-StatusAgainstTarget $counts['drug_labels'] 1000) + ' |')
$md.Add('| drug products (openFDA NDC) | ' + (Format-Count $counts['drug_products']) + ' | >=20000 | ' + (Get-StatusAgainstTarget $counts['drug_products'] 20000) + ' |')
$md.Add('| drug interactions | ' + (Format-Count $counts['drug_interactions']) + ' | >=500 | ' + (Get-StatusAgainstTarget $counts['drug_interactions'] 500) + ' |')
$md.Add('| lab reference ranges | ' + (Format-Count $counts['lab_reference_ranges']) + ' | >=100 | ' + (Get-StatusAgainstTarget $counts['lab_reference_ranges'] 100) + ' |')
$md.Add('| WHO clinical guidelines | ' + (Format-Count $counts['guideline_docs']) + ' | >=10 | ' + (Get-StatusAgainstTarget $counts['guideline_docs'] 10) + ' |')
$md.Add('')
$md.Add('### 5.3 Fusion capabilities (combined)')
$md.Add('')
$md.Add('| domain | current | reference target | status |')
$md.Add('|---|---|---|---|')
$md.Add('| dual-system retrieval (TCM + Western Qdrant collections) | TCM: tcm_classics/tcm_cases/tcm_diseases/cpm; Western: western_medical/western_guidelines/western_topics | both families present | see section 3 |')
$md.Add('| fused Q&A (TCM syndrome + Western topic/disease/drug in one turn) | verified by knowledge-expansion-verify.ps1 | PASS | see docs/knowledge-expansion-report.md |')
$md.Add('| drug-drug interaction check (Western-Western) | ' + (Format-Count $counts['drug_interactions']) + ' interaction rows + check API | >=500 + API | ' + (Get-StatusAgainstTarget $counts['drug_interactions'] 500) + ' |')
$md.Add('| TCM herb vs Western drug cross-interaction | not modelled | future | GAP |')


## 6. Gaps / not covered')
$md.Add('')
$md.Add('- Western textbooks / full clinical guidelines / imaging / pathology reports are NOT covered (this round adds structured ICD / drug-label / lab-range data only).')
$md.Add('- Drug labels are English openFDA originals (not a Chinese pharmacopoeia); interactions and individualised dosing still require human review.')
$md.Add('- Lab reference ranges are self-built general references, not laboratory standards; hospital/instrument ranges may differ.')
$md.Add('- Ethnic minority medicine, rare diseases, paediatric/pregnancy-specific dosing and TCM school-specific theories are not systematically covered.')
$md.Add('- Real patient privacy/de-identification flows and medical compliance are out of scope here (see docs/UPSTREAM-LICENSE-STATUS.md).')
$md.Add('- Chinese local clinical guidelines / textbooks / formularies are NOT covered; Western topics are English MedlinePlus/WHO consumer content, not Chinese clinical standards.')
$md.Add('- Imaging, pathology and raw laboratory signals are not included; lab ranges are general references only.')
$md.Add('- Western drug interactions are derived from openFDA label text (text-mined, English); reference-only, require pharmacist review. Cross-system TCM-herb vs Western-drug interactions are not modelled.')
$md.Add('- Western disease-symptom dataset is teaching-oriented; differential output is not a clinical diagnosis.')
if ($counts['classic_texts'] -ge 0 -and $newBooks.Count -eq 0) {
    $md.Add('- Classic-text expansion not effective yet: only the 6 baseline books are present (new books such as Bencao Gangmu are not imported).')
}
if ($counts['syndromes'] -eq 0 -or $counts['symptoms'] -eq 0) {
    $md.Add('- Syndromes / symptoms tables are empty (disease-syndrome KG not imported yet).')
}
if ($counts['icd10_codes'] -lt 0) { $md.Add('- Full ICD-10 table not created/imported yet (only the self-built common mapping exists).') }
if ($counts['drug_labels'] -lt 0) { $md.Add('- Drug-label table not created/imported yet.') }
if ($counts['lab_reference_ranges'] -lt 0) { $md.Add('- Lab-reference-range table not created/imported yet.') }
if ($counts['medical_records'] -le 0) { $md.Add('- Medical case records (TCMCPD) not imported yet.') }
if ($counts['guideline_docs'] -le 0) { $md.Add('- WHO / clinical guideline docs not imported yet.') }
if ($counts['cpm_medicines'] -le 0) { $md.Add('- Chinese patent medicine (CPM) sample not imported yet.') }
if ($counts['tongue_image_samples'] -lt 0) { $md.Add('- Tongue image sample table not created yet.') }
if ($counts['tongue_image_samples'] -ge 0 -and $tongueTotal -le 0) { $md.Add('- Tongue image samples not imported yet (TongueBench/TMC-Tongue/TongueProject/TCM-Vision/Ladder pending).') }
if ($tongueMissing.Count -gt 0 -and $tongueTotal -gt 0) { $md.Add('- Tongue image datasets missing: ' + ($tongueMissing -join ', ') + '.') }
if ($tongueTotal -gt 0) { $md.Add('- Tongue image labels come from dataset annotations; image-level models are research-grade and not clinical diagnostics.') }
$md.Add('')
$md.Add('## 7. Knowledge stats API cross-check')
$md.Add('')
if ($null -eq $knowledgeStats) {
    $md.Add('`GET /api/v1/knowledge/stats` unavailable.')
} else {
    try { $md.Add('```json') ; $md.Add(($knowledgeStats | ConvertTo-Json -Depth 4)) ; $md.Add('```') } catch { $md.Add('(unserializable)') }
}

$dir = Split-Path -Parent $ReportPath
if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
[System.IO.File]::WriteAllLines($ReportPath, $md, (New-Object System.Text.UTF8Encoding($false)))

Write-Host '============================================================'
Write-Host ' knowledge / data inventory'
Write-Host (' report: ' + $ReportPath)
Write-Host (' classic_texts=' + (Format-Count $counts['classic_texts']) + ' books=' + (Format-Count $classicTitleCount) +
           ' herbs=' + (Format-Count $counts['herbs']) + ' prescriptions=' + (Format-Count $counts['prescriptions']))
Write-Host (' syndromes=' + (Format-Count $counts['syndromes']) + ' symptoms=' + (Format-Count $counts['symptoms']) +
           ' diseases=' + (Format-Count $counts['diseases']) + ' relations=' + (Format-Count $counts['medical_relations']))
Write-Host (' icd10=' + (Format-Count $counts['icd10_codes']) + ' drugs=' + (Format-Count $counts['drug_labels']) +
           ' labs=' + (Format-Count $counts['lab_reference_ranges']) +
           ' cases=' + (Format-Count $counts['medical_records']) + ' guidelines=' + (Format-Count $counts['guideline_docs']) +
           ' cpm=' + (Format-Count $counts['cpm_medicines']) + ' tongue_samples=' + (Format-Count $counts['tongue_image_samples']))
Write-Host (' tongue_images=' + (Format-Count $tongueTotal) + ' tongue_datasets=' + $tongueByDataset.Count +
           ' tongue_labelsets=' + (Format-Count $tongueLabelCount) + ' tongue_storage=' + $tongueStorage)
Write-Host (' clinical: consents=' + (Format-Count $counts['clinical_consents']) + ' audit_events=' + (Format-Count $counts['clinical_audit_events']) +
           ' escalations=' + (Format-Count $counts['clinical_escalations']) + ' consultations=' + (Format-Count $counts['clinical_consultations']) +
           ' questionnaires=' + (Format-Count $counts['clinical_questionnaires']) +
           ' rule_reviews=' + (Format-Count $counts['clinical_rule_reviews']) +
           ' privacy_requests=' + (Format-Count $counts['clinical_privacy_requests']) +
           ' harvest_runs=' + (Format-Count $counts['knowledge_harvest_runs']) +
           ' staging=' + (Format-Count $counts['knowledge_staging']) + ' cursors=' + (Format-Count $counts['knowledge_harvest_cursors']) +
           ' staging_overdue=' + (Format-Count $stagingOverdue) + ' staging_duplicates=' + (Format-Count $stagingDuplicates))
Write-Host (' health_topics=' + (Format-Count $counts['health_topics']) + ' drug_products=' + (Format-Count $counts['drug_products']) +
           ' drug_interactions=' + (Format-Count $counts['drug_interactions']) +
           ' western_diseases=' + (Format-Count $westernDiseaseCount) + ' icd10cm=' + (Format-Count $icd10cmCount))
Write-Host (' neo4j_labels=' + $neo4jLabels.Count + ' qdrant_collections=' + $qdrant.Count + ' data_sources=' + $dataSources.Count)
if (-not $pgOk) {
    Write-Host 'WARN: PostgreSQL data_sources table missing - report generated with partial data' -ForegroundColor Yellow
    exit 1
}
exit 0
