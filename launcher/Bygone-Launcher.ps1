<#
  Bygone Launcher (Zero-EXE Windows WPF Launcher for victory-bygone v16)
  Clean, minimal, non-blocking launcher. No compiled binaries in repo.
#>
param(
    [switch]$SelfTest,
    [switch]$LaunchTest
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms

$RepoRoot     = Split-Path -Parent $PSScriptRoot
$ConfigDir    = Join-Path $env:LOCALAPPDATA "VIctory"
$ConfigPath   = Join-Path $ConfigDir "bygone-launcher.json"
$DefaultCache = Join-Path $ConfigDir "cache-bygone-rdna4"
$DefaultIcons = Join-Path $ConfigDir "input_icons_kbm.gfx"
$LogPath      = Join-Path $ConfigDir "bygone_launcher_run.log"

function Find-VictoryExe {
    $candidates = @(
        (Join-Path $RepoRoot "target\release\victory.exe"),
        (Join-Path (Split-Path -Parent $RepoRoot) "bin\victory.exe"),
        (Join-Path $RepoRoot "victory.exe")
    )
    foreach ($p in $candidates) { if (Test-Path $p) { return $p } }
    return (Join-Path $RepoRoot "target\release\victory.exe")
}

function Find-FidelityFxDir {
    $candidates = @(
        (Join-Path (Split-Path -Parent $RepoRoot) "bin\fidelityfx"),
        (Join-Path $RepoRoot "fidelityfx"),
        (Join-Path $RepoRoot "target\release\fidelityfx")
    )
    foreach ($p in $candidates) {
        if (Test-Path (Join-Path $p "amd_fidelityfx_framegeneration_dx12.dll")) { return $p }
    }
    return (Join-Path $RepoRoot "fidelityfx")
}

function Get-Defaults {
    [ordered]@{
        GameExe         = ""
        VictoryExe      = (Find-VictoryExe)
        CacheDir        = $DefaultCache
        FidelityFxDir   = (Find-FidelityFxDir)
        Preset          = "performance"
        Console         = "series-x"
        Fsr1080p        = "performance"
        FsrFrameGen     = $true
        BvhBuilder      = $false
        Borderless      = $true
        KbmGta          = $true
        FpsCap          = "240"
        LowShadows      = "1024"
        LodScale        = "0.25"
        SmallCull       = "3.5"
        VehicleLodBias  = "1.5"
        TextureBudgetMb = "6656"
    }
}

function Load-Config {
    $cfg = Get-Defaults
    if (Test-Path $ConfigPath) {
        try {
            $saved = Get-Content $ConfigPath -Raw | ConvertFrom-Json
            foreach ($k in @($cfg.Keys)) {
                if ($null -ne $saved.$k) { $cfg[$k] = $saved.$k }
            }
        } catch {}
    }
    if (-not $cfg.VictoryExe -or -not (Test-Path $cfg.VictoryExe)) { $cfg.VictoryExe = Find-VictoryExe }
    if (-not $cfg.FidelityFxDir -or -not (Test-Path (Join-Path $cfg.FidelityFxDir "amd_fidelityfx_framegeneration_dx12.dll"))) {
        $cfg.FidelityFxDir = Find-FidelityFxDir
    }
    return $cfg
}

function Save-Config($cfg) {
    New-Item -ItemType Directory -Force -Path $ConfigDir | Out-Null
    $cfg | ConvertTo-Json -Depth 4 | Set-Content -Path $ConfigPath -Encoding UTF8
}

[xml]$Xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Bygone Launcher" Width="540" SizeToContent="Height"
        ResizeMode="CanMinimize" WindowStartupLocation="CenterScreen"
        Background="#18181B" Foreground="#F4F4F5"
        FontFamily="Segoe UI Variable Text, Segoe UI" FontSize="13">
    <Window.Resources>
        <Style TargetType="TextBlock">
            <Setter Property="Foreground" Value="#E4E4E7"/>
        </Style>
        <Style TargetType="TextBox">
            <Setter Property="Background" Value="#121215"/>
            <Setter Property="Foreground" Value="#F4F4F5"/>
            <Setter Property="BorderBrush" Value="#2E2E35"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="8,6"/>
            <Setter Property="VerticalContentAlignment" Value="Center"/>
        </Style>
        <Style TargetType="ComboBox">
            <Setter Property="Background" Value="#121215"/>
            <Setter Property="Foreground" Value="#18181B"/>
            <Setter Property="BorderBrush" Value="#2E2E35"/>
            <Setter Property="Padding" Value="8,5"/>
            <Setter Property="Height" Value="30"/>
        </Style>
        <Style TargetType="CheckBox">
            <Setter Property="Foreground" Value="#E4E4E7"/>
            <Setter Property="Margin" Value="0,6,0,0"/>
            <Setter Property="VerticalContentAlignment" Value="Center"/>
        </Style>
        <Style x:Key="SubtleBtn" TargetType="Button">
            <Setter Property="Background" Value="#27272A"/>
            <Setter Property="Foreground" Value="#E4E4E7"/>
            <Setter Property="BorderBrush" Value="#3F3F46"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="12,6"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}"
                                CornerRadius="5" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#323238"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#202024"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        <Style x:Key="PrimaryBtn" TargetType="Button" BasedOn="{StaticResource SubtleBtn}">
            <Setter Property="Background" Value="#2563EB"/>
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="BorderBrush" Value="#3B82F6"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="1" CornerRadius="5" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#1D4ED8"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#1E40AF"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        <Style x:Key="Card" TargetType="Border">
            <Setter Property="Background" Value="#202024"/>
            <Setter Property="BorderBrush" Value="#2C2C32"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="CornerRadius" Value="7"/>
            <Setter Property="Padding" Value="14,12"/>
            <Setter Property="Margin" Value="0,0,0,10"/>
        </Style>
    </Window.Resources>

    <StackPanel Margin="18,16,18,16">
        <!-- Header -->
        <DockPanel Margin="0,0,0,14">
            <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                <TextBlock Text="Bygone" FontSize="18" FontWeight="SemiBold" Foreground="#FAFAFA"/>
                <TextBlock Text="v16" FontSize="12" Foreground="#71717A" Margin="7,4,0,0"/>
            </StackPanel>
            <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
                <Ellipse Name="DotBin" Width="7" Height="7" Fill="#71717A" Margin="0,0,5,0"/>
                <TextBlock Text="Binary" FontSize="11.5" Foreground="#A1A1AA" Margin="0,0,12,0"/>
                <Ellipse Name="DotFsr" Width="7" Height="7" Fill="#71717A" Margin="0,0,5,0"/>
                <TextBlock Text="FSR 3" FontSize="11.5" Foreground="#A1A1AA" Margin="0,0,12,0"/>
                <Ellipse Name="DotIcons" Width="7" Height="7" Fill="#71717A" Margin="0,0,5,0"/>
                <TextBlock Text="KBM Icons" FontSize="11.5" Foreground="#A1A1AA"/>
            </StackPanel>
        </DockPanel>

        <!-- Missing Setup Banner (auto-hides once ready) -->
        <Border Name="SetupBanner" Style="{StaticResource Card}" Background="#241F16" BorderBrush="#524322" Visibility="Collapsed">
            <DockPanel>
                <TextBlock Name="TxtSetupHint" Text="First-time setup required." Foreground="#FDE68A" FontSize="12" VerticalAlignment="Center"/>
                <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                    <Button Name="BtnQuickBuild" Content="Build victory.exe" Style="{StaticResource SubtleBtn}" Margin="8,0,0,0" Padding="10,4" FontSize="12"/>
                    <Button Name="BtnQuickFsr" Content="Get FSR DLLs" Style="{StaticResource SubtleBtn}" Margin="6,0,0,0" Padding="10,4" FontSize="12"/>
                </StackPanel>
            </DockPanel>
        </Border>

        <!-- Executable -->
        <Border Style="{StaticResource Card}">
            <StackPanel>
                <TextBlock Text="Title Executable" FontSize="11.5" Foreground="#A1A1AA" Margin="0,0,0,6"/>
                <Grid>
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="*"/>
                        <ColumnDefinition Width="Auto"/>
                    </Grid.ColumnDefinitions>
                    <TextBox Name="TxtGameExe" Grid.Column="0" Height="32"/>
                    <Button Name="BtnBrowseGame" Grid.Column="1" Content="Browse" Style="{StaticResource SubtleBtn}" Margin="8,0,0,0" Height="32"/>
                </Grid>
            </StackPanel>
        </Border>

        <!-- Preset Selector -->
        <Border Style="{StaticResource Card}">
            <StackPanel>
                <TextBlock Text="Preset" FontSize="11.5" Foreground="#A1A1AA" Margin="0,0,0,8"/>
                <UniformGrid Columns="3">
                    <Button Name="BtnPresetPerf" Content="Performance" Style="{StaticResource SubtleBtn}" Margin="0,0,6,0" Height="32"/>
                    <Button Name="BtnPresetBal" Content="Balanced" Style="{StaticResource SubtleBtn}" Margin="3,0,3,0" Height="32"/>
                    <Button Name="BtnPresetRtx" Content="Full RTX" Style="{StaticResource SubtleBtn}" Margin="6,0,0,0" Height="32"/>
                </UniformGrid>
            </StackPanel>
        </Border>

        <!-- Core Settings -->
        <Border Style="{StaticResource Card}">
            <StackPanel>
                <Grid Margin="0,0,0,8">
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="*"/>
                        <ColumnDefinition Width="12"/>
                        <ColumnDefinition Width="95"/>
                    </Grid.ColumnDefinitions>
                    <StackPanel Grid.Column="0">
                        <TextBlock Text="Upscaling" FontSize="11.5" Foreground="#A1A1AA" Margin="0,0,0,4"/>
                        <ComboBox Name="CmbFsr">
                            <ComboBoxItem Content="1080p Performance" Tag="performance"/>
                            <ComboBoxItem Content="1080p Balanced" Tag="balanced"/>
                            <ComboBoxItem Content="1080p Quality" Tag="quality"/>
                            <ComboBoxItem Content="Native (Off)" Tag="off"/>
                        </ComboBox>
                    </StackPanel>
                    <StackPanel Grid.Column="2">
                        <TextBlock Text="FPS Cap" FontSize="11.5" Foreground="#A1A1AA" Margin="0,0,0,4"/>
                        <TextBox Name="TxtFpsCap" Height="30"/>
                    </StackPanel>
                </Grid>

                <UniformGrid Columns="2" Margin="0,2,0,0">
                    <CheckBox Name="ChkFsrFg" Content="2x Frame Generation (FSR 3)"/>
                    <CheckBox Name="ChkBvh" Content="Ray Tracing (BVH)"/>
                    <CheckBox Name="ChkBorderless" Content="Borderless Fullscreen"/>
                    <CheckBox Name="ChkKbm" Content="Keyboard &amp; Mouse + PC Icons"/>
                </UniformGrid>
            </StackPanel>
        </Border>

        <!-- Collapsible Advanced -->
        <Expander Name="ExpAdvanced" Header="Advanced" Foreground="#A1A1AA" Margin="2,0,2,12" IsExpanded="False">
            <Border Style="{StaticResource Card}" Margin="0,8,0,0">
                <StackPanel>
                    <UniformGrid Columns="3" Margin="0,0,0,10">
                        <StackPanel Margin="0,0,8,0">
                            <TextBlock Text="Console" FontSize="11.5" Foreground="#A1A1AA" Margin="0,0,0,4"/>
                            <ComboBox Name="CmbConsole">
                                <ComboBoxItem Content="series-x"/>
                                <ComboBoxItem Content="series-s"/>
                            </ComboBox>
                        </StackPanel>
                        <StackPanel Margin="4,0,4,0">
                            <TextBlock Text="Shadows" FontSize="11.5" Foreground="#A1A1AA" Margin="0,0,0,4"/>
                            <ComboBox Name="CmbShadows">
                                <ComboBoxItem Content="1024"/>
                                <ComboBoxItem Content="1280"/>
                                <ComboBoxItem Content="2048"/>
                                <ComboBoxItem Content="0"/>
                            </ComboBox>
                        </StackPanel>
                        <StackPanel Margin="8,0,0,0">
                            <TextBlock Text="Texture Budget (MB)" FontSize="11.5" Foreground="#A1A1AA" Margin="0,0,0,4"/>
                            <TextBox Name="TxtTexBudget" Height="30"/>
                        </StackPanel>
                    </UniformGrid>

                    <TextBlock Text="Cache Folder" FontSize="11.5" Foreground="#A1A1AA" Margin="0,0,0,4"/>
                    <Grid Margin="0,0,0,10">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                        </Grid.ColumnDefinitions>
                        <TextBox Name="TxtCacheDir" Grid.Column="0" Height="30"/>
                        <Button Name="BtnOpenCache" Grid.Column="1" Content="Open" Style="{StaticResource SubtleBtn}" Margin="8,0,0,0" Height="30"/>
                    </Grid>

                    <WrapPanel>
                        <Button Name="BtnBuild" Content="Build victory.exe" Style="{StaticResource SubtleBtn}" Margin="0,0,6,6" FontSize="12"/>
                        <Button Name="BtnGetFsr" Content="Get FSR DLLs" Style="{StaticResource SubtleBtn}" Margin="0,0,6,6" FontSize="12"/>
                        <Button Name="BtnMakeIcons" Content="Generate KBM Icons" Style="{StaticResource SubtleBtn}" Margin="0,0,6,6" FontSize="12"/>
                        <Button Name="BtnBackupSaves" Content="Backup Saves" Style="{StaticResource SubtleBtn}" Margin="0,0,6,6" FontSize="12"/>
                        <Button Name="BtnOpenLog" Content="Log" Style="{StaticResource SubtleBtn}" Margin="0,0,0,6" FontSize="12"/>
                    </WrapPanel>
                </StackPanel>
            </Border>
        </Expander>

        <!-- Footer -->
        <DockPanel>
            <TextBlock Name="TxtStatus" Text="Ready" FontSize="12" Foreground="#A1A1AA" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" MaxWidth="290"/>
            <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                <Button Name="BtnStop" Content="Stop" Style="{StaticResource SubtleBtn}" Width="68" Height="36" Margin="0,0,8,0" Visibility="Collapsed"/>
                <Button Name="BtnPlay" Content="Play" Style="{StaticResource PrimaryBtn}" Width="120" Height="36" FontSize="13.5"/>
            </StackPanel>
        </DockPanel>
    </StackPanel>
