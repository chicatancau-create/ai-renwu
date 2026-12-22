' Hidden launcher for WMI CommandLineEventConsumer (game mode handler).
' wscript.exe is a GUI-subsystem host, so it creates no console window;
' the child command is started with window style 0 (hidden).
' Usage: wscript.exe //B //Nologo hidden-run.vbs "<exe>" "<arg1>" "<arg2>" ...
Option Explicit
Dim sh, cmd, i, a
Set sh = CreateObject("WScript.Shell")
cmd = ""
For i = 0 To WScript.Arguments.Count - 1
  a = WScript.Arguments(i)
  If InStr(a, " ") > 0 Or InStr(a, """") > 0 Then
    a = """" & Replace(a, """", """""") & """"
  End If
  If i > 0 Then cmd = cmd & " "
  cmd = cmd & a
Next
sh.Run cmd, 0, False
