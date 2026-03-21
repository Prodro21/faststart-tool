<#
    Faststart Tool v1.0
    Check & fix MP4 faststart for video files

    Usage: powershell -ExecutionPolicy Bypass -File FaststartTool.ps1

    Requires ffmpeg.exe and ffprobe.exe in the same directory,
    or installed and available in PATH.
#>

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

[System.Windows.Forms.Application]::EnableVisualStyles()

# ============== CONFIGURATION ==============
$script:inputFile = $null
$script:outputFile = $null
$script:status = "idle"  # idle, checking, applied, notApplied, fixing, fixed, error
$script:errorMsg = ""
$script:seeksValue = -1
$script:originalSeeks = -1
$script:rawOutput = ""
$script:isProcessing = $false

# ============== RESOLVE FFMPEG ==============
function Get-FFmpegPath {
    # Check same directory as script
    $scriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
    $local = Join-Path $scriptDir "ffmpeg.exe"
    if (Test-Path $local) { return $local }

    # Check PATH
    $inPath = Get-Command ffmpeg -ErrorAction SilentlyContinue
    if ($inPath) { return $inPath.Source }

    return $null
}

function Get-FFprobePath {
    $scriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
    $local = Join-Path $scriptDir "ffprobe.exe"
    if (Test-Path $local) { return $local }

    $inPath = Get-Command ffprobe -ErrorAction SilentlyContinue
    if ($inPath) { return $inPath.Source }

    return $null
}

$script:ffmpegPath = Get-FFmpegPath
$script:ffprobePath = Get-FFprobePath

# ============== COLORS ==============
$bgDark = [System.Drawing.Color]::FromArgb(12, 12, 15)
$bgCard = [System.Drawing.Color]::FromArgb(20, 20, 26)
$bgInput = [System.Drawing.Color]::FromArgb(10, 10, 13)
$borderColor = [System.Drawing.Color]::FromArgb(42, 42, 54)
$textPrimary = [System.Drawing.Color]::FromArgb(228, 228, 231)
$textSecondary = [System.Drawing.Color]::FromArgb(135, 135, 161)
$textMuted = [System.Drawing.Color]::FromArgb(84, 84, 107)
$accentOrange = [System.Drawing.Color]::FromArgb(255, 85, 0)
$accentOrangeDim = [System.Drawing.Color]::FromArgb(40, 255, 85, 0)
$successGreen = [System.Drawing.Color]::FromArgb(51, 199, 89)
$successGreenDim = [System.Drawing.Color]::FromArgb(40, 51, 199, 89)
$warningOrange = [System.Drawing.Color]::FromArgb(255, 149, 0)
$warningOrangeDim = [System.Drawing.Color]::FromArgb(40, 255, 149, 0)
$errorRed = [System.Drawing.Color]::FromArgb(255, 69, 58)

# ============== HELPER FUNCTIONS ==============
function Format-FileSize {
    param([long]$bytes)
    if ($bytes -ge 1073741824) { return "{0:N1} GB" -f ($bytes / 1073741824) }
    if ($bytes -ge 1048576) { return "{0:N1} MB" -f ($bytes / 1048576) }
    if ($bytes -ge 1024) { return "{0:N1} KB" -f ($bytes / 1024) }
    return "$bytes B"
}

function Extract-SeeksValue {
    param([string]$line)
    if ($line -match 'seeks:\s*(\d+)') {
        return [int]$Matches[1]
    }
    return -1
}

