' Define Target Computer
strComputer = "."

' Set object values
Set oFSO = CreateObject("Scripting.FileSystemObject")
Set oShell = CreateObject("WScript.Shell")
Set oWMI = GetObject("winmgmts:{impersonationLevel=impersonate}!\\" & strComputer & "\root\CIMV2")
 
' Expand Windows environment variables
SystemDrive = oShell.ExpandEnvironmentStrings("%SYSTEMDRIVE%")

' Define ASCII Characters
chrSpace = Chr(32)
chrDoubleQuote = Chr(34)

'Gather information from WMI
'Query # 1 - Determine the Operating System Architecture
	Set oArchitectures = oWMI.ExecQuery("Select * from Win32_OperatingSystem")
		For Each oArchitecture in oArchitectures
			OSArchitecture = oArchitecture.OSArchitecture
	Next	
'Modify the string value of the "OSArchitecture" variable
	If (OSArchitecture = "32-bit") Then
		OSArchitecture = "x86"
	ElseIf (OSArchitecture = "64-bit") Then
		OSArchitecture = "x64"
	End If

' Define Folder Location Variables
' Working Directory
WorkingDir = oFSO.GetFolder(oFSO.GetAbsolutePathName("."))

'Determine Bios Mode
'The binary used to determine the BIOS mode of the device
strDBM = "DBM" & OSArchitecture & ".exe"

'Determine Bios Mode Folder Location
DBMDir = WorkingDir & "\"

'Determine the Bios mode of the device (Legacy or UEFI)
Set strDetermineBiosMode = oShell.Exec(chrDoubleQuote & DBMDir & strDBM & chrDoubleQuote)	
	strBiosMode = strDetermineBiosMode.StdOut.ReadAll()	                
		If (strBiosMode) = "" Then
			WScript.Quit(1)
		End If
		
WScript.Echo(strBiosMode)