</Window>
"@

$Reader = New-Object System.Xml.XmlNodeReader $Xaml
$Window = [Windows.Markup.XamlReader]::Load($Reader)
$UI = @{}
$Xaml.SelectNodes("//*[@Name]") | ForEach-Object { $UI[$_.Name] = $Window.FindName($_.Name) }

if ($SelfTest) {
    Write-Output "BYGONE_LAUNCHER_WPF_OK | Controls=$($UI.Count)"
    exit 0
}

$script:Cfg = Load-Config

function Set-Combo($cmb, $val) {
    foreach ($item in $cmb.Items) {
        $v = if ($item.Tag) { "$($item.Tag)" } else { "$($item.Content)" }
        if ($v -eq "$val") { $cmb.SelectedItem = $item; return }
    }
    if ($cmb.Items.Count -gt 0) { $cmb.SelectedIndex = 0 }
}

function Get-Combo($cmb) {
    $it = $cmb.SelectedItem
    if ($null -eq $it) { return "" }
    if ($it.Tag) { return "$($it.Tag)" }
    return "$($it.Content)"
}

function Highlight-Preset($name) {
    $map = @{
        performance = $UI.BtnPresetPerf
        balanced    = $UI.BtnPresetBal
        rtx         = $UI.BtnPresetRtx
    }
    foreach ($kv in $map.GetEnumerator()) {
        if ($kv.Key -eq $name) {
            $kv.Value.Background  = [Windows.Media.BrushConverter]::new().ConvertFromString("#1E3A8A")
            $kv.Value.BorderBrush = [Windows.Media.BrushConverter]::new().ConvertFromString("#3B82F6")
        } else {
            $kv.Value.Background  = [Windows.Media.BrushConverter]::new().ConvertFromString("#27272A")
            $kv.Value.BorderBrush = [Windows.Media.BrushConverter]::new().ConvertFromString("#3F3F46")
        }
    }
}