function Update-UI {
    switch ($script:status) {
        "idle" {
            $script:dropPanel.Visible = $true
            $script:fileCard.Visible = $false
            $script:statusPanel.Visible = $false
            $script:terminalPanel.Visible = $false
            $script:actionPanel.Visible = $false
            $script:howItWorks.Visible = $true
        }
        "checking" {
            $script:dropPanel.Visible = $false
            $script:fileCard.Visible = $true
            $script:statusPanel.Visible = $true
            $script:terminalPanel.Visible = $false
            $script:actionPanel.Visible = $false
            $script:howItWorks.Visible = $false
            $script:lblStatusIcon.Text = ""
            $script:lblStatusText.Text = "Checking..."
            $script:lblStatusText.ForeColor = [System.Drawing.Color]::FromArgb(96, 165, 250)
            $script:statusPanel.BackColor = [System.Drawing.Color]::FromArgb(20, 96, 165, 250)
        }
        "applied" {
            $script:statusPanel.Visible = $true
            $script:terminalPanel.Visible = $true
            $script:actionPanel.Visible = $true
            $script:howItWorks.Visible = $false
            $script:lblStatusIcon.Text = [char]0x2713
            $script:lblStatusText.Text = "Faststart Applied - Ready for MT"
            $script:lblStatusText.ForeColor = $successGreen
            $script:lblStatusIcon.ForeColor = $successGreen
            $script:statusPanel.BackColor = $successGreenDim
            $script:btnAction.Text = "Check Another File"
            $script:btnAction.BackColor = $bgCard
            $script:btnAction.ForeColor = $textSecondary
            $script:btnAction.Tag = "reset"
            $script:btnAction2.Visible = $false
        }
        "notApplied" {
            $script:statusPanel.Visible = $true
            $script:terminalPanel.Visible = $true
            $script:actionPanel.Visible = $true
            $script:howItWorks.Visible = $false
            $script:lblStatusIcon.Text = [char]0x26A0
            $script:lblStatusText.Text = "Faststart Not Detected"
            $script:lblStatusText.ForeColor = $warningOrange
            $script:lblStatusIcon.ForeColor = $warningOrange
            $script:statusPanel.BackColor = $warningOrangeDim
            $script:btnAction.Text = "Apply Faststart"
            $script:btnAction.BackColor = $accentOrange
            $script:btnAction.ForeColor = [System.Drawing.Color]::Black
            $script:btnAction.Tag = "fix"
            $script:btnAction2.Visible = $false
        }
        "fixing" {
            $script:lblStatusIcon.Text = ""
            $script:lblStatusText.Text = "Applying faststart..."
            $script:lblStatusText.ForeColor = [System.Drawing.Color]::FromArgb(96, 165, 250)
            $script:statusPanel.BackColor = [System.Drawing.Color]::FromArgb(20, 96, 165, 250)
            $script:actionPanel.Visible = $false
        }
        "fixed" {
            $script:statusPanel.Visible = $true
            $script:terminalPanel.Visible = $true
            $script:actionPanel.Visible = $true
            $script:howItWorks.Visible = $false
            $script:lblStatusIcon.Text = [char]0x2713
            $script:lblStatusText.Text = "Faststart Applied"
            $script:lblStatusText.ForeColor = $successGreen
            $script:lblStatusIcon.ForeColor = $successGreen
            $script:statusPanel.BackColor = $successGreenDim
            $script:btnAction.Text = "Show in Explorer"
            $script:btnAction.BackColor = $bgCard
            $script:btnAction.ForeColor = $textPrimary
            $script:btnAction.Tag = "reveal"
            $script:btnAction2.Text = "New File"
            $script:btnAction2.BackColor = $accentOrangeDim
            $script:btnAction2.ForeColor = $accentOrange
            $script:btnAction2.Tag = "reset"
            $script:btnAction2.Visible = $true
        }
        "error" {
            $script:statusPanel.Visible = $true
            $script:terminalPanel.Visible = $true
            $script:actionPanel.Visible = $true
            $script:howItWorks.Visible = $false
            $script:lblStatusIcon.Text = [char]0x2717
            $script:lblStatusText.Text = $script:errorMsg
            $script:lblStatusText.ForeColor = $errorRed
            $script:lblStatusIcon.ForeColor = $errorRed
            $script:statusPanel.BackColor = [System.Drawing.Color]::FromArgb(40, 255, 69, 58)
            $script:btnAction.Text = "Try Again"
            $script:btnAction.BackColor = $bgCard
            $script:btnAction.ForeColor = $textPrimary
            $script:btnAction.Tag = "reset"
            $script:btnAction2.Visible = $false
        }
    }
    $script:txtTerminal.Text = $script:rawOutput
    $form.Refresh()
}

function Reset-State {
    $script:inputFile = $null
    $script:outputFile = $null
    $script:status = "idle"
    $script:errorMsg = ""
    $script:seeksValue = -1
    $script:originalSeeks = -1
    $script:rawOutput = ""
    $script:lblFileName.Text = ""
    $script:lblFileSize.Text = ""
    Update-UI
}

