' Carillon's hidden Windows sound-file picker.
' Run as: wscript.exe //Nologo pick.vbs <pick.ps1> <output.txt> [title]

Option Explicit
On Error Resume Next

If WScript.Arguments.Count < 2 Then
	WScript.Quit 1
End If

Dim shell, script, out, title, command, code
Set shell = CreateObject("WScript.Shell")
If Err.Number <> 0 Then
	WScript.Quit 1
End If

script = WScript.Arguments(0)
out = WScript.Arguments(1)
title = "Choose a sound file"
If WScript.Arguments.Count >= 3 Then
	title = WScript.Arguments(2)
End If
title = Replace(title, """", "")
title = Replace(title, vbCr, " ")
title = Replace(title, vbLf, " ")

command = "powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File """ & script & """ -Out """ & out & """ -Title """ & title & """"
code = shell.Run(command, 0, True)
If Err.Number <> 0 Then
	WScript.Quit 1
End If
WScript.Quit code
