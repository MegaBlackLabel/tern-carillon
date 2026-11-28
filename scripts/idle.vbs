' Carillon's hidden Windows idle probe.
'
' Run as: wscript.exe //Nologo idle.vbs <idle.ps1> <output.txt>
' A console-subsystem PowerShell spawned directly flashes a console box; this
' VBS host starts it with window style 0 and waits for the output file.

Option Explicit
On Error Resume Next

If WScript.Arguments.Count < 2 Then
	WScript.Quit 1
End If

Dim shell, script, out, command, code
Set shell = CreateObject("WScript.Shell")
If Err.Number <> 0 Then
	WScript.Quit 1
End If

script = WScript.Arguments(0)
out = WScript.Arguments(1)
command = "powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & script & """ -Out """ & out & """"
code = shell.Run(command, 0, True)
If Err.Number <> 0 Then
	WScript.Quit 1
End If
WScript.Quit code