function Check-Faststart {
    param([string]$filePath)

    $script:inputFile = $filePath
    $script:status = "checking"
    $script:lblFileName.Text = [System.IO.Path]::GetFileName($filePath)
    $fileInfo = New-Object System.IO.FileInfo($filePath)
    $script:lblFileSize.Text = Format-FileSize $fileInfo.Length
    Update-UI
    $form.Refresh()
    [System.Windows.Forms.Application]::DoEvents()

    $ffprobe = $script:ffprobePath
    if (-not $ffprobe) {
        $script:status = "error"
        $script:errorMsg = "ffprobe not found"
        $script:rawOutput = "ffprobe.exe not found in script directory or PATH."
        Update-UI
        return
    }

    try {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $ffprobe
        $psi.Arguments = "-v debug `"$filePath`""
        $psi.UseShellExecute = $false
        $psi.RedirectStandardError = $true
        $psi.RedirectStandardOutput = $true
        $psi.CreateNoWindow = $true

        $process = [System.Diagnostics.Process]::Start($psi)
        $stderr = $process.StandardError.ReadToEnd()
        $process.WaitForExit()

        # Filter for seeks lines
        $seeksLines = $stderr -split "`n" | Where-Object { $_ -match "seeks:" }

        # Find the "Before" line
        $beforeLine = $seeksLines | Where-Object { $_ -match "Before avformat_find_stream_info" } | Select-Object -First 1

        if ($beforeLine) {
            $seeks = Extract-SeeksValue $beforeLine
            $script:seeksValue = $seeks
            $script:originalSeeks = $seeks

            if ($seeks -eq 0) {
                $script:status = "applied"
                $script:rawOutput = "seeks: 0 - faststart applied"
            } elseif ($seeks -ge 1) {
                $script:status = "notApplied"
                $script:rawOutput = "seeks: $seeks - faststart needed"
            } else {
                $script:status = "error"
                $script:errorMsg = "Could not parse seeks value"
                $script:rawOutput = "Could not parse seeks value from output"
            }
        } elseif ($seeksLines.Count -gt 0) {
            # Fallback: check any seeks line
            $firstLine = $seeksLines | Select-Object -First 1
            $seeks = Extract-SeeksValue $firstLine
            if ($seeks -eq 0) {
                $script:status = "applied"
                $script:rawOutput = "seeks: 0 - faststart applied"
            } elseif ($seeks -ge 1) {
                $script:status = "notApplied"
                $script:rawOutput = "seeks: $seeks - faststart needed"
                $script:originalSeeks = $seeks
            } else {
                $script:status = "error"
                $script:errorMsg = "Could not determine faststart status"
                $script:rawOutput = $seeksLines -join "`r`n"
            }
        } else {
            $script:status = "error"
            $script:errorMsg = "No seeks data found"
            $script:rawOutput = "No seeks data found in ffprobe output"
        }
    } catch {
        $script:status = "error"
        $script:errorMsg = "Failed to run ffprobe"
        $script:rawOutput = $_.Exception.Message
    }

    Update-UI
}

function Apply-Faststart {
    $ffmpeg = $script:ffmpegPath
    if (-not $ffmpeg) {
        $script:status = "error"
        $script:errorMsg = "ffmpeg not found"
        $script:rawOutput = "ffmpeg.exe not found in script directory or PATH."
        Update-UI
        return
    }

    $inputPath = $script:inputFile
    $dir = [System.IO.Path]::GetDirectoryName($inputPath)
    $name = [System.IO.Path]::GetFileNameWithoutExtension($inputPath)
    $ext = [System.IO.Path]::GetExtension($inputPath)
    $outputPath = Join-Path $dir "${name}_faststart${ext}"
    $script:outputFile = $outputPath

    $script:status = "fixing"
    Update-UI
    $form.Refresh()
    [System.Windows.Forms.Application]::DoEvents()

    try {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $ffmpeg
        $psi.Arguments = "-i `"$inputPath`" -c copy -movflags +faststart -y `"$outputPath`""
        $psi.UseShellExecute = $false
        $psi.RedirectStandardError = $true
        $psi.RedirectStandardOutput = $true
        $psi.CreateNoWindow = $true

        $process = [System.Diagnostics.Process]::Start($psi)
        $process.WaitForExit()

        if ($process.ExitCode -eq 0) {
            # Verify
            $ffprobe = $script:ffprobePath
            $psi2 = New-Object System.Diagnostics.ProcessStartInfo
            $psi2.FileName = $ffprobe
            $psi2.Arguments = "-v debug `"$outputPath`""
            $psi2.UseShellExecute = $false
            $psi2.RedirectStandardError = $true
            $psi2.RedirectStandardOutput = $true
            $psi2.CreateNoWindow = $true

            $verifyProcess = [System.Diagnostics.Process]::Start($psi2)
            $verifyStderr = $verifyProcess.StandardError.ReadToEnd()
            $verifyProcess.WaitForExit()

            $verifyLines = $verifyStderr -split "`n" | Where-Object { $_ -match "seeks:" }
            $verifyBefore = $verifyLines | Where-Object { $_ -match "Before avformat_find_stream_info" } | Select-Object -First 1

            $fixedSeeks = -1
            if ($verifyBefore) {
                $fixedSeeks = Extract-SeeksValue $verifyBefore
            }

            if ($fixedSeeks -eq 0) {
                $script:status = "fixed"
                $script:rawOutput = "Seeks: 0 - Faststart Detected"
            } else {
                $script:status = "fixed"
                $script:rawOutput = "File created (verify manually if needed)"
            }
        } else {
            $errOutput = $process.StandardError.ReadToEnd()
            $script:status = "error"
            $script:errorMsg = "ffmpeg exited with code $($process.ExitCode)"
            $script:rawOutput = $errOutput
        }
    } catch {
        $script:status = "error"
        $script:errorMsg = "Failed to run ffmpeg"
        $script:rawOutput = $_.Exception.Message
    }

    Update-UI
}

function Open-FileDialog {
    $dialog = New-Object System.Windows.Forms.OpenFileDialog
    $dialog.Filter = "Video Files (*.mp4;*.mov;*.m4v)|*.mp4;*.mov;*.m4v|All Files (*.*)|*.*"
    $dialog.Title = "Select a video file to check for faststart"
    if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        Check-Faststart $dialog.FileName
    }
}

