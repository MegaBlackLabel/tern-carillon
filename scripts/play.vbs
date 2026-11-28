' Carillon's hidden Windows playback launcher.
'
' Run as: wscript.exe //Nologo play.vbs <wav>
' wscript is a GUI-subsystem host, so no console window flashes while PowerShell
' starts. Media.SoundPlayer needs a WAV file and has no volume control; Carillon
' reports that limitation in its diagnose output.

Option Explicit
On Error Resume Next

If WScript.Arguments.Count < 1 Then
	WScript.Quit 1
End If

Dim shell, wav, command, code
Set shell = CreateObject("WScript.Shell")
If Err.Number <> 0 Then
	WScript.Quit 1
End If

wav = WScript.Arguments(0)
wav = Replace(wav, "'", "''")
command = "powershell -NoProfile -NonInteractive -WindowStyle Hidden -Command ""(New-Object System.Media.SoundPlayer '" & wav & "').PlaySync()"""
code = shell.Run(command, 0, True)
If Err.Number <> 0 Then
	WScript.Quit 1
End If
WScript.Quit code