function Apply-ToUI($c) {
    $UI.TxtGameExe.Text   = $c.GameExe
    $UI.TxtCacheDir.Text  = $c.CacheDir
    $UI.TxtFpsCap.Text    = $c.FpsCap
    $UI.TxtTexBudget.Text = $c.TextureBudgetMb
    Set-Combo $UI.CmbFsr     $c.Fsr1080p
    Set-Combo $UI.CmbConsole $c.Console
    Set-Combo $UI.CmbShadows $c.LowShadows
    $UI.ChkFsrFg.IsChecked      = [bool]$c.FsrFrameGen
    $UI.ChkBvh.IsChecked        = [bool]$c.BvhBuilder
    $UI.ChkBorderless.IsChecked = [bool]$c.Borderless
    $UI.ChkKbm.IsChecked        = [bool]$c.KbmGta
    Highlight-Preset $c.Preset
}

function Read-FromUI {
    $c = $script:Cfg
    $c.GameExe         = $UI.TxtGameExe.Text.Trim()
    $c.CacheDir        = $UI.TxtCacheDir.Text.Trim()
    $c.FpsCap          = $UI.TxtFpsCap.Text.Trim()
    $c.TextureBudgetMb = $UI.TxtTexBudget.Text.Trim()
    $c.Fsr1080p        = Get-Combo $UI.CmbFsr
    $c.Console         = Get-Combo $UI.CmbConsole
    $c.LowShadows      = Get-Combo $UI.CmbShadows
    $c.FsrFrameGen     = [bool]$UI.ChkFsrFg.IsChecked
    $c.BvhBuilder      = [bool]$UI.ChkBvh.IsChecked
    $c.Borderless      = [bool]$UI.ChkBorderless.IsChecked
    $c.KbmGta          = [bool]$UI.ChkKbm.IsChecked
    $c.VictoryExe      = Find-VictoryExe
    $c.FidelityFxDir   = Find-FidelityFxDir
    return $c
}