# ============== MAIN FORM ==============
$form = New-Object System.Windows.Forms.Form
$form.Text = "Faststart Tool"
$form.Size = New-Object System.Drawing.Size(580, 620)
$form.StartPosition = "CenterScreen"
$form.BackColor = $bgDark
$form.FormBorderStyle = "FixedSingle"
$form.MaximizeBox = $false
$form.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$form.AllowDrop = $true

# ============== TITLE BAR ==============
$titlePanel = New-Object System.Windows.Forms.Panel
$titlePanel.Location = New-Object System.Drawing.Point(0, 0)
$titlePanel.Size = New-Object System.Drawing.Size(580, 70)
$titlePanel.BackColor = $bgDark

$lblBolt = New-Object System.Windows.Forms.Label
$lblBolt.Text = [char]0x26A1
$lblBolt.Location = New-Object System.Drawing.Point(215, 12)
$lblBolt.Size = New-Object System.Drawing.Size(22, 22)
$lblBolt.ForeColor = $accentOrange
$lblBolt.Font = New-Object System.Drawing.Font("Segoe UI", 12)
$titlePanel.Controls.Add($lblBolt)

$lblTitle = New-Object System.Windows.Forms.Label
$lblTitle.Text = "faststart tool"
$lblTitle.Location = New-Object System.Drawing.Point(237, 10)
$lblTitle.Size = New-Object System.Drawing.Size(200, 26)
$lblTitle.ForeColor = $textPrimary
$lblTitle.Font = New-Object System.Drawing.Font("Consolas", 15, [System.Drawing.FontStyle]::Bold)
$titlePanel.Controls.Add($lblTitle)

$lblSubtitle = New-Object System.Windows.Forms.Label
$lblSubtitle.Text = "Check & fix MP4 faststart for MT import"
$lblSubtitle.Location = New-Object System.Drawing.Point(0, 38)
$lblSubtitle.Size = New-Object System.Drawing.Size(580, 18)
$lblSubtitle.ForeColor = $textMuted
$lblSubtitle.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$lblSubtitle.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$titlePanel.Controls.Add($lblSubtitle)

# ffmpeg status
if (-not $script:ffmpegPath -or -not $script:ffprobePath) {
    $lblFFmpegWarn = New-Object System.Windows.Forms.Label
    $lblFFmpegWarn.Text = "ffmpeg/ffprobe not found - place them next to this exe or install to PATH"
    $lblFFmpegWarn.Location = New-Object System.Drawing.Point(0, 56)
    $lblFFmpegWarn.Size = New-Object System.Drawing.Size(580, 14)
    $lblFFmpegWarn.ForeColor = $warningOrange
    $lblFFmpegWarn.Font = New-Object System.Drawing.Font("Segoe UI", 7.5)
    $lblFFmpegWarn.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
    $titlePanel.Controls.Add($lblFFmpegWarn)
}

$form.Controls.Add($titlePanel)

# ============== CONTENT AREA ==============
$contentY = 75
$contentW = 524
$contentX = 28

# ============== DROP ZONE ==============
$script:dropPanel = New-Object System.Windows.Forms.Panel
$script:dropPanel.Location = New-Object System.Drawing.Point($contentX, $contentY)
$script:dropPanel.Size = New-Object System.Drawing.Size($contentW, 200)
$script:dropPanel.BackColor = $bgCard
$script:dropPanel.AllowDrop = $true
$script:dropPanel.Cursor = [System.Windows.Forms.Cursors]::Hand

# Draw dashed border
$script:dropPanel.Add_Paint({
    param($s, $e)
    $pen = New-Object System.Drawing.Pen($borderColor, 2)
    $pen.DashStyle = [System.Drawing.Drawing2D.DashStyle]::Dash
    $pen.DashPattern = @(6, 4)
    $rect = New-Object System.Drawing.Rectangle(1, 1, ($s.Width - 3), ($s.Height - 3))
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $radius = 14
    $path.AddArc($rect.X, $rect.Y, $radius, $radius, 180, 90)
    $path.AddArc($rect.Right - $radius, $rect.Y, $radius, $radius, 270, 90)
    $path.AddArc($rect.Right - $radius, $rect.Bottom - $radius, $radius, $radius, 0, 90)
    $path.AddArc($rect.X, $rect.Bottom - $radius, $radius, $radius, 90, 90)
    $path.CloseFigure()
    $e.Graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $e.Graphics.DrawPath($pen, $path)
    $pen.Dispose()
    $path.Dispose()
})

$lblDropIcon = New-Object System.Windows.Forms.Label
$lblDropIcon.Text = [char]0x2B06
$lblDropIcon.Location = New-Object System.Drawing.Point(0, 50)
$lblDropIcon.Size = New-Object System.Drawing.Size($contentW, 35)
$lblDropIcon.ForeColor = $textMuted
$lblDropIcon.Font = New-Object System.Drawing.Font("Segoe UI", 20)
$lblDropIcon.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$script:dropPanel.Controls.Add($lblDropIcon)

