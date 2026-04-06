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
 
'Define "oFSO.OpenTextFile" Constants
Const Overwrite = True
Const ForWriting = 2

'Define Command Prompt (For troubleshooting purposes)
strCommandPrompt = chrDoubleQuote & System32Dir & "\cmd.exe" & chrDoubleQuote

'Define Diskpart Command Strings
Diskpart = chrDoubleQuote & System32Dir & "\diskpart.exe" & chrDoubleQuote & chrSpace & "/s"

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

'Determine Bios Mode
'The binary used to determine the BIOS mode of the device
strDBM = "DBM" & OSArchitecture & ".exe"

'Determine Bios Mode Folder Location
DBMDir = SystemDrive & "\Tools\" & "\DetectBiosMode\"

'Determine the Bios mode of the device (Legacy or UEFI)
Set strDetermineBiosMode = oShell.Exec(chrDoubleQuote & DBMDir & strDBM & chrDoubleQuote)	
	strBiosMode = strDetermineBiosMode.StdOut.ReadAll()	                
		If (strBiosMode) = "" Then
			WScript.Quit(1)
		End If

'Generate Diskpart Script # 1 - To assign the recovery partition a drive letter
If (strBiosMode) = "UEFI" Then
	Set AssignRecoveryPartitionLetter = oFSO.OpenTextFile(UserTempDir & "\AssignRecoveryPartitionLetter.txt", ForWriting, True)
		AssignRecoveryPartitionLetter.WriteLine("SELECT DISK 0")
		AssignRecoveryPartitionLetter.WriteLine("SELECT PARTITION 1")
		AssignRecoveryPartitionLetter.WriteLine("ASSIGN")
		AssignRecoveryPartitionLetter.WriteLine("EXIT")
		AssignRecoveryPartitionLetter.Close
'Assign Recovery Partition Drive Letter
	strAssignRecoveryPartitionLetter = Diskpart & chrSpace & chrDoubleQuote & UserTempDir & "\AssignRecoveryPartitionLetter.txt" & chrDoubleQuote
	comAssignRecoveryPartitionLetter = oShell.Run(strAssignRecoveryPartitionLetter, 0, True)
End If

' Query # 2 - Determine the drive letter of the "RECOVERY" partition
Set oRecoveryPartition = oWMI.ExecQuery("SELECT * FROM Win32_LogicalDisk WHERE VolumeName = 'RECOVERY'")
	For Each oDriveLetter In oRecoveryPartition
		RecoveryPartitionLetter = oDriveLetter.Name
Next

' Query # 3 - Determine the drive letter of the "OS" partition
Set oOSPartition = oWMI.ExecQuery("SELECT * FROM Win32_LogicalDisk WHERE VolumeName = 'OS'")
	For Each oDriveLetter in oOSPartition   	
    	OSPartitionLetter = oDriveLetter.Name
Next

' Query # 4 - Determine the drive letter of the "DATA" partition
Set oDataPartition = oWMI.ExecQuery("SELECT * FROM Win32_LogicalDisk WHERE VolumeName = 'DATA'")
	For Each oDriveLetter in oDataPartition    	
    	DataPartitionLetter = oDriveLetter.Name
Next

' Define Folder Location Variables
ToolsDir = SystemDrive & "\Tools"
RecoveryDir = "\Recovery\WindowsRE\"

'Define File Location Variables
RecoveryImageName = "Install.wim"

' Define the location where the recovery image will be stored
strRecoveryImage = RecoveryPartitionLetter & RecoveryDir & RecoveryImageName

' Define ImageX Command Strings
ImageX_Apply = chrDoubleQuote & ToolsDir & "\imagex.exe" & chrDoubleQuote & chrSpace & "/apply"
ImageX_Capture = chrDoubleQuote & ToolsDir & "\imagex.exe" & chrDoubleQuote & chrSpace & "/capture"
ImageX_ImageName = "Recovery"
ImageX_Index = "1"

