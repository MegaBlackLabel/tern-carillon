param(
	[Parameter(Mandatory = $true)][string]$Out,
	[string]$Title = "Choose a sound file"
)

Add-Type -AssemblyName System.Windows.Forms

$dialog = New-Object System.Windows.Forms.OpenFileDialog
$dialog.Title = $Title
$dialog.Filter = "WAV audio (*.wav)|*.wav|All files (*.*)|*.*"
$dialog.CheckFileExists = $true
$dialog.Multiselect = $false

$result = $dialog.ShowDialog()
$encoding = New-Object System.Text.UTF8Encoding($false)
if ($result -eq [System.Windows.Forms.DialogResult]::OK) {
	[IO.File]::WriteAllText($Out, $dialog.FileName, $encoding)
} else {
	[IO.File]::WriteAllText($Out, "", $encoding)
}
