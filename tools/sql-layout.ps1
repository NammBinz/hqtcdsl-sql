param(
    [Parameter(Mandatory=$true)][string]$InputPath,
    [Parameter(Mandatory=$true)][string]$OutputPath
)
$ErrorActionPreference='Stop'
$studyDllCandidates=@(
    'C:/Program Files/Microsoft SQL Server Management Studio 21/Release/Common7/IDE/Extensions/Application/Microsoft.SqlServer.TransactSql.ScriptDom.dll',
    'C:/Program Files (x86)/Microsoft SQL Server Management Studio 20/Common7/IDE/Extensions/Application/Microsoft.SqlServer.TransactSql.ScriptDom.dll'
)
$studyDll=$studyDllCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (-not $studyDll) { throw 'Can ScriptDom cua SSMS de dinh dang; khong tu tai dependency.' }
Add-Type -LiteralPath $studyDll
$studyParser=[Microsoft.SqlServer.TransactSql.ScriptDom.TSql160Parser]::new($true)
$studyErrors=$null
$studyInput=[System.IO.File]::ReadAllText($InputPath)
$studyTree=$studyParser.Parse([System.IO.StringReader]::new($studyInput),[ref]$studyErrors)
if ($studyErrors.Count -gt 0) { throw (($studyErrors | ForEach-Object { 'Line '+$_.Line+': '+$_.Message }) -join "`n") }
$studyOptions=[Microsoft.SqlServer.TransactSql.ScriptDom.SqlScriptGeneratorOptions]::new()
$studyOptions.IndentationSize=4
$studyOptions.AlignColumnDefinitionFields=$false
$studyOptions.AlignClauseBodies=$false
$studyOptions.AlignSetClauseItem=$false
$studyOptions.IndentSetClause=$true
$studyOptions.MultilineSelectElementsList=$true
$studyOptions.MultilineWherePredicatesList=$true
$studyOptions.MultilineSetClauseItems=$true
$studyOptions.MultilineInsertTargetsList=$true
$studyOptions.MultilineInsertSourcesList=$false
$studyOptions.NewLineBeforeJoinClause=$true
$studyOptions.NewLineBeforeOpenParenthesisInMultilineList=$false
$studyOptions.NewLineBeforeCloseParenthesisInMultilineList=$true
$studyGenerator=[Microsoft.SqlServer.TransactSql.ScriptDom.Sql160ScriptGenerator]::new($studyOptions)
$studyGenerated=''
$studyGenerator.GenerateScript($studyTree,[ref]$studyGenerated)
$studyGeneratedErrors=$null
$studyGeneratedTokens=$studyParser.GetTokenStream([System.IO.StringReader]::new($studyGenerated),[ref]$studyGeneratedErrors)
function Convert-StudyTokens($tokenList) {
    @($tokenList | Where-Object { $_.TokenType -notin @('WhiteSpace','EndOfFile') } | ForEach-Object {
        @{ type=$_.TokenType.ToString(); text=$_.Text; line=$_.Line; column=$_.Column }
    })
}
$studyResult=@{ original=(Convert-StudyTokens $studyTree.ScriptTokenStream); generated=(Convert-StudyTokens $studyGeneratedTokens) }
[System.IO.File]::WriteAllText($OutputPath,($studyResult | ConvertTo-Json -Depth 6 -Compress),[System.Text.UTF8Encoding]::new($false))