'Gather Diskpart partition numbers based on volume labels
Set cDiskDrives = oWMI.ExecQuery("SELECT * FROM Win32_DiskDrive WHERE DeviceID = '\\\\.\\PHYSICALDRIVE0'")
	For Each oDrive In cDiskDrives
		Set cPartitions = oWMI.ExecQuery("ASSOCIATORS OF {Win32_DiskDrive.DeviceID=""" & Replace(oDrive.DeviceID, "\", "\\") & """} WHERE AssocClass = " & "Win32_DiskDriveToDiskPartition")
    For Each oPartition In cPartitions
        aPartition = Split(oPartition.DeviceID)
        	Set cLogicalDisks = oWMI.ExecQuery("ASSOCIATORS OF {Win32_DiskPartition.DeviceID=""" & oPartition.DeviceID & """} WHERE AssocClass = Win32_LogicalDiskToPartition")
        		For Each oVolume In cLogicalDisks
            		sLabel = Left(oVolume.VolumeName & Space(12), 12)
Next

For Each oLogicalDisk In cLogicalDisks
If (strBiosMode) = "Legacy" Then
	If InStr(sLabel, "RECOVERY") Then
		RecoveryPartitionNumber = Replace(aPartition(3), "#", "") + 1
	End If
	If InStr(sLabel, "OS") Then
		OSPartitionNumber = Replace(aPartition(3), "#", "") + 1
	End If
	If InStr(sLabel, "DATA") Then
		DataPartitionNumber = Replace(aPartition(3), "#", "") + 1
	End If
End If

If (strBiosMode) = "UEFI" Then
	If InStr(sLabel, "RECOVERY") Then
		RecoveryPartitionNumber = Replace(aPartition(3), "#", "") + 1
	End If
	If InStr(sLabel, "OS") Then
		OSPartitionNumber = Replace(aPartition(3), "#", "") + 2
	End If
	If InStr(sLabel, "DATA") Then
		DataPartitionNumber = Replace(aPartition(3), "#", "") + 2
	End If
End If
Next
Next
Next

' Generate Diskpart Script # 1 - To format the Operating System partition
If oFSO.FileExists(strRecoveryImage) Then
	Set FormatOSDrive = oFSO.OpenTextFile(UserTempDir & "\FormatOSDrive.txt", ForWriting, True)
		FormatOSDrive.WriteLine("SELECT DISK 0")
		FormatOSDrive.WriteLine("SELECT PARTITION") & chrSpace & OSPartitionNumber
		FormatOSDrive.WriteLine("FORMAT FS=NTFS LABEL=OS QUICK")
		FormatOSDrive.WriteLine("EXIT")
		FormatOSDrive.Close
End If
  
'Define Windows Title
MsgBox_WindowTitle_001 = "Automatic Operating System Recovery"

'Define Failure/Success messages
Recovery_FailureMessage = "Recovery operation DID NOT complete successfully!" & vbCrLf & vbCrLf & "Please click on OK to restart the computer"
Recovery_SuccessMessage = "Recovery operation COMPLETED successfully!" & vbCrLf & vbCrLf & "Please click on OK to restart the computer"

'Define No/Yes messages
RestoreRecoveryImage_vbNo = "Your operating system WILL NOT be restored" & vbCrLf & vbCrLf & "Please click on OK to restart your computer"

'Define Functions
' Function # 1 - Make Recovery Image
Function MakeRecoveryImage()
	strMakeRecoveryImage = ImageX_Capture & chrSpace & chrDoubleQuote & OSPartitionLetter & chrDoubleQuote & chrSpace & chrDoubleQuote & strRecoveryImage & chrDoubleQuote & chrSpace & chrDoubleQuote & ImageX_ImageName & chrDoubleQuote
		comMakeRecoveryImage = oShell.Run(strMakeRecoveryImage, 1, True)
			If (comMakeRecoveryImage <> 0) Then
				MsgBox Recovery_FailureMessage, vbOKOnly, MsgBox_WindowTitle_001
				comCommandPrompt = oShell.Run(strCommandPrompt, 1, True)
				WScript.Quit(2)
			End If
End Function

' Function # 2 - Restore Recovery Image
Function RestoreRecoveryImage()
	optRestoreRecoveryImage = Msgbox("Would you like to restore your operating system?", vbYesNo, MsgBox_WindowTitle_001)
		If (optRestoreRecoveryImage = vbYes) Then
			confirmRestoreRecoveryImage = Msgbox("Are You Sure?", vbYesNo, MsgBox_WindowTitle_001)
		If (confirmRestoreRecoveryImage = vbYes) Then
			strFormatOSDrive = Diskpart & chrSpace & chrDoubleQuote & UserTempDir & "\FormatOSDrive.txt" & chrDoubleQuote
			comFormatOSDrive = oShell.Run(strFormatOSDrive, 0, True)
	If (comFormatOSDrive <> 0) Then
		MsgBox "Drive" & chrSpace & chrDoubleQuote & OSPartitionLetter & chrDoubleQuote & chrSpace & "WAS NOT formatted successfully" & vbCrLf & vbCrLf & "Please click on OK to restart the computer", MsgBox_WindowTitle_001
		comCommandPrompt = oShell.Run(strCommandPrompt, 1, True)
		WScript.Quit(3)
	ElseIf (comFormatOSDrive = 0) Then
		strRestoreRecoveryImage = ImageX_Apply & chrSpace & chrDoubleQuote & strRecoveryImage & chrDoubleQuote & chrSpace & chrDoubleQuote & ImageX_Index & chrDoubleQuote & chrSpace & chrDoubleQuote & OSPartitionLetter & chrDoubleQuote
		comRestoreRecoveryImage = oShell.Run(strRestoreRecoveryImage, 1, True)
	End If
		If (comRestoreRecoveryImage <> 0) Then
			MsgBox Recovery_FailureMessage, vbOKOnly, MsgBox_WindowTitle_001
			comCommandPrompt = oShell.Run(strCommandPrompt, 1, True)
			WScript.Quit(4)
		ElseIf (comRestoreRecoveryImage = 0) Then
			MsgBox Recovery_SuccessMessage, vbOKOnly, MsgBox_WindowTitle_001
		End If
	ElseIf (confirmRestoreRecoveryImage = vbNo) Then
		MsgBox RestoreRecoveryImage_vbNo, vbOKOnly, MsgBox_WindowTitle_001
	End If
		ElseIf (optRestoreRecoveryImage = vbNo) Then
			MsgBox RestoreRecoveryImage_vbNo, vbOKOnly, MsgBox_WindowTitle_001
		End If
End Function

' Check if a recovery image has been made
' If a recovery image DOES NOT exist, then call the "MakeRecoveryImage" function
' If a recovery image DOES exist, then call the "RestoreRecoveryImage" function
If Not oFSO.FileExists(strRecoveryImage) Then
	Call MakeRecoveryImage
ElseIf oFSO.FileExists(strRecoveryImage) Then
	Call RestoreRecoveryImage
End If