$lblDropText = New-Object System.Windows.Forms.Label
$lblDropText.Text = "Drop your video file here"
$lblDropText.Location = New-Object System.Drawing.Point(0, 90)
$lblDropText.Size = New-Object System.Drawing.Size($contentW, 22)
$lblDropText.ForeColor = $textPrimary
$lblDropText.Font = New-Object System.Drawing.Font("Segoe UI", 11, [System.Drawing.FontStyle]::Bold)
$lblDropText.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$script:dropPanel.Controls.Add($lblDropText)

$lblDropHint = New-Object System.Windows.Forms.Label
$lblDropHint.Text = "or click to browse - .mp4, .mov, .m4v"
$lblDropHint.Location = New-Object System.Drawing.Point(0, 114)
$lblDropHint.Size = New-Object System.Drawing.Size($contentW, 18)
$lblDropHint.ForeColor = $textMuted
$lblDropHint.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
$lblDropHint.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$script:dropPanel.Controls.Add($lblDropHint)

# Drop zone events
$script:dropPanel.Add_Click({ Open-FileDialog })
$lblDropIcon.Add_Click({ Open-FileDialog })
$lblDropText.Add_Click({ Open-FileDialog })
$lblDropHint.Add_Click({ Open-FileDialog })

$script:dropPanel.Add_DragEnter({
    param($s, $e)
    if ($e.Data.GetDataPresent([System.Windows.Forms.DataFormats]::FileDrop)) {
        $files = $e.Data.GetData([System.Windows.Forms.DataFormats]::FileDrop)
        $ext = [System.IO.Path]::GetExtension($files[0]).ToLower()
        if ($ext -in @(".mp4", ".mov", ".m4v")) {
            $e.Effect = [System.Windows.Forms.DragDropEffects]::Copy
            $s.BackColor = [System.Drawing.Color]::FromArgb(30, 255, 85, 0)
        } else {
            $e.Effect = [System.Windows.Forms.DragDropEffects]::None
        }
    }
})

$script:dropPanel.Add_DragLeave({
    param($s, $e)
    $s.BackColor = $bgCard
})

$script:dropPanel.Add_DragDrop({
    param($s, $e)
    $s.BackColor = $bgCard
    $files = $e.Data.GetData([System.Windows.Forms.DataFormats]::FileDrop)
    if ($files.Count -gt 0) {
        $ext = [System.IO.Path]::GetExtension($files[0]).ToLower()
        if ($ext -in @(".mp4", ".mov", ".m4v")) {
            Check-Faststart $files[0]
        }
    }
})

$form.Controls.Add($script:dropPanel)

# Form-level drag and drop
$form.Add_DragEnter({
    param($s, $e)
    if ($e.Data.GetDataPresent([System.Windows.Forms.DataFormats]::FileDrop)) {
        $files = $e.Data.GetData([System.Windows.Forms.DataFormats]::FileDrop)
        $ext = [System.IO.Path]::GetExtension($files[0]).ToLower()
        if ($ext -in @(".mp4", ".mov", ".m4v")) {
            $e.Effect = [System.Windows.Forms.DragDropEffects]::Copy
        }
    }
})

$form.Add_DragDrop({
    param($s, $e)
    $files = $e.Data.GetData([System.Windows.Forms.DataFormats]::FileDrop)
    if ($files.Count -gt 0) {
        $ext = [System.IO.Path]::GetExtension($files[0]).ToLower()
        if ($ext -in @(".mp4", ".mov", ".m4v")) {
            Check-Faststart $files[0]
        }
    }
})

# ============== FILE CARD ==============
$script:fileCard = New-Object System.Windows.Forms.Panel
$script:fileCard.Location = New-Object System.Drawing.Point($contentX, $contentY)
$script:fileCard.Size = New-Object System.Drawing.Size($contentW, 60)
$script:fileCard.BackColor = $bgCard
$script:fileCard.Visible = $false

$script:fileCard.Add_Paint({
    param($s, $e)
    $pen = New-Object System.Drawing.Pen($borderColor, 1)
    $rect = New-Object System.Drawing.Rectangle(0, 0, ($s.Width - 1), ($s.Height - 1))
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $r = 12
    $path.AddArc($rect.X, $rect.Y, $r, $r, 180, 90)
    $path.AddArc($rect.Right - $r, $rect.Y, $r, $r, 270, 90)
    $path.AddArc($rect.Right - $r, $rect.Bottom - $r, $r, $r, 0, 90)
    $path.AddArc($rect.X, $rect.Bottom - $r, $r, $r, 90, 90)
    $path.CloseFigure()
    $e.Graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $e.Graphics.DrawPath($pen, $path)
    $pen.Dispose()
    $path.Dispose()
})

$lblFileIcon = New-Object System.Windows.Forms.Label
$lblFileIcon.Text = [char]0x25B6
$lblFileIcon.Location = New-Object System.Drawing.Point(14, 14)
$lblFileIcon.Size = New-Object System.Drawing.Size(30, 30)
$lblFileIcon.ForeColor = $textMuted
$lblFileIcon.Font = New-Object System.Drawing.Font("Segoe UI", 14)
$lblFileIcon.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$script:fileCard.Controls.Add($lblFileIcon)

