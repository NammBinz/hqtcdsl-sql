param(
 [string]$Server='.',
 [switch]$WithTests
)
$ErrorActionPreference='Stop'
if (-not (Get-Command sqlcmd -ErrorAction SilentlyContinue)) { throw 'Can sqlcmd hoac mo 00_all.sql bang SSMS.' }
$studyScripts=@('01_schema.sql','02_functions.sql','03_triggers.sql','04_procedures.sql','05_sample_data.sql')
foreach ($studyScript in $studyScripts) {
 Write-Host "Running $studyScript"
 & sqlcmd -S $Server -E -C -I -b -f 65001 -i (Join-Path $PSScriptRoot $studyScript)
 if ($LASTEXITCODE -ne 0) { throw "Dung tai $studyScript; khong tu xoa/reset database." }
}
Write-Host 'Done: TechMobile_SQLStudy_v2. Open SSMS and run 07_queries.sql.'
if ($WithTests) {
 $studyPreviousServer=$env:SQLSERVER_SERVER
 try {
  $env:SQLSERVER_SERVER=$Server
  & node (Join-Path $PSScriptRoot 'tools/test-study.cjs')
  if ($LASTEXITCODE -ne 0) { throw 'Kiem thu fixture that bai.' }
 } finally {
  if ($null -eq $studyPreviousServer) { Remove-Item Env:SQLSERVER_SERVER -ErrorAction SilentlyContinue }
  else { $env:SQLSERVER_SERVER=$studyPreviousServer }
 }
}