function Update-Indicators {
    $green = [Windows.Media.BrushConverter]::new().ConvertFromString("#22C55E")
    $amber = [Windows.Media.BrushConverter]::new().ConvertFromString("#F59E0B")
    $muted = [Windows.Media.BrushConverter]::new().ConvertFromString("#52525B")

    $vExe = Find-VictoryExe
    $fDir = Find-FidelityFxDir
    $hasBin   = Test-Path $vExe
    $hasFsr   = Test-Path (Join-Path $fDir "amd_fidelityfx_framegeneration_dx12.dll")
    $hasIcons = Test-Path $DefaultIcons

    $UI.DotBin.Fill   = if ($hasBin) { $green } else { $amber }
    $UI.DotFsr.Fill   = if ($hasFsr) { $green } else { $amber }
    $UI.DotIcons.Fill = if ($hasIcons) { $green } else { $muted }

    $UI.BtnQuickBuild.Visibility = if ($hasBin) { "Collapsed" } else { "Visible" }
    $UI.BtnQuickFsr.Visibility   = if ($hasFsr) { "Collapsed" } else { "Visible" }
    if (-not $hasBin -or -not $hasFsr) {
        $UI.SetupBanner.Visibility = "Visible"
        $UI.TxtSetupHint.Text = if (-not $hasBin) { "Build victory.exe to play." } else { "Install FSR DLLs for Frame Gen." }
    } else {
        $UI.SetupBanner.Visibility = "Collapsed"
    }

    $running = Get-Process -Name victory -ErrorAction SilentlyContinue
    if ($running) {
        $UI.BtnStop.Visibility = "Visible"
        $UI.TxtStatus.Text = "Running (PID $($running[0].Id))"
    } else {
        $UI.BtnStop.Visibility = "Collapsed"
    }
}