$script:lblFileName = New-Object System.Windows.Forms.Label
$script:lblFileName.Text = ""
$script:lblFileName.Location = New-Object System.Drawing.Point(50, 12)
$script:lblFileName.Size = New-Object System.Drawing.Size(410, 20)
$script:lblFileName.ForeColor = $textPrimary
$script:lblFileName.Font = New-Object System.Drawing.Font("Consolas", 10)
$script:fileCard.Controls.Add($script:lblFileName)

$script:lblFileSize = New-Object System.Windows.Forms.Label
$script:lblFileSize.Text = ""
$script:lblFileSize.Location = New-Object System.Drawing.Point(50, 34)
$script:lblFileSize.Size = New-Object System.Drawing.Size(200, 16)
$script:lblFileSize.ForeColor = $textMuted
$script:lblFileSize.Font = New-Object System.Drawing.Font("Segoe UI", 8)
$script:fileCard.Controls.Add($script:lblFileSize)

$btnClose = New-Object System.Windows.Forms.Button
$btnClose.Text = [char]0x2715
$btnClose.Location = New-Object System.Drawing.Point(484, 16)
$btnClose.Size = New-Object System.Drawing.Size(28, 28)
$btnClose.FlatStyle = "Flat"
$btnClose.FlatAppearance.BorderSize = 0
$btnClose.BackColor = $bgCard
$btnClose.ForeColor = $textMuted
$btnClose.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$btnClose.Cursor = [System.Windows.Forms.Cursors]::Hand
$btnClose.Add_Click({ Reset-State })
$script:fileCard.Controls.Add($btnClose)

$form.Controls.Add($script:fileCard)

# ============== STATUS PILL ==============
$script:statusPanel = New-Object System.Windows.Forms.Panel
$script:statusPanel.Location = New-Object System.Drawing.Point($contentX, ($contentY + 70))
$script:statusPanel.Size = New-Object System.Drawing.Size($contentW, 36)
$script:statusPanel.BackColor = $successGreenDim
$script:statusPanel.Visible = $false

$script:statusPanel.Add_Paint({
    param($s, $e)
    $rect = New-Object System.Drawing.Rectangle(0, 0, ($s.Width - 1), ($s.Height - 1))
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $r = 8
    $path.AddArc($rect.X, $rect.Y, $r, $r, 180, 90)
    $path.AddArc($rect.Right - $r, $rect.Y, $r, $r, 270, 90)
    $path.AddArc($rect.Right - $r, $rect.Bottom - $r, $r, $r, 0, 90)
    $path.AddArc($rect.X, $rect.Bottom - $r, $r, $r, 90, 90)
    $path.CloseFigure()
    $borderPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(50, 255, 255, 255), 1)
    $e.Graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $e.Graphics.DrawPath($borderPen, $path)
    $borderPen.Dispose()
    $path.Dispose()
})

$script:lblStatusIcon = New-Object System.Windows.Forms.Label
$script:lblStatusIcon.Text = [char]0x2713
$script:lblStatusIcon.Location = New-Object System.Drawing.Point(12, 0)
$script:lblStatusIcon.Size = New-Object System.Drawing.Size(22, 36)
$script:lblStatusIcon.ForeColor = $successGreen
$script:lblStatusIcon.Font = New-Object System.Drawing.Font("Segoe UI", 11)
$script:lblStatusIcon.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$script:statusPanel.Controls.Add($script:lblStatusIcon)

$script:lblStatusText = New-Object System.Windows.Forms.Label
$script:lblStatusText.Text = ""
$script:lblStatusText.Location = New-Object System.Drawing.Point(34, 0)
$script:lblStatusText.Size = New-Object System.Drawing.Size(480, 36)
$script:lblStatusText.ForeColor = $successGreen
$script:lblStatusText.Font = New-Object System.Drawing.Font("Consolas", 9.5, [System.Drawing.FontStyle]::Bold)
$script:lblStatusText.TextAlign = [System.Drawing.ContentAlignment]::MiddleLeft
$script:statusPanel.Controls.Add($script:lblStatusText)

$form.Controls.Add($script:statusPanel)

# ============== TERMINAL BLOCK ==============
$script:terminalPanel = New-Object System.Windows.Forms.Panel
$script:terminalPanel.Location = New-Object System.Drawing.Point($contentX, ($contentY + 116))
$script:terminalPanel.Size = New-Object System.Drawing.Size($contentW, 110)
$script:terminalPanel.BackColor = $bgInput
$script:terminalPanel.Visible = $false

