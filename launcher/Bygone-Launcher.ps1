<#
.SYNOPSIS
Bygone Launcher — Zero-EXE, 100% open-source Windows WPF launcher for victory-bygone.
Manages all VICTORY_* graphics, RAGE 9 engine, memory/CPU, KBM, and setup tools.
#>
[CmdletBinding()]
param(
    [switch]$SelfTest
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$ConfigDir = Join-Path $env:LOCALAPPDATA "VIctory"
$ConfigPath = Join-Path $ConfigDir "bygone-launcher.json"
$DefaultCache = Join-Path $ConfigDir "cache-bygone-rdna4"
$DefaultFfx = Join-Path $RepoRoot "fidelityfx"
$DefaultIcons = Join-Path $ConfigDir "input_icons_kbm.gfx"
New-Item -ItemType Directory -Force -Path $ConfigDir | Out-Null

function Get-DefaultConfig {
    [ordered]@{
        GameExe                  = ""
        VictoryExe               = ""
        CacheDir                 = $DefaultCache
        FidelityFxDir            = $DefaultFfx
        Console                  = "series-x"
        Fsr1080p                 = "performance"
        FsrFrameGen              = $true
        FrameGenHudless          = $true
        Borderless               = $true
        FpsCap                   = "240"
        BvhBuilder               = $false
        BvhNoHit                 = $true
        Ambient                  = "1.0"
        AmbientOnce              = $false
        AmbientAir               = "1.5"
        AmbientAlpha             = "1.0"
        AmbientSpecular          = $true
        AmbientSpecularBound     = $true
        Rdna4Fix                 = $true
        LowShadows               = "1024"
        LowVolumetric            = $true
        LodScale                 = "0.25"
        SmallCull                = "3.5"
        VehicleLodBias           = "1.5"
        TexturePool              = $false
        CardRoomTargetsMb        = "1536"
        CardBuffersMb            = "3072"
        TextureBudgetMb          = "6656"
        UploadPoolMb             = "512"
        LevelsOnDemand           = $false
        PcTexCache               = $false
        RefreshLockless          = $true
        ApuAsync                 = $true
        WideThreads              = "5"
        LandThreads              = "4"
        Thin                     = $false
        CardAwake                = $false
        PortConstants            = $true
        PortDescriptors          = $true
        PortDescriptorsEvery     = "8"
        PortDescriptorsCheck     = "2"
        PortCbv                  = $true
        PortGuard                = $true
        PortJournal              = $true
        KbmGta                   = $true
        MouseAutoLock            = $true
        InputLatch               = $true
        MouseSens                = "1.0"
        MouseInvertY             = $false
        UseKbmIcons              = $true
        LogLevel                 = "warn"
    }
}

function Load-Config {
    $cfg = Get-DefaultConfig
    if (Test-Path $ConfigPath) {
        try {
            $loaded = Get-Content $ConfigPath -Raw | ConvertFrom-Json
            foreach ($k in @($cfg.Keys)) {
                if ($null -ne $loaded.$k) { $cfg[$k] = $loaded.$k }
            }
        } catch {}
    }
    if (-not $cfg.VictoryExe -or -not (Test-Path $cfg.VictoryExe)) {
        foreach ($cand in @(
            (Join-Path $RepoRoot "target\release\victory.exe"),
            (Join-Path $RepoRoot "..\bin\victory.exe"),
            (Join-Path $RepoRoot "victory.exe")
        )) {
            if (Test-Path $cand) { $cfg.VictoryExe = (Resolve-Path $cand).Path; break }
        }
    }
    if (-not (Test-Path $cfg.FidelityFxDir)) {
        $alt = Join-Path $RepoRoot "..\bin\fidelityfx"
        if (Test-Path $alt) { $cfg.FidelityFxDir = (Resolve-Path $alt).Path }
    }
    return $cfg
}

function Save-Config($cfg) {
    $cfg | ConvertTo-Json -Depth 4 | Set-Content -Path $ConfigPath -Encoding UTF8
}

[xml]$Xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Bygone Launcher — victory-bygone v16 (AMD RDNA4 &amp; 16 GB RAM)"
        Width="860" Height="640" MinWidth="780" MinHeight="560"
        WindowStartupLocation="CenterScreen"
        Background="#12141A" Foreground="#E6EAF2" FontFamily="Segoe UI">
    <Window.Resources>
        <Style TargetType="TabItem">
            <Setter Property="Background" Value="#1B1F2A"/>
            <Setter Property="Foreground" Value="#B4BDD0"/>
            <Setter Property="Padding" Value="14,8"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="TabItem">
                        <Border Name="Bd" Background="{TemplateBinding Background}" CornerRadius="6,6,0,0" Margin="0,0,4,0" Padding="{TemplateBinding Padding}">
                            <ContentPresenter ContentSource="Header" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#2563EB"/>
                                <Setter Property="Foreground" Value="White"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        <Style TargetType="Button">
            <Setter Property="Background" Value="#252B3B"/>
            <Setter Property="Foreground" Value="#F1F5F9"/>
            <Setter Property="BorderBrush" Value="#364156"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="12,6"/>
            <Setter Property="Cursor" Value="Hand"/>
        </Style>
        <Style TargetType="TextBox">
            <Setter Property="Background" Value="#1B1F2A"/>
            <Setter Property="Foreground" Value="#F1F5F9"/>
            <Setter Property="BorderBrush" Value="#364156"/>
            <Setter Property="Padding" Value="6,4"/>
        </Style>
        <Style TargetType="ComboBox">
            <Setter Property="Background" Value="#1B1F2A"/>
            <Setter Property="Foreground" Value="#111827"/>
            <Setter Property="Padding" Value="6,4"/>
        </Style>
        <Style TargetType="CheckBox">
            <Setter Property="Foreground" Value="#E2E8F0"/>
            <Setter Property="Margin" Value="0,4,12,4"/>
        </Style>
        <Style TargetType="GroupBox">
            <Setter Property="BorderBrush" Value="#2A3142"/>
            <Setter Property="Foreground" Value="#93C5FD"/>
            <Setter Property="Padding" Value="10"/>
            <Setter Property="Margin" Value="0,0,0,10"/>
        </Style>
    </Window.Resources>

    <Grid Margin="14">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <DockPanel Grid.Row="0" Margin="0,0,0,10">
            <StackPanel DockPanel.Dock="Left">
                <TextBlock Text="BYGONE LAUNCHER (v16)" FontSize="20" FontWeight="Bold" Foreground="#60A5FA"/>
                <TextBlock Text="Zero-EXE Open-Source GUI for victory-bygone (AMD RX 9000 / RDNA4 + 16 GB RAM)" FontSize="12" Foreground="#94A3B8"/>
            </StackPanel>
            <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
                <Button Name="BtnPresetPerf" Content="Performance (RT Off)" Margin="0,0,6,0" Background="#1E3A8A"/>
                <Button Name="BtnPresetBal" Content="Balanced (FSR Quality)" Margin="0,0,6,0"/>
                <Button Name="BtnPresetRtx" Content="Full RTX (BVH On)"/>
            </StackPanel>
        </DockPanel>

        <TabControl Grid.Row="1" Background="#161922" BorderBrush="#2A3142">
            <!-- TAB 1: PLAY & PATHS -->
            <TabItem Header="Play &amp; Setup">
                <ScrollViewer VerticalScrollBarVisibility="Auto" Padding="10">
                    <StackPanel>
                        <GroupBox Header="1. Paths (Required)">
                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="150"/>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="95"/>
                                </Grid.ColumnDefinitions>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                </Grid.RowDefinitions>

                                <TextBlock Grid.Row="0" Grid.Column="0" Text="Title Executable:" VerticalAlignment="Center" Margin="0,4"/>
                                <TextBox Grid.Row="0" Grid.Column="1" Name="TxtGameExe" Margin="4"/>
                                <Button Grid.Row="0" Grid.Column="2" Name="BtnBrowseGame" Content="Browse..." Margin="4"/>

                                <TextBlock Grid.Row="1" Grid.Column="0" Text="victory.exe Build:" VerticalAlignment="Center" Margin="0,4"/>
                                <TextBox Grid.Row="1" Grid.Column="1" Name="TxtVictoryExe" Margin="4"/>
                                <Button Grid.Row="1" Grid.Column="2" Name="BtnBrowseVictory" Content="Browse..." Margin="4"/>

                                <TextBlock Grid.Row="2" Grid.Column="0" Text="Shader Cache Dir:" VerticalAlignment="Center" Margin="0,4"/>
                                <TextBox Grid.Row="2" Grid.Column="1" Name="TxtCacheDir" Margin="4"/>
                                <Button Grid.Row="2" Grid.Column="2" Name="BtnOpenCache" Content="Open Dir" Margin="4"/>

                                <TextBlock Grid.Row="3" Grid.Column="0" Text="FidelityFX DLL Dir:" VerticalAlignment="Center" Margin="0,4"/>
                                <TextBox Grid.Row="3" Grid.Column="1" Name="TxtFfxDir" Margin="4"/>
                                <Button Grid.Row="3" Grid.Column="2" Name="BtnGetFfx" Content="Get DLLs" Margin="4" Background="#0F766E"/>
                            </Grid>
                        </GroupBox>

                        <GroupBox Header="2. One-Click Maintenance Tools (No Coding Required)">
                            <WrapPanel>
                                <Button Name="BtnBuild" Content="Build victory.exe (Cargo Release)" Margin="0,0,8,6" Background="#1D4ED8"/>
                                <Button Name="BtnMakeIcons" Content="Generate PC KBM Key Icons (.gfx)" Margin="0,0,8,6" Background="#4338CA"/>
                                <Button Name="BtnBackupSaves" Content="Backup Saves (.zip)" Margin="0,0,8,6"/>
                                <Button Name="BtnOpenLog" Content="Open Latest Run Log" Margin="0,0,8,6"/>
                            </WrapPanel>
                        </GroupBox>

                        <GroupBox Header="3. Live Status &amp; Readiness">
                            <TextBox Name="TxtStatus" Height="130" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" FontFamily="Consolas" FontSize="12" Background="#0D1017" Foreground="#A7F3D0"/>
                        </GroupBox>
                    </StackPanel>
                </ScrollViewer>
            </TabItem>

            <!-- TAB 2: GRAPHICS & FSR -->
            <TabItem Header="Graphics &amp; FSR">
                <ScrollViewer VerticalScrollBarVisibility="Auto" Padding="10">
                    <StackPanel>
                        <GroupBox Header="Display, FSR 4.1.2 &amp; AMD FSR 3 Frame Generation">
                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="190"/>
                                    <ColumnDefinition Width="180"/>
                                    <ColumnDefinition Width="190"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                </Grid.RowDefinitions>

                                <TextBlock Grid.Row="0" Grid.Column="0" Text="Console Profile:" VerticalAlignment="Center" Margin="4"/>
                                <ComboBox Grid.Row="0" Grid.Column="1" Name="CmbConsole" Margin="4">
                                    <ComboBoxItem Content="series-x"/>
                                    <ComboBoxItem Content="series-s"/>
                                </ComboBox>

                                <TextBlock Grid.Row="0" Grid.Column="2" Text="FSR 1080p Preset:" VerticalAlignment="Center" Margin="8,4,4,4"/>
                                <ComboBox Grid.Row="0" Grid.Column="3" Name="CmbFsr1080p" Margin="4">
                                    <ComboBoxItem Content="performance"/>
                                    <ComboBoxItem Content="balanced"/>
                                    <ComboBoxItem Content="quality"/>
                                    <ComboBoxItem Content="0"/>
                                </ComboBox>

                                <CheckBox Grid.Row="1" Grid.Column="0" Grid.ColumnSpan="2" Name="ChkFsrFg" Content="AMD FSR 3 Frame Generation 2x"/>
                                <CheckBox Grid.Row="1" Grid.Column="2" Grid.ColumnSpan="2" Name="ChkFgHudless" Content="HUD-less Frame Gen (cleaner UI)"/>

                                <CheckBox Grid.Row="2" Grid.Column="0" Grid.ColumnSpan="2" Name="ChkBorderless" Content="Borderless Fullscreen (F11 / Alt+Enter)"/>
                                <StackPanel Grid.Row="2" Grid.Column="2" Grid.ColumnSpan="2" Orientation="Horizontal">
                                    <TextBlock Text="FPS Cap:" VerticalAlignment="Center" Margin="8,0,6,0"/>
                                    <TextBox Name="TxtFpsCap" Width="80"/>
                                </StackPanel>
                            </Grid>
                        </GroupBox>

                        <GroupBox Header="Lighting, Ray Tracing (BVH) &amp; RDNA4 Fixes">
                            <StackPanel>
                                <WrapPanel>
                                    <CheckBox Name="ChkBvh" Content="Enable Ray Tracing (VICTORY_BVH_BUILDER)"/>
                                    <CheckBox Name="ChkBvhNoHit" Content="BVH No-Hit Stand-In (RT Off)"/>
                                    <CheckBox Name="ChkRdna4Fix" Content="RDNA4 Wave/Probe Fix"/>
                                    <CheckBox Name="ChkAmbOnce" Content="Ambient Once"/>
                                    <CheckBox Name="ChkAmbSpec" Content="Specular Stand-In (No Blue Eyes)"/>
                                    <CheckBox Name="ChkAmbSpecBound" Content="Depthless Specular Fallback"/>
                                </WrapPanel>
                                <Grid Margin="0,8,0,0">
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="160"/>
                                        <ColumnDefinition Width="90"/>
                                        <ColumnDefinition Width="160"/>
                                        <ColumnDefinition Width="90"/>
                                        <ColumnDefinition Width="160"/>
                                        <ColumnDefinition Width="90"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBlock Grid.Column="0" Text="Ambient Level:" VerticalAlignment="Center"/>
                                    <TextBox Grid.Column="1" Name="TxtAmbient" Margin="4"/>
                                    <TextBlock Grid.Column="2" Text="Air Inscattering:" VerticalAlignment="Center" Margin="8,0,0,0"/>
                                    <TextBox Grid.Column="3" Name="TxtAmbientAir" Margin="4"/>
                                    <TextBlock Grid.Column="4" Text="Indoor Dust (Alpha):" VerticalAlignment="Center" Margin="8,0,0,0"/>
                                    <TextBox Grid.Column="5" Name="TxtAmbientAlpha" Margin="4"/>
                                </Grid>
                            </StackPanel>
                        </GroupBox>
                    </StackPanel>
                </ScrollViewer>
            </TabItem>

            <!-- TAB 3: RAGE 9 ENGINE -->
            <TabItem Header="RAGE 9 Engine">
                <ScrollViewer VerticalScrollBarVisibility="Auto" Padding="10">
                    <GroupBox Header="Stage 14 Byte-Verified Engine Knobs (Cuts Open-World Draw Calls ~48%)">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="220"/>
                                <ColumnDefinition Width="160"/>
                                <ColumnDefinition Width="*"/>
                            </Grid.ColumnDefinitions>
                            <Grid.RowDefinitions>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="Auto"/>
                            </Grid.RowDefinitions>

                            <TextBlock Grid.Row="0" Grid.Column="0" Text="Shadow Atlas Resolution:" VerticalAlignment="Center" Margin="4"/>
                            <ComboBox Grid.Row="0" Grid.Column="1" Name="CmbShadows" Margin="4">
                                <ComboBoxItem Content="1024"/>
                                <ComboBoxItem Content="1280"/>
                                <ComboBoxItem Content="1536"/>
                                <ComboBoxItem Content="2048"/>
                                <ComboBoxItem Content="0"/>
                            </ComboBox>
                            <TextBlock Grid.Row="0" Grid.Column="2" Text="1024 = Ultra-Low (fastest), 0 = Stock" Foreground="#94A3B8" VerticalAlignment="Center" Margin="8,0"/>

                            <CheckBox Grid.Row="1" Grid.Column="0" Grid.ColumnSpan="2" Name="ChkLowVol" Content="Low Volumetric / Reflection Map (128px / 7 mips)" Margin="4,8"/>

                            <TextBlock Grid.Row="2" Grid.Column="0" Text="World LOD Scale (0.15-1.0):" VerticalAlignment="Center" Margin="4"/>
                            <TextBox Grid.Row="2" Grid.Column="1" Name="TxtLodScale" Margin="4"/>
                            <TextBlock Grid.Row="2" Grid.Column="2" Text="0.25 recommended (stock Series X = 0.75)" Foreground="#94A3B8" VerticalAlignment="Center" Margin="8,0"/>

                            <TextBlock Grid.Row="3" Grid.Column="0" Text="Small Object Cull (1.0-5.0):" VerticalAlignment="Center" Margin="4"/>
                            <TextBox Grid.Row="3" Grid.Column="1" Name="TxtSmallCull" Margin="4"/>
                            <TextBlock Grid.Row="3" Grid.Column="2" Text="Higher culls tiny distant props (3.5 recommended)" Foreground="#94A3B8" VerticalAlignment="Center" Margin="8,0"/>

                            <TextBlock Grid.Row="4" Grid.Column="0" Text="Vehicle LOD Bias (-2.0-4.0):" VerticalAlignment="Center" Margin="4"/>
                            <TextBox Grid.Row="4" Grid.Column="1" Name="TxtVehLod" Margin="4"/>
                            <TextBlock Grid.Row="4" Grid.Column="2" Text="1.5 recommended (0 = stock)" Foreground="#94A3B8" VerticalAlignment="Center" Margin="8,0"/>
                        </Grid>
                    </GroupBox>
                </ScrollViewer>
            </TabItem>

            <!-- TAB 4: MEMORY, CPU & PORTS -->
            <TabItem Header="Memory, CPU &amp; Ports">
                <ScrollViewer VerticalScrollBarVisibility="Auto" Padding="10">
                    <StackPanel>
                        <GroupBox Header="16 GB RAM / 16 GB VRAM Zero-OOM Memory Tuning">
                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="180"/><ColumnDefinition Width="90"/>
                                    <ColumnDefinition Width="180"/><ColumnDefinition Width="90"/>
                                    <ColumnDefinition Width="180"/><ColumnDefinition Width="90"/>
                                </Grid.ColumnDefinitions>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/>
                                </Grid.RowDefinitions>

                                <TextBlock Grid.Row="0" Grid.Column="0" Text="Card Buffers (MB):" VerticalAlignment="Center"/>
                                <TextBox Grid.Row="0" Grid.Column="1" Name="TxtCardBuf" Margin="4"/>
                                <TextBlock Grid.Row="0" Grid.Column="2" Text="RT Room (MB):" VerticalAlignment="Center" Margin="8,0,0,0"/>
                                <TextBox Grid.Row="0" Grid.Column="3" Name="TxtRtRoom" Margin="4"/>
                                <TextBlock Grid.Row="0" Grid.Column="4" Text="Texture Budget (MB):" VerticalAlignment="Center" Margin="8,0,0,0"/>
                                <TextBox Grid.Row="0" Grid.Column="5" Name="TxtTexBudget" Margin="4"/>

                                <TextBlock Grid.Row="1" Grid.Column="0" Text="Upload Pool (MB):" VerticalAlignment="Center"/>
                                <TextBox Grid.Row="1" Grid.Column="1" Name="TxtUploadPool" Margin="4"/>
                                <TextBlock Grid.Row="1" Grid.Column="2" Text="Wide Threads:" VerticalAlignment="Center" Margin="8,0,0,0"/>
                                <TextBox Grid.Row="1" Grid.Column="3" Name="TxtWideThreads" Margin="4"/>
                                <TextBlock Grid.Row="1" Grid.Column="4" Text="Land Threads:" VerticalAlignment="Center" Margin="8,0,0,0"/>
                                <TextBox Grid.Row="1" Grid.Column="5" Name="TxtLandThreads" Margin="4"/>

                                <WrapPanel Grid.Row="2" Grid.ColumnSpan="6" Margin="0,8,0,0">
                                    <CheckBox Name="ChkTexPool" Content="Texture Pool (Off for 16GB RAM)"/>
                                    <CheckBox Name="ChkLevelsOnDemand" Content="Levels On Demand (Off = No Black Mips)"/>
                                    <CheckBox Name="ChkPcTexCache" Content="PC Linear Disk Cache (Experimental)"/>
                                    <CheckBox Name="ChkLockless" Content="Lockless Texture Refresh"/>
                                    <CheckBox Name="ChkApuAsync" Content="Async Opus Audio (+4% FPS)"/>
                                    <CheckBox Name="ChkThin" Content="THIN Lists"/>
                                    <CheckBox Name="ChkCardAwake" Content="Card Awake (Off for AMD)"/>
                                </WrapPanel>
                            </Grid>
                        </GroupBox>

                        <GroupBox Header="5 GPU Renderer Ports &amp; Logging">
                            <StackPanel>
                                <WrapPanel>
                                    <CheckBox Name="ChkPortConst" Content="Port 1: Constants"/>
                                    <CheckBox Name="ChkPortDesc" Content="Port 2: Descriptors"/>
                                    <CheckBox Name="ChkPortCbv" Content="Port 5: CBV"/>
                                    <CheckBox Name="ChkPortGuard" Content="Port 6: Guard"/>
                                    <CheckBox Name="ChkPortJournal" Content="Port 7: Journal"/>
                                </WrapPanel>
                                <StackPanel Orientation="Horizontal" Margin="0,6,0,0">
                                    <TextBlock Text="Descriptors Every:" VerticalAlignment="Center" Margin="0,0,6,0"/>
                                    <TextBox Name="TxtDescEvery" Width="50" Margin="0,0,14,0"/>
                                    <TextBlock Text="Check:" VerticalAlignment="Center" Margin="0,0,6,0"/>
                                    <TextBox Name="TxtDescCheck" Width="50" Margin="0,0,14,0"/>
                                    <TextBlock Text="Log Level:" VerticalAlignment="Center" Margin="0,0,6,0"/>
                                    <ComboBox Name="CmbLogLevel" Width="100">
                                        <ComboBoxItem Content="warn"/>
                                        <ComboBoxItem Content="info"/>
                                        <ComboBoxItem Content="error"/>
                                    </ComboBox>
                                </StackPanel>
                            </StackPanel>
                        </GroupBox>
                    </StackPanel>
                </ScrollViewer>
            </TabItem>

            <!-- TAB 5: CONTROLS -->
            <TabItem Header="Keyboard &amp; Mouse">
                <ScrollViewer VerticalScrollBarVisibility="Auto" Padding="10">
                    <GroupBox Header="Controller-less PC Keyboard &amp; Mouse Controls">
                        <StackPanel>
                            <WrapPanel>
                                <CheckBox Name="ChkKbmGta" Content="Enable GTA-Style Keyboard &amp; Mouse (VICTORY_KBM_GTA=1)"/>
                                <CheckBox Name="ChkMouseAutoLock" Content="Click Window to Auto-Lock Mouse (Esc/P/F2/` unlocks)"/>
                                <CheckBox Name="ChkInputLatch" Content="Low-FPS Tap Latching (VICTORY_INPUT_LATCH=1)"/>
                                <CheckBox Name="ChkInvertY" Content="Invert Mouse Y"/>
                                <CheckBox Name="ChkUseKbmIcons" Content="Use PC Key Prompt Icons (VICTORY_REPLACE_STREAMS)"/>
                            </WrapPanel>
                            <StackPanel Orientation="Horizontal" Margin="0,8,0,10">
                                <TextBlock Text="Mouse Sensitivity:" VerticalAlignment="Center" Margin="0,0,8,0"/>
                                <TextBox Name="TxtMouseSens" Width="70"/>
                            </StackPanel>
                            <TextBlock Foreground="#CBD5E1" TextWrapping="Wrap" FontFamily="Consolas" FontSize="12"
                                       Text="Controls: WASD = Move | Shift = Sprint | Space = Jump | F = Enter/Exit Vehicle | R = Reload/Melee | Tab = Weapon Wheel | Q = Cover/Handbrake | Ctrl = Crouch | C = Look Behind | E = Interact | M = Phone | Z = Character Wheel | LMB = Shoot/Gas | RMB = Aim/Brake | Enter = Confirm | Backspace = Back | F11 / Alt+Enter = Toggle Fullscreen"/>
                        </StackPanel>
                    </GroupBox>
                </ScrollViewer>
            </TabItem>
        </TabControl>

        <DockPanel Grid.Row="2" Margin="0,12,0,0">
            <Button DockPanel.Dock="Left" Name="BtnSave" Content="Save Settings" Margin="0,0,8,0"/>
            <Button DockPanel.Dock="Right" Name="BtnStop" Content="Stop Game" Width="110" Background="#991B1B" Margin="8,0,0,0"/>
            <Button DockPanel.Dock="Right" Name="BtnLaunch" Content="LAUNCH GAME" Width="190" Height="38" FontSize="14" FontWeight="Bold" Background="#16A34A"/>
        </DockPanel>
    </Grid>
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
$script:GameProc = $null

function Set-Combo($cmb, $val) {
    foreach ($item in $cmb.Items) {
        if ($item.Content -eq "$val") { $cmb.SelectedItem = $item; return }
    }
    if ($cmb.Items.Count -gt 0) { $cmb.SelectedIndex = 0 }
}

function Apply-ToUI($c) {
    $UI.TxtGameExe.Text = $c.GameExe
    $UI.TxtVictoryExe.Text = $c.VictoryExe
    $UI.TxtCacheDir.Text = $c.CacheDir
    $UI.TxtFfxDir.Text = $c.FidelityFxDir
    Set-Combo $UI.CmbConsole $c.Console
    Set-Combo $UI.CmbFsr1080p $c.Fsr1080p
    $UI.ChkFsrFg.IsChecked = [bool]$c.FsrFrameGen
    $UI.ChkFgHudless.IsChecked = [bool]$c.FrameGenHudless
    $UI.ChkBorderless.IsChecked = [bool]$c.Borderless
    $UI.TxtFpsCap.Text = $c.FpsCap
    $UI.ChkBvh.IsChecked = [bool]$c.BvhBuilder
    $UI.ChkBvhNoHit.IsChecked = [bool]$c.BvhNoHit
    $UI.TxtAmbient.Text = $c.Ambient
    $UI.ChkAmbOnce.IsChecked = [bool]$c.AmbientOnce
    $UI.TxtAmbientAir.Text = $c.AmbientAir
    $UI.TxtAmbientAlpha.Text = $c.AmbientAlpha
    $UI.ChkAmbSpec.IsChecked = [bool]$c.AmbientSpecular
    $UI.ChkAmbSpecBound.IsChecked = [bool]$c.AmbientSpecularBound
    $UI.ChkRdna4Fix.IsChecked = [bool]$c.Rdna4Fix
    Set-Combo $UI.CmbShadows $c.LowShadows
    $UI.ChkLowVol.IsChecked = [bool]$c.LowVolumetric
    $UI.TxtLodScale.Text = $c.LodScale
    $UI.TxtSmallCull.Text = $c.SmallCull
    $UI.TxtVehLod.Text = $c.VehicleLodBias
    $UI.ChkTexPool.IsChecked = [bool]$c.TexturePool
    $UI.TxtRtRoom.Text = $c.CardRoomTargetsMb
    $UI.TxtCardBuf.Text = $c.CardBuffersMb
    $UI.TxtTexBudget.Text = $c.TextureBudgetMb
    $UI.TxtUploadPool.Text = $c.UploadPoolMb
    $UI.ChkLevelsOnDemand.IsChecked = [bool]$c.LevelsOnDemand
    $UI.ChkPcTexCache.IsChecked = [bool]$c.PcTexCache
    $UI.ChkLockless.IsChecked = [bool]$c.RefreshLockless
    $UI.ChkApuAsync.IsChecked = [bool]$c.ApuAsync
    $UI.TxtWideThreads.Text = $c.WideThreads
    $UI.TxtLandThreads.Text = $c.LandThreads
    $UI.ChkThin.IsChecked = [bool]$c.Thin
    $UI.ChkCardAwake.IsChecked = [bool]$c.CardAwake
    $UI.ChkPortConst.IsChecked = [bool]$c.PortConstants
    $UI.ChkPortDesc.IsChecked = [bool]$c.PortDescriptors
    $UI.TxtDescEvery.Text = $c.PortDescriptorsEvery
    $UI.TxtDescCheck.Text = $c.PortDescriptorsCheck
    $UI.ChkPortCbv.IsChecked = [bool]$c.PortCbv
    $UI.ChkPortGuard.IsChecked = [bool]$c.PortGuard
    $UI.ChkPortJournal.IsChecked = [bool]$c.PortJournal
    $UI.ChkKbmGta.IsChecked = [bool]$c.KbmGta
    $UI.ChkMouseAutoLock.IsChecked = [bool]$c.MouseAutoLock
    $UI.ChkInputLatch.IsChecked = [bool]$c.InputLatch
    $UI.TxtMouseSens.Text = $c.MouseSens
    $UI.ChkInvertY.IsChecked = [bool]$c.MouseInvertY
    $UI.ChkUseKbmIcons.IsChecked = [bool]$c.UseKbmIcons
    Set-Combo $UI.CmbLogLevel $c.LogLevel
}

function Read-FromUI {
    [ordered]@{
        GameExe              = $UI.TxtGameExe.Text.Trim()
        VictoryExe           = $UI.TxtVictoryExe.Text.Trim()
        CacheDir             = $UI.TxtCacheDir.Text.Trim()
        FidelityFxDir        = $UI.TxtFfxDir.Text.Trim()
        Console              = $UI.CmbConsole.SelectedItem.Content
        Fsr1080p             = $UI.CmbFsr1080p.SelectedItem.Content
        FsrFrameGen          = [bool]$UI.ChkFsrFg.IsChecked
        FrameGenHudless      = [bool]$UI.ChkFgHudless.IsChecked
        Borderless           = [bool]$UI.ChkBorderless.IsChecked
        FpsCap               = $UI.TxtFpsCap.Text.Trim()
        BvhBuilder           = [bool]$UI.ChkBvh.IsChecked
        BvhNoHit             = [bool]$UI.ChkBvhNoHit.IsChecked
        Ambient              = $UI.TxtAmbient.Text.Trim()
        AmbientOnce          = [bool]$UI.ChkAmbOnce.IsChecked
        AmbientAir           = $UI.TxtAmbientAir.Text.Trim()
        AmbientAlpha         = $UI.TxtAmbientAlpha.Text.Trim()
        AmbientSpecular      = [bool]$UI.ChkAmbSpec.IsChecked
        AmbientSpecularBound = [bool]$UI.ChkAmbSpecBound.IsChecked
        Rdna4Fix             = [bool]$UI.ChkRdna4Fix.IsChecked
        LowShadows           = $UI.CmbShadows.SelectedItem.Content
        LowVolumetric        = [bool]$UI.ChkLowVol.IsChecked
        LodScale             = $UI.TxtLodScale.Text.Trim()
        SmallCull            = $UI.TxtSmallCull.Text.Trim()
        VehicleLodBias       = $UI.TxtVehLod.Text.Trim()
        TexturePool          = [bool]$UI.ChkTexPool.IsChecked
        CardRoomTargetsMb    = $UI.TxtRtRoom.Text.Trim()
        CardBuffersMb        = $UI.TxtCardBuf.Text.Trim()
        TextureBudgetMb      = $UI.TxtTexBudget.Text.Trim()
        UploadPoolMb         = $UI.TxtUploadPool.Text.Trim()
        LevelsOnDemand       = [bool]$UI.ChkLevelsOnDemand.IsChecked
        PcTexCache           = [bool]$UI.ChkPcTexCache.IsChecked
        RefreshLockless      = [bool]$UI.ChkLockless.IsChecked
        ApuAsync             = [bool]$UI.ChkApuAsync.IsChecked
        WideThreads          = $UI.TxtWideThreads.Text.Trim()
        LandThreads          = $UI.TxtLandThreads.Text.Trim()
        Thin                 = [bool]$UI.ChkThin.IsChecked
        CardAwake            = [bool]$UI.ChkCardAwake.IsChecked
        PortConstants        = [bool]$UI.ChkPortConst.IsChecked
        PortDescriptors      = [bool]$UI.ChkPortDesc.IsChecked
        PortDescriptorsEvery = $UI.TxtDescEvery.Text.Trim()
        PortDescriptorsCheck = $UI.TxtDescCheck.Text.Trim()
        PortCbv              = [bool]$UI.ChkPortCbv.IsChecked
        PortGuard            = [bool]$UI.ChkPortGuard.IsChecked
        PortJournal          = [bool]$UI.ChkPortJournal.IsChecked
        KbmGta               = [bool]$UI.ChkKbmGta.IsChecked
        MouseAutoLock        = [bool]$UI.ChkMouseAutoLock.IsChecked
        InputLatch           = [bool]$UI.ChkInputLatch.IsChecked
        MouseSens            = $UI.TxtMouseSens.Text.Trim()
        MouseInvertY         = [bool]$UI.ChkInvertY.IsChecked
        UseKbmIcons          = [bool]$UI.ChkUseKbmIcons.IsChecked
        LogLevel             = $UI.CmbLogLevel.SelectedItem.Content
    }
}

function Log-Status($msg) {
    $ts = (Get-Date).ToString("HH:mm:ss")
    $UI.TxtStatus.AppendText("[$ts] $msg`r`n")
    $UI.TxtStatus.ScrollToEnd()
}

function Refresh-Readiness {
    $c = Read-FromUI
    $vOk = if ($c.VictoryExe -and (Test-Path $c.VictoryExe)) { "OK" } else { "MISSING (Click 'Build victory.exe')" }
    $gOk = if ($c.GameExe -and (Test-Path $c.GameExe)) { "OK" } else { "NOT SET (Click 'Browse...')" }
    $fOk = if (Test-Path (Join-Path $c.FidelityFxDir "amd_fidelityfx_framegeneration_dx12.dll")) { "OK" } else { "OPTIONAL (Click 'Get DLLs')" }
    $iOk = if (Test-Path $DefaultIcons) { "OK" } else { "OPTIONAL (Click 'Generate PC KBM Key Icons')" }
    Log-Status "Readiness -> victory.exe: $vOk | Title: $gOk | FidelityFX: $fOk | KBM Icons: $iOk"
}

$UI.BtnBrowseGame.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Filter = "Xbox Series Executable (*.exe)|*.exe|All Files (*.*)|*.*"
    if ($dlg.ShowDialog() -eq "OK") { $UI.TxtGameExe.Text = $dlg.FileName; Refresh-Readiness }
})

