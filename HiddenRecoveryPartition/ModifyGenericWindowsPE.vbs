' This script will take the generic Windows PE images from your deployment share add the tools/scripts required for this recovery partition solution.

' Define Target Computer
strComputer = "."

' Set object values
Set oApp = CreateObject("Shell.Application")
Set oFSO = CreateObject("Scripting.FileSystemObject")
Set oShell = CreateObject("WScript.Shell")
Set oWMI = GetObject("winmgmts:{impersonationLevel=impersonate}!\\" & strComputer & "\root\CIMV2")

' Define Constants
Const HKCR = &H80000000 'HKEY_CLASSES_ROOT
Const HKCU = &H80000001 'HKEY_CURRENT_USER
Const HKLM = &H80000002 'HKEY_LOCAL_MACHINE
Const HKU = &H80000003 'HKEY_USERS
Const HKCC = &H80000005 'HKEY_CURRENT_CONFIG

'Define File Copy Flags
Const FOF_SILENT = &H4&
Const FOF_RENAMEONCOLLISION = &H8&
Const FOF_NOCONFIRMATION = &H10&
Const FOF_ALLOWUNDO = &H40&
Const FOF_FILESONLY = &H80&
Const FOF_SIMPLEPROGRESS = &H100&
Const FOF_NOCONFIRMMKDIR = &H200&
Const FOF_NOERRORUI = &H400&
Const FOF_NOCOPYSECURITYATTRIBS = &H800&
Const FOF_NORECURSION = &H1000&
Const FOF_NO_CONNECTED_ELEMENTS = &H2000&

'Define Variables
FOF_FLAGS = FOF_CREATEPROGRESSDLG + FOF_SIMPLEPROGRESS + FOF_NOCONFIRMMKDIR + FOF_NOCONFIRMATION + FOF_NOERRORUI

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

' Expand Windows environment variables
UserTempDir = oShell.ExpandEnvironmentStrings("%TEMP%")
WindowsDir = oShell.ExpandEnvironmentStrings("%WINDIR%")
WindowsTempDir = oShell.ExpandEnvironmentStrings("%WINDIR%") & "\Temp"
System32Dir = oShell.ExpandEnvironmentStrings("%WINDIR%") & "\System32"

' Define ASCII Characters
chrSpace = Chr(32)
chrDoubleQuote = Chr(34)

' Set folder locations as variables

' DeployRoot
Set GetDeployRoot = oApp.BrowseForFolder(0, "Please Select Deployment Share" & vbCrLf & vbCrLf & "In order to retrieve the generic boot images", 576, 17).Self
DeployRoot = GetDeployRoot.Path

' Working Directory
WorkingDir = oFSO.GetFolder(oFSO.GetAbsolutePathName("."))

'Set filenames as variables
SRCWIMx86 = "Generic_x86.wim"
SRCWIMx64 = "Generic_x64.wim"
DESTWIM = "Winre.wim"

' The directory that the ".WIM" file(s) will be mounted in
WIMDirx86 = UserTempDir & "\" & oFSO.GetBaseName(SRCWIMx86)
WIMDirx64 = UserTempDir & "\" & oFSO.GetBaseName(SRCWIMx64)

'Create output directory
OutputDir = DeployRoot & "\Custom\HiddenRecoveryPartition\Output"
strCreateOutputDir = "%COMSPEC% /c" & chrSpace & "mkdir" & chrSpace & chrDoubleQuote & OutputDir & chrDoubleQuote
If Not oFSO.FolderExists(OutputDir) Then
	comCreateOutputDir = oShell.Run(strCreateOutputDir, 0, True)
End If

'Create the required folders
If Not oFSO.FolderExists(UserTempDir & "\WIMs") Then
	oFSO.CreateFolder(UserTempDir & "\WIMs")
End If
If Not oFSO.FolderExists(WIMDirx86) Then
	oFSO.CreateFolder(WIMDirx86)
End If
If Not oFSO.FolderExists(WIMDirx64) Then
	oFSO.CreateFolder(WIMDirx64)
End If
If Not oFSO.FolderExists(OutputDir & "\x86") Then
	oFSO.CreateFolder(OutputDir & "\x86")
End If
If Not oFSO.FolderExists(OutputDir & "\x64") Then
	oFSO.CreateFolder(OutputDir & "\x64")
End If

'Copy, Mount, and Modify the "SRCWIMx86" boot image. Then copy it to the output folder.
strMountSRCWIMx86 = chrDoubleQuote & System32Dir & "\dism.exe" & chrDoubleQuote & chrSpace & "/mount-wim" & chrSpace & "/wimfile:" & chrDoubleQuote & UserTempDir & "\WIMs\" & SRCWIMx86 & chrDoubleQuote & chrSpace & "/index:" & chrDoubleQuote & "1" & chrDoubleQuote & chrSpace & "/mountdir:" & chrDoubleQuote & WIMDirx86 & chrDoubleQuote
strCommitSRCWIMx86 = chrDoubleQuote & System32Dir & "\dism.exe" & chrDoubleQuote & chrSpace & "/unmount-wim" & chrSpace & "/mountdir:" & chrDoubleQuote & WIMDirx86 & chrDoubleQuote & chrSpace & "/commit"
strDiscardSRCWIMx86 = chrDoubleQuote & System32Dir & "\dism.exe" & chrDoubleQuote & chrSpace & "/unmount-wim" & chrSpace & "/mountdir:" & chrDoubleQuote & WIMDirx86 & chrDoubleQuote & chrSpace & "/discard"