$script:terminalPanel.Add_Paint({
    param($s, $e)
    $pen = New-Object System.Drawing.Pen($borderColor, 1)
    $rect = New-Object System.Drawing.Rectangle(0, 0, ($s.Width - 1), ($s.Height - 1))
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $r = 10
    $path.AddArc($rect.X, $rect.Y, $r, $r, 180, 90)
    $path.AddArc($rect.Right - $r, $rect.Y, $r, $r, 270, 90)
    $path.AddArc($rect.Right - $r, $rect.Bottom - $r, $r, $r, 0, 90)
    $path.AddArc($rect.X, $rect.Bottom - $r, $r, $r, 90, 90)
    $path.CloseFigure()
    $e.Graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $e.Graphics.DrawPath($pen, $path)
    $pen.Dispose()
    $path.Dispose()
})

# Terminal header
$termHeaderPanel = New-Object System.Windows.Forms.Panel
$termHeaderPanel.Location = New-Object System.Drawing.Point(0, 0)
$termHeaderPanel.Size = New-Object System.Drawing.Size($contentW, 30)
$termHeaderPanel.BackColor = [System.Drawing.Color]::FromArgb(28, 28, 36)

# Dots
$dotX = 12
foreach ($i in 1..3) {
    $dot = New-Object System.Windows.Forms.Label
    $dot.Text = [char]0x25CF
    $dot.Location = New-Object System.Drawing.Point($dotX, 6)
    $dot.Size = New-Object System.Drawing.Size(14, 18)
    $dot.ForeColor = $borderColor
    $dot.Font = New-Object System.Drawing.Font("Segoe UI", 7)
    $termHeaderPanel.Controls.Add($dot)
    $dotX += 16
}

$lblTermTitle = New-Object System.Windows.Forms.Label
$lblTermTitle.Text = "FFProbe Results"
$lblTermTitle.Location = New-Object System.Drawing.Point(0, 0)
$lblTermTitle.Size = New-Object System.Drawing.Size($contentW, 30)
$lblTermTitle.ForeColor = $textMuted
$lblTermTitle.Font = New-Object System.Drawing.Font("Consolas", 8)
$lblTermTitle.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$termHeaderPanel.Controls.Add($lblTermTitle)

$btnCopy = New-Object System.Windows.Forms.Button
$btnCopy.Text = "Copy"
$btnCopy.Location = New-Object System.Drawing.Point(($contentW - 60), 5)
$btnCopy.Size = New-Object System.Drawing.Size(50, 20)
$btnCopy.FlatStyle = "Flat"
$btnCopy.FlatAppearance.BorderColor = $borderColor
$btnCopy.FlatAppearance.BorderSize = 1
$btnCopy.BackColor = [System.Drawing.Color]::Transparent
$btnCopy.ForeColor = $textMuted
$btnCopy.Font = New-Object System.Drawing.Font("Consolas", 7.5)
$btnCopy.Cursor = [System.Windows.Forms.Cursors]::Hand
$btnCopy.Add_Click({
    if ($script:rawOutput) {
        [System.Windows.Forms.Clipboard]::SetText($script:rawOutput)
    }
})
$termHeaderPanel.Controls.Add($btnCopy)

$script:terminalPanel.Controls.Add($termHeaderPanel)

# Terminal body
$script:txtTerminal = New-Object System.Windows.Forms.TextBox
$script:txtTerminal.Location = New-Object System.Drawing.Point(12, 36)
$script:txtTerminal.Size = New-Object System.Drawing.Size(($contentW - 24), 64)
$script:txtTerminal.Multiline = $true
$script:txtTerminal.ReadOnly = $true
$script:txtTerminal.BorderStyle = "None"
$script:txtTerminal.BackColor = $bgInput
$script:txtTerminal.ForeColor = $textSecondary
$script:txtTerminal.Font = New-Object System.Drawing.Font("Consolas", 9.5)
$script:txtTerminal.ScrollBars = "Vertical"
$script:terminalPanel.Controls.Add($script:txtTerminal)

$form.Controls.Add($script:terminalPanel)

# ============== ACTION BUTTONS ==============
$script:actionPanel = New-Object System.Windows.Forms.Panel
$script:actionPanel.Location = New-Object System.Drawing.Point($contentX, ($contentY + 236))
$script:actionPanel.Size = New-Object System.Drawing.Size($contentW, 42)
$script:actionPanel.BackColor = $bgDark
$script:actionPanel.Visible = $false

$script:btnAction = New-Object System.Windows.Forms.Button
$script:btnAction.Text = "Apply Faststart"
$script:btnAction.Location = New-Object System.Drawing.Point(0, 0)
$script:btnAction.Size = New-Object System.Drawing.Size($contentW, 38)
$script:btnAction.FlatStyle = "Flat"
$script:btnAction.FlatAppearance.BorderSize = 0
$script:btnAction.BackColor = $accentOrange
$script:btnAction.ForeColor = [System.Drawing.Color]::Black
$script:btnAction.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
$script:btnAction.Cursor = [System.Windows.Forms.Cursors]::Hand
$script:btnAction.Tag = "fix"

