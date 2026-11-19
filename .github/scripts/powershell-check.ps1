<#
.SYNOPSIS
Lints PowerShell files as PowerShell Editor Services does in the
editors.

.DESCRIPTION
Runs the PSScriptAnalyzer rules Editor Services enables when no
settings file is configured. Writes a line for each finding, and exits
1 when there is any.

.PARAMETER Analyzer
The PSScriptAnalyzer module directory.

.PARAMETER Path
The files.
#>
param(
    [Parameter(Mandatory)]
    [string] $Analyzer,

    [Parameter(Mandatory, ValueFromRemainingArguments)]
    [string[]] $Path
)

$ErrorActionPreference = 'Stop'
Import-Module -Name $Analyzer

$lintRules = @(
    'PSAvoidAssignmentToAutomaticVariable'
    'PSUseToExportFieldsInManifest'
    'PSMisleadingBacktick'
    'PSAvoidUsingCmdletAliases'
    'PSUseApprovedVerbs'
    'PSAvoidUsingPlainTextForPassword'
    'PSReservedCmdletChar'
    'PSReservedParams'
    'PSShouldProcess'
    'PSMissingModuleManifestField'
    'PSAvoidDefaultValueSwitchParameter'
    'PSUseDeclaredVarsMoreThanAssignments'
    'PSPossibleIncorrectComparisonWithNull'
    'PSAvoidDefaultValueForMandatoryParameter'
    'PSPossibleIncorrectUsageOfRedirectionOperator'
)

$failed = $false
foreach ($file in $Path)
{
    $findings = Invoke-ScriptAnalyzer -Path $file -IncludeRule $lintRules
    foreach ($finding in $findings)
    {
        $where = '{0}:{1}:{2}' -f $file, $finding.Line, $finding.Column
        $line = '{0}: {1} [{2}]' -f $where, $finding.Message, $finding.RuleName
        Write-Output $line
        $failed = $true
    }
}

if ($failed)
{
    exit 1
}