function Start-BuildTerminal {
    $UI.TxtStatus.Text = "Building in terminal..."
    Start-Process powershell.exe -ArgumentList "-NoProfile -NoExit -Command `"Set-Location '$RepoRoot'; cargo build --release -p victory --locked`""
}

function Start-FsrTerminal {
    $scriptPath = Join-Path $RepoRoot "scripts\get-amd-fidelityfx.ps1"
    $outDir = Find-FidelityFxDir
    $UI.TxtStatus.Text = "Downloading AMD FidelityFX DLLs..."
    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -NoExit -File `"$scriptPath`" -OutDir `"$outDir`""
}

$UI.BtnBrowseGame.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Filter = "Executable (*.exe)|*.exe|All Files (*.*)|*.*"
    if ($dlg.ShowDialog() -eq "OK") {
        $UI.TxtGameExe.Text = $dlg.FileName
        Save-Config (Read-FromUI)
    }
})

$UI.BtnPresetPerf.Add_Click({
    $script:Cfg.Preset = "performance"
    $script:Cfg.Fsr1080p = "performance"; $script:Cfg.FsrFrameGen = $true; $script:Cfg.BvhBuilder = $false
    $script:Cfg.LowShadows = "1024"; $script:Cfg.LodScale = "0.25"; $script:Cfg.SmallCull = "3.5"; $script:Cfg.VehicleLodBias = "1.5"
    Apply-ToUI $script:Cfg
    Save-Config (Read-FromUI)
    $UI.TxtStatus.Text = "Performance preset applied"
})

