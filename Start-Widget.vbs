' Opens the widget with no console window. Optional argument: app name.
Set files = CreateObject("Scripting.FileSystemObject")
app = "demo"
If WScript.Arguments.Count > 0 Then app = WScript.Arguments(0)
script = files.BuildPath(files.GetParentFolderName(WScript.ScriptFullName), "Start-Widget.ps1")
CreateObject("WScript.Shell").Run "powershell.exe -NoProfile -WindowStyle Hidden -File """ & script & """ -App """ & app & """", 0, False