$UI.BtnBrowseVictory.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Filter = "victory.exe (victory.exe)|victory.exe|Executables (*.exe)|*.exe"
    if ($dlg.ShowDialog() -eq "OK") { $UI.TxtVictoryExe.Text = $dlg.FileName; Refresh-Readiness }
})

$UI.BtnOpenCache.Add_Click({
    New-Item -ItemType Directory -Force -Path $UI.TxtCacheDir.Text | Out-Null
    Start-Process explorer.exe $UI.TxtCacheDir.Text
})

$UI.BtnGetFfx.Add_Click({
    $scriptPath = Join-Path $RepoRoot "scripts\get-amd-fidelityfx.ps1"
    Log-Status "Downloading official AMD FidelityFX SDK DX12 DLLs..."
    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -NoExit -File `"$scriptPath`" -OutDir `"$($UI.TxtFfxDir.Text)`""
})

$UI.BtnBuild.Add_Click({
    Log-Status "Starting Release build: cargo build --release -p victory --locked ..."
    Start-Process powershell.exe -ArgumentList "-NoProfile -NoExit -Command `"Set-Location '$RepoRoot'; cargo build --release -p victory --locked`""
})

$UI.BtnMakeIcons.Add_Click({
    $g = $UI.TxtGameExe.Text.Trim()
    if (-not $g -or -not (Test-Path $g)) {
        [System.Windows.MessageBox]::Show("Select your title executable first so we can locate data.rpf beside it.", "Bygone Launcher") | Out-Null
        return
    }
    $rpf = Join-Path (Split-Path $g) "data.rpf"
    $py = Join-Path $RepoRoot "scripts\make-kbm-icons.py"
    $font = if (Test-Path "C:\Windows\Fonts\bahnschrift.ttf") { "C:\Windows\Fonts\bahnschrift.ttf" } else { "C:\Windows\Fonts\arialbd.ttf" }
    Log-Status "Generating PC KBM key icons -> $DefaultIcons ..."
    Start-Process powershell.exe -ArgumentList "-NoProfile -NoExit -Command `"python -I '$py' '$rpf' '$DefaultIcons' --font '$font'`""
})

$UI.BtnBackupSaves.Add_Click({
    $dataDir = Join-Path $ConfigDir "data"
    if (-not (Test-Path $dataDir)) { Log-Status "No save folder found at $dataDir"; return }
    $zip = Join-Path $ConfigDir ("saves-backup-" + (Get-Date).ToString("yyyyMMdd-HHmmss") + ".zip")
    Compress-Archive -Path "$dataDir\*" -DestinationPath $zip -Force
    Log-Status "Saves backed up to: $zip"
})

$UI.BtnOpenLog.Add_Click({
    $log = Join-Path $ConfigDir "bygone_launcher_run.log"
    if (Test-Path $log) { Start-Process notepad.exe $log } else { Log-Status "No run log yet." }
})

$UI.BtnPresetPerf.Add_Click({
    $c = Read-FromUI
    $c.Fsr1080p = "performance"; $c.BvhBuilder = $false; $c.BvhNoHit = $true; $c.Ambient = "1.0"
    $c.LowShadows = "1024"; $c.LowVolumetric = $true; $c.LodScale = "0.25"; $c.SmallCull = "3.5"; $c.VehicleLodBias = "1.5"
    $c.LevelsOnDemand = $false; $c.CardBuffersMb = "3072"; $c.TexturePool = $false; $c.CardAwake = $false
    Apply-ToUI $c; Log-Status "Applied preset: Performance (RT Off, 16 GB RAM)"
})

$UI.BtnPresetBal.Add_Click({
    $c = Read-FromUI
    $c.Fsr1080p = "quality"; $c.BvhBuilder = $false; $c.BvhNoHit = $true; $c.Ambient = "1.0"
    $c.LowShadows = "1280"; $c.LowVolumetric = $true; $c.LodScale = "0.35"; $c.SmallCull = "2.5"; $c.VehicleLodBias = "1.0"
    $c.LevelsOnDemand = $false; $c.CardBuffersMb = "3072"; $c.TexturePool = $false; $c.CardAwake = $false
    Apply-ToUI $c; Log-Status "Applied preset: Balanced (FSR Quality + 2x FG)"
})

$UI.BtnPresetRtx.Add_Click({
    $c = Read-FromUI
    $c.Fsr1080p = "performance"; $c.BvhBuilder = $true; $c.BvhNoHit = $false; $c.Ambient = "0.8"
    $c.LowShadows = "1024"; $c.LowVolumetric = $true; $c.LodScale = "0.25"; $c.SmallCull = "3.5"; $c.VehicleLodBias = "1.5"
    $c.LevelsOnDemand = $false; $c.CardBuffersMb = "3072"; $c.TexturePool = $false; $c.CardAwake = $false
    Apply-ToUI $c; Log-Status "Applied preset: Full RTX (BVH On)"
})

$UI.BtnSave.Add_Click({
    $script:Cfg = Read-FromUI
    Save-Config $script:Cfg
    Log-Status "Saved settings to $ConfigPath"
})

$UI.BtnStop.Add_Click({
    Get-Process -Name victory -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Log-Status "Stopped any running victory.exe process."
})

$UI.BtnLaunch.Add_Click({
    $c = Read-FromUI
    Save-Config $c
    if (-not $c.VictoryExe -or -not (Test-Path $c.VictoryExe)) {
        [System.Windows.MessageBox]::Show("victory.exe not found. Click 'Build victory.exe (Cargo Release)' first.", "Bygone Launcher") | Out-Null
        return
    }
    if (-not $c.GameExe -or -not (Test-Path $c.GameExe)) {
        [System.Windows.MessageBox]::Show("Please select your title executable first.", "Bygone Launcher") | Out-Null
        return
    }
    $b = { param($v) if ($v) { "1" } else { "0" } }
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $c.VictoryExe
    $psi.Arguments = "run `"$($c.GameExe)`" --console $($c.Console) --execute"
    $psi.WorkingDirectory = Split-Path $c.VictoryExe
    $psi.UseShellExecute = $false
    $psi.RedirectStandardError = $true

    $envMap = @{
        VICTORY_CACHE_DIR                  = $c.CacheDir
        VICTORY_FIDELITYFX_DIR             = $c.FidelityFxDir
        VICTORY_FSR_1080P                  = $c.Fsr1080p
        VICTORY_FSR_FRAMEGEN               = (& $b $c.FsrFrameGen)
        VICTORY_FRAMEGEN_HUDLESS           = (& $b $c.FrameGenHudless)
        VICTORY_BORDERLESS                 = (& $b $c.Borderless)
        VICTORY_FPS_CAP                    = $c.FpsCap
        VICTORY_BVH_BUILDER                = (& $b $c.BvhBuilder)
        VICTORY_BVH_NO_HIT                 = (& $b $c.BvhNoHit)
        VICTORY_AMBIENT                    = $c.Ambient
        VICTORY_AMBIENT_ONCE               = (& $b $c.AmbientOnce)
        VICTORY_AMBIENT_AIR                = $c.AmbientAir
        VICTORY_AMBIENT_ALPHA              = $c.AmbientAlpha
        VICTORY_AMBIENT_SPECULAR           = (& $b $c.AmbientSpecular)
        VICTORY_AMBIENT_SPECULAR_BOUND     = (& $b $c.AmbientSpecularBound)
        VICTORY_RDNA4_FIX                  = (& $b $c.Rdna4Fix)
        VICTORY_LOW_SHADOWS                = $c.LowShadows
        VICTORY_LOW_VOLUMETRIC             = (& $b $c.LowVolumetric)
        VICTORY_LOD_SCALE                  = $c.LodScale
        VICTORY_SMALL_CULL                 = $c.SmallCull
        VICTORY_VEHICLE_LOD_BIAS           = $c.VehicleLodBias
        VICTORY_TEXTURE_POOL               = (& $b $c.TexturePool)
        VICTORY_CARD_ROOM_FOR_TARGETS_MB   = $c.CardRoomTargetsMb
        VICTORY_CARD_BUFFERS_MB            = $c.CardBuffersMb
        VICTORY_TEXTURE_BUDGET_MB          = $c.TextureBudgetMb
        VICTORY_UPLOAD_POOL_MB             = $c.UploadPoolMb
        VICTORY_INPLACE                    = "0"
        VICTORY_LEVELS_ON_DEMAND           = (& $b $c.LevelsOnDemand)
        VICTORY_PC_TEX_CACHE               = (& $b $c.PcTexCache)
        VICTORY_REFRESH_LOCKLESS           = (& $b $c.RefreshLockless)
        VICTORY_APU_ASYNC                  = (& $b $c.ApuAsync)
        VICTORY_WIDE_THREADS               = $c.WideThreads
        VICTORY_LAND_THREADS               = $c.LandThreads
        VICTORY_THIN                       = (& $b $c.Thin)
        VICTORY_CARD_AWAKE                 = (& $b $c.CardAwake)
        VICTORY_PORT_CONSTANTS             = (& $b $c.PortConstants)
        VICTORY_PORT_DESCRIPTORS           = (& $b $c.PortDescriptors)
        VICTORY_PORT_DESCRIPTORS_EVERY     = $c.PortDescriptorsEvery
        VICTORY_PORT_DESCRIPTORS_CHECK     = $c.PortDescriptorsCheck
        VICTORY_PORT_CBV                   = (& $b $c.PortCbv)
        VICTORY_PORT_GUARD                 = (& $b $c.PortGuard)
        VICTORY_PORT_JOURNAL               = (& $b $c.PortJournal)
        VICTORY_KBM_GTA                    = (& $b $c.KbmGta)
        VICTORY_MOUSE_AUTOLOCK             = (& $b $c.MouseAutoLock)
        VICTORY_INPUT_LATCH                = (& $b $c.InputLatch)
        VICTORY_MOUSE_SENS                 = $c.MouseSens
        VICTORY_MOUSE_INVERT_Y             = (& $b $c.MouseInvertY)
        VICTORY_LOG                        = $c.LogLevel
        VICTORY_SMART_BARRIERS             = "0"
        VICTORY_WINDOWS_BAR_MB             = "1024"
        VICTORY_ASYNC_SUBMIT               = "1"
        VICTORY_RELAY                      = "2"
        VICTORY_WIDE_BACK                  = "1"
        VICTORY_JOIN_COPIES                = "1"
        VICTORY_RELAY_COPY                 = "1"
        VICTORY_LIBRARY_LOCK               = "store"
        VICTORY_PIPELINE_LOWEST            = "0"
        VICTORY_PIPELINE_WAIT_MS           = "50"
    }
    if ($c.UseKbmIcons -and (Test-Path $DefaultIcons)) {
        $envMap["VICTORY_REPLACE_STREAMS"] = "data.rpf@293433344=$DefaultIcons"
    }
    foreach ($kv in $envMap.GetEnumerator()) { $psi.EnvironmentVariables[$kv.Key] = $kv.Value }

    $logPath = Join-Path $ConfigDir "bygone_launcher_run.log"
    Log-Status "Launching ($($c.Console), FSR=$($c.Fsr1080p), FG=$($c.FsrFrameGen), RT=$($c.BvhBuilder))..."
    $proc = [System.Diagnostics.Process]::Start($psi)
    $script:GameProc = $proc
    $null = [System.Threading.Tasks.Task]::Run([Action]{
        $err = $proc.StandardError.ReadToEnd()
        Set-Content -Path $logPath -Value $err -Encoding UTF8
    })
    Log-Status "Started PID=$($proc.Id). Log: $logPath"
})

Apply-ToUI $script:Cfg
Refresh-Readiness
$Window.ShowDialog() | Out-Null