$UI.BtnPresetBal.Add_Click({
    $script:Cfg.Preset = "balanced"
    $script:Cfg.Fsr1080p = "quality"; $script:Cfg.FsrFrameGen = $true; $script:Cfg.BvhBuilder = $false
    $script:Cfg.LowShadows = "1280"; $script:Cfg.LodScale = "0.35"; $script:Cfg.SmallCull = "2.5"; $script:Cfg.VehicleLodBias = "1.0"
    Apply-ToUI $script:Cfg
    Save-Config (Read-FromUI)
    $UI.TxtStatus.Text = "Balanced preset applied"
})

$UI.BtnPresetRtx.Add_Click({
    $script:Cfg.Preset = "rtx"
    $script:Cfg.Fsr1080p = "performance"; $script:Cfg.FsrFrameGen = $true; $script:Cfg.BvhBuilder = $true
    $script:Cfg.LowShadows = "1024"; $script:Cfg.LodScale = "0.25"; $script:Cfg.SmallCull = "3.5"; $script:Cfg.VehicleLodBias = "1.5"
    Apply-ToUI $script:Cfg
    Save-Config (Read-FromUI)
    $UI.TxtStatus.Text = "Full RTX preset applied"
})

$UI.BtnQuickBuild.Add_Click({ Start-BuildTerminal })
$UI.BtnBuild.Add_Click({ Start-BuildTerminal })
$UI.BtnQuickFsr.Add_Click({ Start-FsrTerminal })
$UI.BtnGetFsr.Add_Click({ Start-FsrTerminal })

$UI.BtnOpenCache.Add_Click({
    $dir = $UI.TxtCacheDir.Text.Trim()
    if ($dir) {
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        Start-Process explorer.exe $dir
    }
})

