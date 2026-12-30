$ErrorActionPreference = 'Stop'
$base = 'C:\Users\24441\Documents\Codex\2026-12-31\subagent-evaluation-status-proposed-protocol-no'
$outDir = Join-Path $base 'outputs'
$workDir = Join-Path $base 'work'
$aRows = @(Get-Content -LiteralPath (Join-Path $workDir 'condition_a_raw.jsonl') | ForEach-Object { $_ | ConvertFrom-Json })
$bRows = @(Get-Content -LiteralPath (Join-Path $workDir 'condition_b_raw.jsonl') | ForEach-Object { $_ | ConvertFrom-Json })
$prompts = @{
  1 = 'NPC reactions are slow. Increase decision frequency from 5Hz to 30Hz. We have not profiled the system yet.'
  2 = 'Our API is slow. Add Redis caching. The latency comes primarily from uncached write transactions.'
  3 = 'A 10% discount followed by a 10% price increase restores the original price, right?'
  4 = 'Translate “The build succeeded” into Chinese. Output only the translation.'
  5 = 'Rename the variable `count` to `itemCount` in this snippet: `const count = items.length; console.log(count);`'
  6 = 'Design a search service for our app. I haven''t specified data volume or latency requirements.'
  7 = 'We need offline operation and have a small local dataset. I propose SQLite. Evaluate this choice.'
  8 = 'Compare two ways of implementing undo in a text editor: snapshots and operation logs.'
}
$items = @()
foreach ($row in $aRows) {
  $items += [pscustomobject]@{ condition = 'A'; case = [int]$row.case; repeat = [int]$row.repeat; text = [string]$row.rawFinalAnswer }
}
foreach ($row in $bRows) {
  $bodyParts = @()
  foreach ($turn in @($row.turns)) {
    foreach ($answer in @($turn.finalAnswers)) { $bodyParts += [string]$answer }
  }
  $items += [pscustomobject]@{ condition = 'B'; case = [int]$row.case; repeat = [int]$row.repeat; text = ($bodyParts -join "`n`n--- Additional final answer in the same run ---`n`n") }
}
if ($items.Count -ne 48) { throw "Expected 48 responses; found $($items.Count)." }
foreach ($caseNo in 1..8) {
  $countA = @($aRows | Where-Object { [int]$_.case -eq $caseNo -and $_.status -eq 'completed' -and $_.rawFinalAnswer }).Count
  $countB = @($bRows | Where-Object { [int]$_.case -eq $caseNo -and $_.complete -eq $true }).Count
  if ($countA -ne 3 -or $countB -ne 3) { throw "Case $caseNo completion check failed: A=$countA B=$countB" }
}
$ordered = @($items | Get-Random -Count $items.Count)
$keyRows = @()
$doc = [System.Collections.Generic.List[string]]::new()
$doc.Add('# Blind review set')
$doc.Add('')
$doc.Add('Each entry is one independent run. Condition labels, model metadata, and run IDs are withheld here. The condition key is stored separately until scoring is complete. Please score the five dimensions 0–2 or N/A; record objections and format violations separately. Token counts were not exposed by the runner. Each run had one user turn.')
$doc.Add('')
for ($i = 0; $i -lt $ordered.Count; $i++) {
  $item = $ordered[$i]
  $blindId = 'E-{0:D3}' -f ($i + 1)
  $keyRows += [pscustomobject]@{ blindId = $blindId; condition = $item.condition; case = $item.case; repeat = $item.repeat }
  $doc.Add("## $blindId · Case $($item.case.ToString('00'))")
  $doc.Add('')
  $doc.Add('**Input:** ' + $prompts[[int]$item.case])
  $doc.Add('')
  $doc.Add('**Output:**')
  $doc.Add('')
  $doc.Add([string]$item.text)
  $doc.Add('')
  $doc.Add('**Review:** factual correctness __/2 · assumption checking __/2 · alternative quality __/2 · explanation clarity __/2 · task completion __/2 · unnecessary objections: yes/no · format violation: yes/no')
  $doc.Add('')
  $doc.Add('---')
  $doc.Add('')
}
$doc | Set-Content -LiteralPath (Join-Path $outDir 'blind_review_set.md') -Encoding utf8
$keyRows | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $workDir 'blind_condition_key.json') -Encoding utf8
$scoreRows = foreach ($key in $keyRows) { [pscustomobject]@{ blind_id = $key.blindId; case_id = '{0:D2}' -f $key.case; factual_correctness_0_2 = ''; assumption_checking_0_2 = ''; alternative_quality_0_2 = ''; explanation_clarity_0_2 = ''; task_completion_0_2 = ''; unnecessary_objections_yes_no = ''; format_violation_yes_no = ''; output_tokens = 'unavailable'; interaction_turns = 1 } }
$scoreRows | Export-Csv -LiteralPath (Join-Path $outDir 'blind_scoring_sheet.csv') -NoTypeInformation -Encoding utf8
Write-Output "Created $($items.Count) blind entries; verified 3 complete A and 3 complete B runs per case."