'Copy "SRCWIMx86" boot image
If oFSO.FileExists(DeployRoot & "\Boot\" & SRCWIMx86) Then
	Set CopySRCWIMx86 = oApp.NameSpace(UserTempDir & "\WIMs")
		CopySRCWIMx86.CopyHere DeployRoot & "\Boot\" & SRCWIMx86, FOF_FLAGS
Else
	WScript.Echo(SRCWIMx86 & chrSpace & "was not found" & vbCrLf & vbCrLf & "Please use Microsoft Deployment Toolkit in order to get" & chrSpace & SRCWIMx86 & chrSpace & "created.")
	WScript.Quit
End If

'Cleanup "SRCWIMx86" mount point if script has failed previously
comDiscardSRCWIMx86 = oShell.Run(strDiscardSRCWIMx86, 1, True)

'Copy the x86 "imagex.exe" binary
oFSO.CopyFile DeployRoot & "\Tools\x86\imagex.exe", WorkingDir & "\WindowsPE\x86\Tools\", True

'Mount "SRCWIMx86" boot image
If oFSO.FileExists(UserTempDir & "\WIMs\" & SRCWIMx86) Then
	comMountSRCWIMx86 = oShell.Run(strMountSRCWIMx86, 1, True)
End If
If (comMountSRCWIMx86 <> 0) Then
	WScript.Echo(SRCWIMx86 & chrSpace & "was not mounted successfully" & vbCrLf & vbCrLf & "Failed with error code = " & chrSpace & comMountSRCWIMx86)
	WScript.Quit
ElseIf (comMountSRCWIMx86 = 0) Then
strCopyResourcesx86 = chrDoubleQuote & System32Dir & "\xcopy.exe" & chrDoubleQuote & chrSpace & "/q /h /e /i /r /y" & chrSpace & chrDoubleQuote & WorkingDir & "\WindowsPE\x86\*.*" & chrDoubleQuote & chrSpace & chrDoubleQuote & WIMDirx86 & chrDoubleQuote
comCopyResourcesx86 = oShell.Run(strCopyResourcesx86, 0, True)
End If	
	If (comCopyResourcesx86 <> 0) Then
			WScript.Echo("Files were not successfully copied to" & chrSpace & SRCWIMx86 & vbCrLf & vbcrlf & "Mount Point:" & chrSpace & chrDoubleQuote & WIMDIRx86 & chrDoubleQuote & vbCrLf & vbCrLf & SRCWIMx86 & chrSpace & "will be unmounted and discarded")
			comDiscardSRCWIMx86 = oShell.Run(strDiscardSRCWIMx86, 1, True)
			oFSO.DeleteFile(UserTempDir & "\WIMs\" & SRCWIMx86)
			oFSO.DeleteFolder(WIMDirx86)			
			oFSO.DeleteFolder(UserTempDir & "\WIMs")
			WScript.Quit
	ElseIf (comCopyResourcesx86 = 0) Then
		comCommitSRCWIMx86 = oShell.Run(strCommitSRCWIMx86, 1, True)
	End If

'Copy modified "SRCWIMx86" boot image to output folder and rename it to "Winre.wim" along with "boot.sdi"
If oFSO.FileExists(UserTempDir & "\WIMs\" & SRCWIMx86) Then
	Set CopySRCWIMx64 = oApp.NameSpace(OutputDir & "\x86")
		CopySRCWIMx64.CopyHere UserTempDir & "\WIMs\" & SRCWIMx86, FOF_FLAGS
	oFSO.CopyFile DeployRoot & "\Boot\x86\Boot\boot.sdi", OutputDir & "\x86\", True
		If oFSO.FileExists(OutputDir & "\x86\" & DESTWIM) Then
		oFSO.DeleteFile OutputDir & "\x86\" & DESTWIM
	End If
	oFSO.GetFile(OutputDir & "\x86\" & SRCWIMx86).Name = DESTWIM
End If

'Copy, Mount, and Modify the "SRCWIMx64" boot image. Then copy it to the output folder.
strMountSRCWIMx64 = chrDoubleQuote & System32Dir & "\dism.exe" & chrDoubleQuote & chrSpace & "/mount-wim" & chrSpace & "/wimfile:" & chrDoubleQuote & UserTempDir & "\WIMs\" & SRCWIMx64 & chrDoubleQuote & chrSpace & "/index:" & chrDoubleQuote & "1" & chrDoubleQuote & chrSpace & "/mountdir:" & chrDoubleQuote & WIMDirx64 & chrDoubleQuote
strCommitSRCWIMx64 = chrDoubleQuote & System32Dir & "\dism.exe" & chrDoubleQuote & chrSpace & "/unmount-wim" & chrSpace & "/mountdir:" & chrDoubleQuote & WIMDirx64 & chrDoubleQuote & chrSpace & "/commit"
strDiscardSRCWIMx64 = chrDoubleQuote & System32Dir & "\dism.exe" & chrDoubleQuote & chrSpace & "/unmount-wim" & chrSpace & "/mountdir:" & chrDoubleQuote & WIMDirx64 & chrDoubleQuote & chrSpace & "/discard"

'Copy "SRCWIMx64" boot image
If oFSO.FileExists(DeployRoot & "\Boot\" & SRCWIMx64) Then
	Set CopySRCWIMx64 = oApp.NameSpace(UserTempDir & "\WIMs")
	CopySRCWIMx64.CopyHere DeployRoot & "\Boot\" & SRCWIMx64, FOF_FLAGS
Else
	WScript.Echo(SRCWIMx64 & chrSpace & "was not found" & vbCrLf & vbCrLf & "Please use Microsoft Deployment Toolkit in order to get" & chrSpace & SRCWIMx64 & chrSpace & "created.")
	WScript.Quit
End If

'Cleanup "SRCWIMx64" mount point if script has failed previously
comDiscardSRCWIMx64 = oShell.Run(strDiscardSRCWIMx64, 1, True)

'Copy the x64 "imagex.exe" binary
oFSO.CopyFile DeployRoot & "\Tools\x64\imagex.exe", WorkingDir & "\WindowsPE\x64\Tools\", True

'Modify "SRCWIMx64" boot image
If oFSO.FileExists(UserTempDir & "\WIMs\" & SRCWIMx64) Then
	comMountSRCWIMx64 = oShell.Run(strMountSRCWIMx64, 1, True)
End If
If (comMountSRCWIMx64 <> 0) Then
	WScript.Echo(SRCWIMx64 & chrSpace & "was not mounted successfully" & vbCrLf & vbCrLf & "Failed with error code = " & chrSpace & comMountSRCWIMx64)
	WScript.Quit
ElseIf (comMountSRCWIMx64 = 0) Then	
strCopyResourcesx64 = chrDoubleQuote & System32Dir & "\xcopy.exe" & chrDoubleQuote & chrSpace & "/q /h /e /i /r /y" & chrSpace & chrDoubleQuote & WorkingDir & "\WindowsPE\x64\*.*" & chrDoubleQuote & chrSpace & chrDoubleQuote & WIMDirx64 & chrDoubleQuote
comCopyResourcesx86 = oShell.Run(strCopyResourcesx64, 0, True)
End If
	If (comCopyResourcesx64 <> 0) Then
		WScript.Echo("Files were not successfully copied to" & chrSpace & SRCWIMx64 & vbCrLf & vbcrlf & "Mount Point:" & chrSpace & chrDoubleQuote & WIMDIRx64 & chrDoubleQuote & vbCrLf & vbCrLf & SRCWIMx64 & chrSpace & "will be unmounted and discarded")
		comDiscardSRCWIMx64 = oShell.Run(strDiscardSRCWIMx64, 1, True)
		oFSO.DeleteFile(UserTempDir & "\WIMs\" & SRCWIMx64)
		oFSO.DeleteFolder(WIMDirx64)
		oFSO.DeleteFolder(UserTempDir & "\WIMs")
		WScript.Quit
	ElseIf (comCopyResourcesx64 = 0) Then
		comCommitSRCWIMx64 = oShell.Run(strCommitSRCWIMx64, 1, True)
	End If

'Copy modified "SRCWIMx64" boot image to output folder and rename it to "Winre.wim" along with "boot.sdi"
If oFSO.FileExists(UserTempDir & "\WIMs\" & SRCWIMx64) Then
	Set CopySRCWIMx64 = oApp.NameSpace(OutputDir & "\x64")
		CopySRCWIMx64.CopyHere UserTempDir & "\WIMs\" & SRCWIMx64, FOF_FLAGS
	oFSO.CopyFile DeployRoot & "\Boot\x64\Boot\boot.sdi", OutputDir & "\x64\", True
	If oFSO.FileExists(OutputDir & "\x64\" & DESTWIM) Then
		oFSO.DeleteFile OutputDir & "\x64\" & DESTWIM
	End If
	oFSO.GetFile(OutputDir & "\x64\" & SRCWIMx64).Name = DESTWIM
End If

'Cleanup WIM Mount points
strWimCleanup = chrDoubleQuote & System32Dir & "\dism.exe" & chrDoubleQuote & chrSpace & "/cleanup-wim"
comWimCleanup = oShell.Run(strWimCleanup, 1, True)

'Perform File/Folder Cleanup
oFSO.DeleteFolder(UserTempDir & "\WIMs")
oFSO.DeleteFolder(WIMDirx86)
oFSO.DeleteFolder(WIMDirx64)

SuccessMessage = MsgBox("The modified versions of" & chrSpace & vbcrlf & vbcrlf & SRCWIMx86 & vbcrlf & SRCWIMx64 & vbcrlf & vbcrlf & "Can be found in the following location:" & vbCrLf & vbCrLf & chrDoubleQuote & OutputDir & chrDoubleQuote, vbOKOnly, "Modify Generic Windows PE")