$UI.BtnMakeIcons.Add_Click({
    $g = $UI.TxtGameExe.Text.Trim()
    if (-not $g -or -not (Test-Path $g)) {
        $UI.TxtStatus.Text = "Select title executable first"
        return
    }
    $rpf = Join-Path (Split-Path $g) "data.rpf"
    $py = Join-Path $RepoRoot "scripts\make-kbm-icons.py"
    $font = if (Test-Path "C:\Windows\Fonts\bahnschrift.ttf") { "C:\Windows\Fonts\bahnschrift.ttf" } else { "C:\Windows\Fonts\arialbd.ttf" }
    $UI.TxtStatus.Text = "Generating KBM icons..."
    Start-Process powershell.exe -ArgumentList "-NoProfile -NoExit -Command `"python -I '$py' '$rpf' '$DefaultIcons' --font '$font'`""
})

$UI.BtnBackupSaves.Add_Click({
    $dataDir = Join-Path $ConfigDir "data"
    if (-not (Test-Path $dataDir)) { $UI.TxtStatus.Text = "No save folder found"; return }
    $zip = Join-Path $ConfigDir ("saves-backup-" + (Get-Date).ToString("yyyyMMdd-HHmmss") + ".zip")
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList "-NoProfile -Command `"Compress-Archive -Path '$dataDir\*' -DestinationPath '$zip' -Force`""
    $UI.TxtStatus.Text = "Backing up saves..."
})

$UI.BtnOpenLog.Add_Click({
    if (Test-Path $LogPath) { Start-Process notepad.exe $LogPath } else { $UI.TxtStatus.Text = "No log file yet" }
})

$UI.BtnStop.Add_Click({
    Get-Process -Name victory -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    $UI.TxtStatus.Text = "Stopped"
    Update-Indicators
})

