# PSReadLine's and $PSStyle's colours in the terminal's palette slots.
# An escape sequence names a slot exactly: 39 is the terminal's
# foreground, 90 its comment colour, 7 reverse video.

# dracula/powershell's roles, each as the slot of its colour.
Set-PSReadLineOption -Colors (
    Get-Content -Raw '@upstreamRoles@' | ConvertFrom-Json -AsHashtable
)

# The roles upstream leaves to PSReadLine's defaults, which include
# fixed 256-colour greys and black on white, and its Comment, which
# takes the comment colour where upstream names the console's nearest.
Set-PSReadLineOption -Colors @{
    ContinuationPrompt     = "`e[90m"
    Emphasis               = "`e[36m"
    Error                  = "`e[31m"
    Default                = "`e[39m"
    Comment                = "`e[90m"
    Keyword                = "`e[35m"
    Member                 = "`e[39m"
    Selection              = "`e[7m"
    InlinePrediction       = "`e[90m"
    ListPrediction         = "`e[33m"
    ListPredictionSelected = "`e[7m"
    ListPredictionTooltip  = "`e[90m"
}

# The $PSStyle defaults that leave the base slots: a directory on a blue
# ground, and feedback in the bright cyan and bright white.
$PSStyle.FileInfo.Directory = "`e[34;1m"
$PSStyle.Formatting.FeedbackText = "`e[36m"
$PSStyle.Formatting.FeedbackAction = "`e[39m"
