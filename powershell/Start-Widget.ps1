# Opens the progress widget for one app, described by apps/<App>.json.

param(
    [ValidatePattern('^[\w-]+$')]
    [string]$App = 'demo'
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

$Root = $PSScriptRoot
. "$Root\src\Settings.ps1"

function New-Brush([string]$Colour) {
    New-Object Windows.Media.SolidColorBrush ([Windows.Media.ColorConverter]::ConvertFromString($Colour))
}

function New-Text([string]$Text, [double]$Size, [string]$Colour) {
    $block = New-Object Windows.Controls.TextBlock
    $block.Text = $Text
    $block.FontSize = $Size
    $block.Foreground = New-Brush $Colour
    $block.TextTrimming = 'CharacterEllipsis'
    $block
}

function Get-Percent($Bar) {
    $max = [double]$Bar.max
    if ($max -le 0) { return 0 }
    [Math]::Max(0, [Math]::Min(100, 100 * [double]$Bar.value / $max))
}

function New-Bar($Bar, [string]$Colour) {
    $percent = Get-Percent $Bar

    $percentText = New-Text ('{0:0}%' -f $percent) 12 '#9A9AA6'
    [Windows.Controls.DockPanel]::SetDock($percentText, 'Right')
    $header = New-Object Windows.Controls.DockPanel
    [void]$header.Children.Add($percentText)
    [void]$header.Children.Add((New-Text $Bar.label 12 '#E8E8EC'))

    $fill = New-Object Windows.Controls.Border
    $fill.CornerRadius = '4'
    $fill.Background = New-Brush $Colour

    # Two columns share the width in proportion: filled, then empty.
    $columns = New-Object Windows.Controls.Grid
    foreach ($share in $percent, (100 - $percent)) {
        $column = New-Object Windows.Controls.ColumnDefinition
        $column.Width = New-Object Windows.GridLength ($share, [Windows.GridUnitType]::Star)
        $columns.ColumnDefinitions.Add($column)
    }
    [void]$columns.Children.Add($fill)

    $track = New-Object Windows.Controls.Border
    $track.Height = 8
    $track.CornerRadius = '4'
    $track.Margin = '0,4,0,0'
    $track.Background = New-Brush '#33333D'
    $track.Child = $columns

    $panel = New-Object Windows.Controls.StackPanel
    $panel.Margin = '0,8,0,0'
    [void]$panel.Children.Add($header)
    [void]$panel.Children.Add($track)
    $panel
}

function Show-Progress($Data) {
    if ($null -eq $Data.groups) { throw 'The data has no groups' }

    # Build everything first, so bad data leaves the old bars on screen.
    $elements = @(foreach ($group in $Data.groups) {
        $heading = New-Text $group.label 11 '#9A9AA6'
        $heading.FontWeight = 'SemiBold'
        $heading.Margin = '0,14,0,0'
        $heading
        foreach ($bar in $group.bars) {
            New-Bar $bar (Get-BarColour "$($group.id)/$($bar.id)")
        }
    })

    $groupsPanel.Children.Clear()
    foreach ($element in $elements) { [void]$groupsPanel.Children.Add($element) }
    $script:lastData = $Data
    Update-AppName
}

# Your own name for the app wins, then the name in its data, then the one in its config file.
function Update-AppName {
    $name = @($settings.appName, $script:lastData.app, $config.name) |
        Where-Object { "$_".Trim() } | Select-Object -First 1
    $appTitle.Text = $name
    $launchText.Text = "Go to $name"
}

function New-ColourRow([string]$Label, [string]$Key) {
    $current = Get-BarColour $Key

    $swatch = New-Object Windows.Controls.Border
    $swatch.Width = 12
    $swatch.Height = 12
    $swatch.CornerRadius = '3'
    $swatch.Margin = '8,0,8,0'
    $swatch.Background = New-Brush $current

    $dropdown = New-Object Windows.Controls.ComboBox
    $dropdown.Width = 90
    foreach ($colour in $Colours) {
        $item = New-Object Windows.Controls.ComboBoxItem
        $item.Content = $colour.Name
        $item.Tag = $colour.Hex
        $item.Background = New-Brush $colour.Hex
        [void]$dropdown.Items.Add($item)
        if ($colour.Hex -eq $current) { $dropdown.SelectedItem = $item }
    }
    $dropdown.Tag = @{ Key = $Key; Swatch = $swatch }
    $dropdown.Add_SelectionChanged({
        param($changed)
        $hex = $changed.SelectedItem.Tag
        $settings.colours[$changed.Tag.Key] = $hex
        $changed.Tag.Swatch.Background = New-Brush $hex
        Save-Settings
        Show-Progress $script:lastData
    })

    $row = New-Object Windows.Controls.DockPanel
    $row.Margin = '0,8,0,0'
    foreach ($control in $dropdown, $swatch) {
        [Windows.Controls.DockPanel]::SetDock($control, 'Right')
        [void]$row.Children.Add($control)
    }
    $text = New-Text $Label 12 '#E8E8EC'
    $text.VerticalAlignment = 'Center'
    [void]$row.Children.Add($text)
    $row
}

function Open-Settings {
    $colourRows.Children.Clear()
    if ($script:lastData) {
        foreach ($group in $script:lastData.groups) {
            foreach ($bar in $group.bars) {
                [void]$colourRows.Children.Add((New-ColourRow $bar.label "$($group.id)/$($bar.id)"))
            }
        }
    }
    $startupBox.IsChecked = Test-StartsWithWindows
    $settingsPopup.IsOpen = $true
}

# Returns a full web address, or nothing if the text isn't one.
# Only web links are allowed, so the button can never run a program.
function Get-LaunchUrl([string]$Text) {
    $Text = $Text.Trim()
    if (-not $Text) { return }
    if ($Text -notmatch '^[a-z][a-z0-9+.-]*://') {
        $scheme = if ($Text -match '^(localhost|127\.0\.0\.1)([:/]|$)') { 'http' } else { 'https' }
        $Text = "${scheme}://$Text"
    }
    $uri = $null
    if ([Uri]::TryCreate($Text, [UriKind]::Absolute, [ref]$uri) -and $uri.Scheme -in 'http', 'https') {
        $uri.AbsoluteUri
    }
}

function Open-App {
    if (-not $settings.launchUrl.Trim()) {
        Open-Settings
        [void]$urlBox.Focus()
        return
    }
    $url = Get-LaunchUrl $settings.launchUrl
    if (-not $url) {
        Show-Problem "This app link isn't a web address:`n`n$($settings.launchUrl)"
        return
    }
    try {
        Start-Process $url
    }
    catch {
        Show-Problem "The app could not be opened.`n`n$($_.Exception.Message)"
    }
}

# Uses the saved position, or the bottom right corner if that is off-screen.
function Set-StartPosition {
    $screen = [Windows.SystemParameters]
    $onScreen = $null -ne $settings.left -and
        $settings.left -ge $screen::VirtualScreenLeft -and
        $settings.top -ge $screen::VirtualScreenTop -and
        $settings.left + $window.ActualWidth -le $screen::VirtualScreenLeft + $screen::VirtualScreenWidth -and
        $settings.top + $window.ActualHeight -le $screen::VirtualScreenTop + $screen::VirtualScreenHeight
    if ($onScreen) {
        $window.Left = $settings.left
        $window.Top = $settings.top
    }
    else {
        $window.Left = $screen::WorkArea.Right - $window.ActualWidth - 16
        $window.Top = $screen::WorkArea.Bottom - $window.ActualHeight - 16
    }
}

function Update-Widget {
    try {
        $changed = (Get-Item -LiteralPath $sourcePath).LastWriteTimeUtc
        if ($changed -ne $script:lastChanged) {
            Show-Progress ([IO.File]::ReadAllText($sourcePath) | ConvertFrom-Json)
            $script:lastChanged = $changed
        }
        $statusDot.Fill = New-Brush '#3DD68C'
        $statusDot.ToolTip = 'Connected'
    }
    catch {
        $statusDot.Fill = New-Brush '#E5484D'
        $statusDot.ToolTip = "No data: $($_.Exception.Message)"
    }
}

try {
    $config = [IO.File]::ReadAllText("$Root\apps\$App.json") | ConvertFrom-Json
    $sourcePath = Join-Path $Root $config.source
    $settings = Read-Settings
    $script:lastChanged = $null
    $script:lastData = $null

    $window = [Windows.Markup.XamlReader]::Parse([IO.File]::ReadAllText("$Root\src\Widget.xaml"))
    $groupsPanel = $window.FindName('Groups')
    $appTitle = $window.FindName('AppTitle')
    $statusDot = $window.FindName('StatusDot')
    $colourRows = $window.FindName('ColourRows')
    $startupBox = $window.FindName('StartupBox')
    $settingsPopup = $window.FindName('SettingsPopup')
    $launchText = $window.FindName('LaunchText')
    $nameBox = $window.FindName('NameBox')
    $nameBox.Text = $settings.appName
    $urlBox = $window.FindName('UrlBox')
    $urlBox.Text = $settings.launchUrl
    Update-AppName

    $window.FindName('CloseButton').Add_Click({ $window.Close() })
    $window.FindName('GearButton').Add_Click({
        if ($settingsPopup.IsOpen) { $settingsPopup.IsOpen = $false } else { Open-Settings }
    })
    $window.FindName('LaunchButton').Add_Click({ Open-App })
    $nameBox.Add_TextChanged({
        $settings.appName = $nameBox.Text
        Save-Settings
        Update-AppName
    })
    $urlBox.Add_TextChanged({
        $settings.launchUrl = $urlBox.Text
        Save-Settings
    })
    $startupBox.Add_Click({
        try {
            Set-StartsWithWindows $startupBox.IsChecked
        }
        catch {
            Show-Problem "The startup setting could not be changed.`n`n$($_.Exception.Message)"
            $startupBox.IsChecked = Test-StartsWithWindows
        }
    })
    $window.FindName('Card').Add_MouseLeftButtonDown({
        $settingsPopup.IsOpen = $false
        $window.DragMove()
        $settings.left = $window.Left
        $settings.top = $window.Top
        Save-Settings
    })
    $window.Add_Loaded({ Set-StartPosition })
    $window.Add_Closing({ $settingsPopup.IsOpen = $false })

    $timer = New-Object Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(500)
    $timer.Add_Tick({ Update-Widget })

    Update-Widget
    $timer.Start()
    [void]$window.ShowDialog()
    $timer.Stop()
}
catch {
    Show-Problem "The widget had to close.`n`n$($_.Exception.Message)"
    exit 1
}