$UI.BtnPlay.Add_Click({
    $c = Read-FromUI
    Save-Config $c
    if (-not $c.VictoryExe -or -not (Test-Path $c.VictoryExe)) {
        $UI.TxtStatus.Text = "victory.exe missing - click Build"
        return
    }
    if (-not $c.GameExe -or -not (Test-Path $c.GameExe)) {
        $UI.TxtStatus.Text = "Select your title executable first"
        return
    }

    New-Item -ItemType Directory -Force -Path $ConfigDir | Out-Null
    $b = { param($v) if ($v) { "1" } else { "0" } }
    $bvh = [bool]$c.BvhBuilder
    $envMap = @{
        VICTORY_CACHE_DIR                  = $c.CacheDir
        VICTORY_FIDELITYFX_DIR             = $c.FidelityFxDir
        VICTORY_FSR_1080P                  = $c.Fsr1080p
        VICTORY_FSR_FRAMEGEN               = (& $b $c.FsrFrameGen)
        VICTORY_FRAMEGEN_HUDLESS           = (& $b $c.FsrFrameGen)
        VICTORY_BORDERLESS                 = (& $b $c.Borderless)
        VICTORY_FPS_CAP                    = $c.FpsCap
        VICTORY_BVH_BUILDER                = (& $b $bvh)
        VICTORY_BVH_NO_HIT                 = (& $b (-not $bvh))
        VICTORY_AMBIENT                    = $(if ($bvh) { "0.8" } else { "1.0" })
        VICTORY_AMBIENT_ONCE               = "0"
        VICTORY_AMBIENT_AIR                = "1.5"
        VICTORY_AMBIENT_ALPHA              = "1.0"
        VICTORY_AMBIENT_SPECULAR           = "1"
        VICTORY_AMBIENT_SPECULAR_BOUND     = "1"
        VICTORY_RDNA4_FIX                  = "1"
        VICTORY_LOW_SHADOWS                = $c.LowShadows
        VICTORY_LOW_VOLUMETRIC             = "1"
        VICTORY_LOD_SCALE                  = $c.LodScale
        VICTORY_SMALL_CULL                 = $c.SmallCull
        VICTORY_VEHICLE_LOD_BIAS           = $c.VehicleLodBias
        VICTORY_TEXTURE_POOL               = "0"
        VICTORY_CARD_ROOM_FOR_TARGETS_MB   = "1536"
        VICTORY_CARD_BUFFERS_MB            = "3072"
        VICTORY_TEXTURE_BUDGET_MB          = $c.TextureBudgetMb
        VICTORY_UPLOAD_POOL_MB             = "512"
        VICTORY_INPLACE                    = "0"
        VICTORY_LEVELS_ON_DEMAND           = "0"
        VICTORY_PC_TEX_CACHE               = "0"
        VICTORY_THIN                       = "0"
        VICTORY_CARD_AWAKE                 = "0"
        VICTORY_REFRESH_LOCKLESS           = "1"
        VICTORY_APU_ASYNC                  = "1"
        VICTORY_WIDE_THREADS               = "5"
        VICTORY_LAND_THREADS               = "4"
        VICTORY_WINDOWS_BAR_MB             = "1024"
        VICTORY_SMART_BARRIERS             = "0"
        VICTORY_ASYNC_SUBMIT               = "1"
        VICTORY_RELAY                      = "2"
        VICTORY_WIDE_BACK                  = "1"
        VICTORY_JOIN_COPIES                = "1"
        VICTORY_RELAY_COPY                 = "1"
        VICTORY_LIBRARY_LOCK               = "store"
        VICTORY_PIPELINE_LOWEST            = "0"
        VICTORY_PIPELINE_WAIT_MS           = "50"
        VICTORY_PORT_CONSTANTS             = "1"
        VICTORY_PORT_DESCRIPTORS           = "1"
        VICTORY_PORT_DESCRIPTORS_EVERY     = "8"
        VICTORY_PORT_DESCRIPTORS_CHECK     = "2"
        VICTORY_PORT_CBV                   = "1"
        VICTORY_PORT_GUARD                 = "1"
        VICTORY_PORT_JOURNAL               = "1"
        VICTORY_KBM_GTA                    = (& $b $c.KbmGta)
        VICTORY_MOUSE_AUTOLOCK             = (& $b $c.KbmGta)
        VICTORY_INPUT_LATCH                = (& $b $c.KbmGta)
        VICTORY_LOG                        = "warn"
    }
    if ($c.KbmGta -and (Test-Path $DefaultIcons)) {
        $envMap["VICTORY_REPLACE_STREAMS"] = "data.rpf@293433344=$DefaultIcons"
    }

    # Apply env vars transiently for Start-Process (native OS file redirection: zero pipe deadlocks)
    $prevEnv = @{}
    try {
        foreach ($kv in $envMap.GetEnumerator()) {
            $prevEnv[$kv.Key] = [System.Environment]::GetEnvironmentVariable($kv.Key, "Process")
            [System.Environment]::SetEnvironmentVariable($kv.Key, $kv.Value, "Process")
        }
        $argsList = @("run", "`"$($c.GameExe)`"", "--console", $c.Console, "--execute")
        $proc = Start-Process -FilePath $c.VictoryExe -ArgumentList $argsList `
            -WorkingDirectory (Split-Path $c.VictoryExe) `
            -RedirectStandardError $LogPath -WindowStyle Hidden -PassThru
        $UI.TxtStatus.Text = "Running (PID $($proc.Id))"
        $UI.BtnStop.Visibility = "Visible"
    } finally {
        foreach ($kv in $prevEnv.GetEnumerator()) {
            [System.Environment]::SetEnvironmentVariable($kv.Key, $kv.Value, "Process")
        }
    }
})

$timer = New-Object System.Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromSeconds(2)
$timer.Add_Tick({ Update-Indicators })
$timer.Start()

Apply-ToUI $script:Cfg
Update-Indicators
$Window.ShowDialog() | Out-Null
$timer.Stop()