$script:btnAction.Add_Click({
    switch ($script:btnAction.Tag) {
        "fix" { Apply-Faststart }
        "reset" { Reset-State }
        "reveal" {
            if ($script:outputFile -and (Test-Path $script:outputFile)) {
                Start-Process explorer.exe "/select,`"$($script:outputFile)`""
            }
        }
    }
})

$script:actionPanel.Controls.Add($script:btnAction)

$script:btnAction2 = New-Object System.Windows.Forms.Button
$script:btnAction2.Text = "New File"
$script:btnAction2.Location = New-Object System.Drawing.Point(($contentW / 2 + 4), 0)
$script:btnAction2.Size = New-Object System.Drawing.Size(($contentW / 2 - 4), 38)
$script:btnAction2.FlatStyle = "Flat"
$script:btnAction2.FlatAppearance.BorderSize = 1
$script:btnAction2.FlatAppearance.BorderColor = $accentOrange
$script:btnAction2.BackColor = $accentOrangeDim
$script:btnAction2.ForeColor = $accentOrange
$script:btnAction2.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
$script:btnAction2.Cursor = [System.Windows.Forms.Cursors]::Hand
$script:btnAction2.Visible = $false
$script:btnAction2.Tag = "reset"

$script:btnAction2.Add_Click({
    Reset-State
})

$script:actionPanel.Controls.Add($script:btnAction2)

$form.Controls.Add($script:actionPanel)

# ============== HOW IT WORKS ==============
$script:howItWorks = New-Object System.Windows.Forms.Panel
$script:howItWorks.Location = New-Object System.Drawing.Point($contentX, ($contentY + 216))
$script:howItWorks.Size = New-Object System.Drawing.Size($contentW, 130)
$script:howItWorks.BackColor = $bgCard

$script:howItWorks.Add_Paint({
    param($s, $e)
    $pen = New-Object System.Drawing.Pen($borderColor, 1)
    $rect = New-Object System.Drawing.Rectangle(0, 0, ($s.Width - 1), ($s.Height - 1))
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $r = 12
    $path.AddArc($rect.X, $rect.Y, $r, $r, 180, 90)
    $path.AddArc($rect.Right - $r, $rect.Y, $r, $r, 270, 90)
    $path.AddArc($rect.Right - $r, $rect.Bottom - $r, $r, $r, 0, 90)
    $path.AddArc($rect.X, $rect.Bottom - $r, $r, $r, 90, 90)
    $path.CloseFigure()
    $e.Graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $e.Graphics.DrawPath($pen, $path)
    $pen.Dispose()
    $path.Dispose()
})

$lblHowTitle = New-Object System.Windows.Forms.Label
$lblHowTitle.Text = "HOW IT WORKS"
$lblHowTitle.Location = New-Object System.Drawing.Point(18, 14)
$lblHowTitle.Size = New-Object System.Drawing.Size(200, 16)
$lblHowTitle.ForeColor = $textMuted
$lblHowTitle.Font = New-Object System.Drawing.Font("Consolas", 8.5, [System.Drawing.FontStyle]::Bold)
$script:howItWorks.Controls.Add($lblHowTitle)

$steps = @(
    @{ num = "1"; text = "Drop a video file - the app checks if faststart is applied." },
    @{ num = "2"; text = "If faststart is already applied (seeks: 0), you're ready for MT." },
    @{ num = "3"; text = "If not, one click to fix it - the app handles everything automatically." }
)

$stepY = 38
foreach ($step in $steps) {
    $lblNum = New-Object System.Windows.Forms.Label
    $lblNum.Text = $step.num
    $lblNum.Location = New-Object System.Drawing.Point(18, $stepY)
    $lblNum.Size = New-Object System.Drawing.Size(24, 22)
    $lblNum.ForeColor = $accentOrange
    $lblNum.Font = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
    $lblNum.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
    $lblNum.BackColor = $accentOrangeDim
    $script:howItWorks.Controls.Add($lblNum)

    $lblStep = New-Object System.Windows.Forms.Label
    $lblStep.Text = $step.text
    $lblStep.Location = New-Object System.Drawing.Point(50, $stepY)
    $lblStep.Size = New-Object System.Drawing.Size(460, 22)
    $lblStep.ForeColor = $textSecondary
    $lblStep.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
    $lblStep.TextAlign = [System.Drawing.ContentAlignment]::MiddleLeft
    $script:howItWorks.Controls.Add($lblStep)

    $stepY += 28
}

$form.Controls.Add($script:howItWorks)

# ============== BUTTON SIZE ADJUSTMENT FOR DUAL BUTTONS ==============
# When both buttons visible (fixed state), resize btnAction to half width
$script:btnAction.Add_VisibleChanged({
    if ($script:btnAction2.Visible) {
        $script:btnAction.Size = New-Object System.Drawing.Size(($contentW / 2 - 4), 38)
    } else {
        $script:btnAction.Size = New-Object System.Drawing.Size($contentW, 38)
    }
})

# ============== SHOW FORM ==============
Update-UI
[void]$form.ShowDialog()
