' Define Target Computer
strComputer = "."

' Set object values
Set oFSO = CreateObject("Scripting.FileSystemObject")
Set oShell = CreateObject("WScript.Shell")
Set oWMI = GetObject("winmgmts:{impersonationLevel=impersonate}!\\" & strComputer & "\root\CIMV2")

' Define Constants
Const Overwrite = True
Const ForWriting = 2

'Define Variables
DESTWIM = "Winre.wim"

'Gather information from WMI
' Query # 1 - Determine the OS Architecture
Set oArchitectures = oWMI.ExecQuery("Select * from Win32_OperatingSystem")
	For Each oArchitecture In oArchitectures
		OSArchitecture = oArchitecture.OSArchitecture
Next

' Modify the string value of the "OSArchitecture" variable
If (OSArchitecture = "32-bit") Then
	OSArchitecture = "x86"
ElseIf (OSArchitecture = "64-bit") Then
	OSArchitecture = "x64"
End If

' Set folder locations as variables
WorkingDirectory = oFSO.GetFolder(oFSO.GetAbsolutePathName("."))
RecoveryDirectory = "Recovery\WindowsRE"

' Expand Windows environment variables
UserTempDir = oShell.ExpandEnvironmentStrings("%TEMP%")
WindowsDir = oShell.ExpandEnvironmentStrings("%WINDIR%")
WindowsTempDir = oShell.ExpandEnvironmentStrings("%WINDIR%") & "\Temp"
System32Dir = oShell.ExpandEnvironmentStrings("%WINDIR%") & "\System32"

' Define ASCII Characters
chrSpace = Chr(32)
chrDoubleQuote = Chr(34)

' Generate Diskpart Script # 1 - To assign recovery partition letter
Set AssignRecoveryPartitionLetter = oFSO.OpenTextFile(WindowsTempDir & "\AssignRecoveryPartitionLetter.txt", ForWriting, True)
		AssignRecoveryPartitionLetter.WriteLine("SELECT DISK 0")
		AssignRecoveryPartitionLetter.WriteLine("SELECT PARTITION 1")
		AssignRecoveryPartitionLetter.WriteLine("ASSIGN")
		AssignRecoveryPartitionLetter.WriteLine("EXIT")
		AssignRecoveryPartitionLetter.Close

' Assign Recovery Partition Letter using diskpart
strAssignRecoveryPartitionLetter = chrDoubleQuote & System32Dir & "\diskpart.exe" & chrDoubleQuote & chrSpace & "/s" & chrSpace & chrDoubleQuote & WindowsTempDir & "\AssignRecoveryPartitionLetter.txt" & chrDoubleQuote
comAssignRecoveryPartitionLetter = oShell.Run(strAssignRecoveryPartitionLetter, 0, True)

' Gather information from WMI
' Query # 1 - Determine the drive letter of the Recovery Partition
Set oRecoveryPartition = oWMI.ExecQuery("SELECT * FROM Win32_LogicalDisk WHERE VolumeName = 'RECOVERY'")
	For Each oDriveLetter In oRecoveryPartition
		Do 
			Loop While (oDriveLetter.Name = "")
				RecoveryPartitionLetter = oDriveLetter.Name
Next

' Define Function Key Scan Codes (If the key is not listed here, it is reserved and CANNOT BE USED per Microsoft documentation!)
' Supply this value as an argument. Example: (cscript.exe "ConfigureRecoveryPartition.vbs" /Bootkey:"F4") or if you do not supply it, the "Bootkey" will not be set
Set oArguments = WScript.Arguments
Bootkey = oArguments.Named.Item("Bootkey")
Bootkey = UCase(Bootkey)
Select Case BootKey
	Case "F1"
		BootKey = "0x3b00"	
	Case "F2"
		BootKey = "0x3c00"
	Case "F3"
		BootKey = "0x3d00"
	Case "F4"
		BootKey = "0x3e00"
	Case "F6"
		BootKey = "0x4000"
	Case "F7"
		BootKey = "0x4100"
	Case "F9"
		BootKey = "0x4300"
	Case "F10"
		BootKey = "0x4400"
	Case "F11"
		BootKey = "0x8500"
	Case "F12"
		BootKey = "0x8600"
End Select

' Make folders if they do not exist already
If Not oFSO.FolderExists(RecoveryPartitionLetter & "\Recovery") Then
	oFSO.CreateFolder(RecoveryPartitionLetter & "\Recovery")
End If
If Not oFSO.FolderExists(RecoveryPartitionLetter & "\Recovery" & "\WindowsRE") Then
	oFSO.CreateFolder(RecoveryPartitionLetter & "\Recovery" & "\WindowsRE")
End If

' Copy Recovery Environment Image, prepared by the "Modify Generic Windows PE" script
If oFSO.FileExists(RecoveryPartitionLetter & RecoveryDirectory & "\boot.sdi") Then
	oFSO.DeleteFile RecoveryPartitionLetter & RecoveryDirectory & "\boot.sdi", True
