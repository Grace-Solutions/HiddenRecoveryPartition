' Wait 5 Seconds while Windows PE initializes
WScript.Sleep(5000)

' Define Target Computer
strComputer = "."

' Set object values
Set oFSO = CreateObject("Scripting.FileSystemObject")
Set oShell = CreateObject("WScript.Shell")
Set oWMI = GetObject("winmgmts:{impersonationLevel=impersonate}!\\" & strComputer & "\root\CIMV2")
 
' Expand Windows environment variables
SystemDrive = oShell.ExpandEnvironmentStrings("%SYSTEMDRIVE%")
System32Dir = oShell.ExpandEnvironmentStrings("%WINDIR%") & "\System32"
UserTempDir = oShell.ExpandEnvironmentStrings("%TEMP%")

' Define ASCII Characters
chrSpace = Chr(32)
chrSingleQuote = Chr(39)
chrDoubleQuote = Chr(34)
 
'Gather information from WMI
' Query # 1 - Determine the drive letter of the optical disk drive
Set oOpticalDiskDrives = oWMI.ExecQuery("SELECT * FROM Win32_LogicalDisk WHERE DriveType = 5")
	For Each oOpticalDiskDrive In oOpticalDiskDrives
		OpticalDiskDriveLetter = oOpticalDiskDrive.Name
Next

'Check the optical disk drive for newer scripts/content. If the file is found, execute the newer script.
If oFSO.FileExists(OpticalDiskDriveLetter & "\Scripts\Recovery.vbs") Then
	strRunNewerScript = OpticalDiskDriveLetter & "\Scripts\Recovery.vbs"
	comRunNewerScript = oShell.Run(chrDoubleQuote & System32Dir & "\wscript.exe" & chrDoubleQuote & chrSpace & chrDoubleQuote & strRunNewerScript & chrDoubleQuote, 0, True)
ElseIf oFSO.FileExists(OpticalDiskDriveLetter & "\Deploy\Scripts\LiteTouch.wsf") Then
	strRunNewerScript = OpticalDiskDriveLetter & "\Deploy\Scripts\LiteTouch.wsf"
	comRunNewerScript = oShell.Run(chrDoubleQuote & System32Dir & "\wscript.exe" & chrDoubleQuote & chrSpace & chrDoubleQuote & strRunNewerScript & chrDoubleQuote, 0, True)
ElseIf Not oFSO.FileExists(OpticalDiskDriveLetter & "\Scripts\Recovery.vbs") Or Not oFSO.FileExists(OpticalDiskDriveLetter & "\Deploy\Scripts\LiteTouch.wsf") Then
	strRunCurrentScript = SystemDrive & "\Scripts\Recovery.vbs"
	comRunCurrentScript = oShell.Run(chrDoubleQuote & System32Dir & "\wscript.exe" & chrDoubleQuote & chrSpace & chrDoubleQuote & strRunCurrentScript & chrDoubleQuote, 0, True)
End If