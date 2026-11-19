<#
.SYNOPSIS
Formats the PowerShell script on stdin as PowerShell Editor Services
does in the editors, onto stdout.

.DESCRIPTION
Runs PSScriptAnalyzer's formatter with the settings Editor Services
builds when the client sends none, as Zed and Helix send none: every
switch off, the Custom preset, and the indentation the editor asks
for. Writes nothing for an empty script, and fails with nothing on
stdout for one that does not parse.

.PARAMETER Analyzer
The PSScriptAnalyzer module directory.

.PARAMETER IndentationSize
Spaces per indentation level.

.PARAMETER Kind
space or tab.
#>
param(
    [Parameter(Mandatory)]
    [string] $Analyzer,

    [Parameter(Mandatory)]
    [int] $IndentationSize,

    [Parameter(Mandatory)]
    [ValidateSet('space', 'tab')]
    [string] $Kind
)

$ErrorActionPreference = 'Stop'
$WarningPreference = 'SilentlyContinue'
Import-Module -Name $Analyzer

$utf8 = [System.Text.UTF8Encoding]::new($false)
[Console]::InputEncoding = $utf8
[Console]::OutputEncoding = $utf8
$original = [Console]::In.ReadToEnd()
if ($original.Length -eq 0)
{
    exit 0
}

$settings = @{
    IncludeRules = @(
        'PSPlaceCloseBrace'
        'PSPlaceOpenBrace'
        'PSUseConsistentWhitespace'
        'PSUseConsistentIndentation'
        'PSAlignAssignmentStatement'
        'PSAvoidUsingDoubleQuotesForConstantString'
    )
    Rules = @{
        PSPlaceOpenBrace = @{
            Enable = $true
            OnSameLine = $false
            NewLineAfter = $false
            IgnoreOneLineBlock = $false
        }
        PSPlaceCloseBrace = @{
            Enable = $true
            NewLineAfter = $false
            IgnoreOneLineBlock = $false
        }
        PSUseConsistentIndentation = @{
            Enable = $true
            IndentationSize = $IndentationSize
            PipelineIndentation = 'IncreaseIndentationForFirstPipeline'
            Kind = $Kind
        }
        PSUseConsistentWhitespace = @{
            Enable = $true
            CheckOpenBrace = $false
            CheckOpenParen = $false
            CheckOperator = $false
            CheckSeparator = $false
            CheckInnerBrace = $false
            CheckParameter = $false
            CheckPipe = $false
            CheckPipeForRedundantWhitespace = $false
        }
        PSAlignAssignmentStatement = @{
            Enable = $true
            CheckHashtable = $false
            CheckEnums = $false
        }
        PSUseCorrectCasing = @{
            Enable = $false
        }
        PSAvoidUsingDoubleQuotesForConstantString = @{
            Enable = $false
        }
        PSAvoidSemicolonsAsLineTerminators = @{
            Enable = $false
        }
    }
}

$formatted = Invoke-Formatter -ScriptDefinition $original -Settings $settings
[Console]::Out.Write($formatted)