End If
If oFSO.FileExists(RecoveryPartitionLetter & RecoveryDirectory & "\" & DESTWIM) Then
	oFSO.DeleteFile RecoveryPartitionLetter & RecoveryDirectory & "\" & DESTWIM, True
End If

oFSO.CopyFile WorkingDirectory & "\Output\" & OSArchitecture & "\boot.sdi", RecoveryPartitionLetter & RecoveryDirectory & "\", True
oFSO.CopyFile WorkingDirectory & "\Output\" & OSArchitecture & "\" & DESTWIM, RecoveryPartitionLetter & RecoveryDirectory & "\", True

' Disable Recovery Agent (In order to make changes to the default/current configuration, this step must be performed!)
strDisableRecoveryAgent = chrDoubleQuote & System32Dir & "\reagentc.exe" & chrDoubleQuote & chrSpace & "/disable"
comDisableRecoveryAgent = oShell.Run(strDisableRecoveryAgent, 0, True)

' Configure Recovery Environment Image
If oArguments.Named("Bootkey") = "" Then
	strRecoveryEnvironmentImage = chrDoubleQuote & System32Dir & "\reagentc.exe" & chrDoubleQuote & chrSpace & "/SetREImage" & chrSpace & "/Path" & chrSpace & chrDoubleQuote & RecoveryPartitionLetter & RecoveryDirectory & chrDoubleQuote	
Else
	strRecoveryEnvironmentImage = chrDoubleQuote & System32Dir & "\reagentc.exe" & chrDoubleQuote & chrSpace & "/SetREImage" & chrSpace & "/Path" & chrSpace & chrDoubleQuote & RecoveryPartitionLetter & RecoveryDirectory & chrDoubleQuote & chrSpace & "/BootKey" & chrSpace & chrDoubleQuote & Bootkey & chrDoubleQuote
End If
comRecoveryEnvironmentImage = oShell.Run(strRecoveryEnvironmentImage, 0, True)

'Configure Operating System Image
strOperatingSystemImage = chrDoubleQuote & System32Dir & "\reagentc.exe" & chrDoubleQuote & chrSpace & "/SetOSImage" & chrSpace & "/Path" & chrSpace & chrDoubleQuote & RecoveryPartitionLetter & RecoveryDirectory & chrDoubleQuote & chrSpace & "/index" & chrSpace & chrDoubleQuote & "1" & chrDoubleQuote
comOperatingSystemImage = oShell.Run(strOperatingSystemImage, 0, True)

' Enable Recovery Agent
strEnableRecoveryAgent = chrDoubleQuote & System32Dir & "\reagentc.exe" & chrDoubleQuote & chrSpace & "/enable"
comEnableRecoveryAgent = oShell.Run(strEnableRecoveryAgent, 0, True)

' Generate Diskpart Script # 2 - To remove recovery partition letter
Set RemoveRecoveryPartitionLetter = oFSO.OpenTextFile(WindowsTempDir & "\RemoveRecoveryPartitionLetter.txt", ForWriting, True)
		RemoveRecoveryPartitionLetter.WriteLine("SELECT DISK 0")
		RemoveRecoveryPartitionLetter.WriteLine("SELECT PARTITION 1")
		RemoveRecoveryPartitionLetter.WriteLine("REMOVE")
		RemoveRecoveryPartitionLetter.WriteLine("EXIT")
		RemoveRecoveryPartitionLetter.Close

' Remove Recovery Partition Letter using diskpart
strRemoveRecoveryPartitionLetter = chrDoubleQuote & System32Dir & "\diskpart.exe" & chrDoubleQuote & chrSpace & "/s" & chrSpace & chrDoubleQuote & WindowsTempDir & "\RemoveRecoveryPartitionLetter.txt" & chrDoubleQuote
comRemoveRecoveryPartitionLetter = oShell.Run(strRemoveRecoveryPartitionLetter, 0, True)

' Dispose of the diskpart scripts that were generated
If oFSO.FileExists(WindowsTempDir & "\AssignRecoveryPartitionLetter.txt") Then
	oFSO.DeleteFile(WindowsTempDir & "\AssignRecoveryPartitionLetter.txt")
End If
If oFSO.FileExists(WindowsTempDir & "\RemoveRecoveryPartitionLetter.txt") Then
	oFSO.DeleteFile(WindowsTempDir & "\RemoveRecoveryPartitionLetter.txt")
End If

' Configure Windows to ignore minor boot failues. Otherwise, the computer will auto-recover alot more than too often. For instance if the user shuts down their computer improperly.
strIgnoreBCDFailures = chrDoubleQuote & System32Dir & "\bcdedit.exe" & chrDoubleQuote & chrSpace & "/set" & chrSpace & "{DEFAULT}" & chrSpace & "BootStatusPolicy" & chrSpace & "IgnoreAllFailures"
comIgnoreBCDFailures = oShell.Run(strIgnoreBCDFailures, 0, True)