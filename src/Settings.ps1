# Saved choices (bar colours, window position, app name and link) and the "Start with Windows" shortcut.
# Start-Widget.ps1 loads this file, and provides $App and $Root.

$Colours = @(
    @{ Name = 'Blue';   Hex = '#4C9AFF' }
    @{ Name = 'Green';  Hex = '#3DD68C' }
    @{ Name = 'Yellow'; Hex = '#FFB224' }
    @{ Name = 'Red';    Hex = '#F76B6B' }
    @{ Name = 'Purple'; Hex = '#A78BFA' }
    @{ Name = 'Teal';   Hex = '#2DD4BF' }
    @{ Name = 'Orange'; Hex = '#FF8A4C' }
    @{ Name = 'Pink';   Hex = '#F472B6' }
)

$settingsPath = Join-Path $env:LOCALAPPDATA "ProgressWidget\$App.json"
$shortcutPath = Join-Path ([Environment]::GetFolderPath('Startup')) "Progress widget - $App.lnk"

function Read-Settings {
    $result = @{ left = $null; top = $null; colours = @{}; appName = ''; launchUrl = '' }
    if (-not (Test-Path -LiteralPath $settingsPath)) { return $result }
    try {
        $saved = [IO.File]::ReadAllText($settingsPath) | ConvertFrom-Json
        $result.appName = [string]$saved.appName
        $result.launchUrl = [string]$saved.launchUrl
        if ($null -ne $saved.left -and $null -ne $saved.top) {
            $left = [double]$saved.left
            $top = [double]$saved.top
            $result.left = $left
            $result.top = $top
        }
        $known = $Colours | ForEach-Object { $_.Hex }
        if ($saved.colours) {
            foreach ($entry in $saved.colours.PSObject.Properties) {
                if ($known -contains $entry.Value) { $result.colours[$entry.Name] = $entry.Value }
            }
        }
    }
    catch {
        # A damaged settings file should not stop the widget opening.
    }
    $result
}

function Save-Settings {
    try {
        [void][IO.Directory]::CreateDirectory((Split-Path $settingsPath))
        [IO.File]::WriteAllText($settingsPath, (ConvertTo-Json $settings))
    }
    catch {
        Show-Problem "Your settings could not be saved.`n`n$($_.Exception.Message)"
    }
}

function Show-Problem([string]$Message) {
    [void][Windows.MessageBox]::Show($Message, 'Progress widget')
}

# Returns the bar's saved colour. A new bar takes the next colour in the list.
function Get-BarColour([string]$Key) {
    if (-not $settings.colours.ContainsKey($Key)) {
        $next = $settings.colours.Count % $Colours.Count
        $settings.colours[$Key] = $Colours[$next].Hex
        Save-Settings
    }
    $settings.colours[$Key]
}

function Test-StartsWithWindows {
    Test-Path -LiteralPath $shortcutPath
}

function Set-StartsWithWindows([bool]$Enabled) {
    if ($Enabled) {
        $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($shortcutPath)
        $shortcut.TargetPath = Join-Path ([Environment]::SystemDirectory) 'wscript.exe'
        $shortcut.Arguments = '"{0}" {1}' -f (Join-Path $Root 'Start-Widget.vbs'), $App
        $shortcut.WorkingDirectory = $Root
        $shortcut.Save()
    }
    elseif (Test-Path -LiteralPath $shortcutPath) {
        Remove-Item -LiteralPath $shortcutPath
    }
}
