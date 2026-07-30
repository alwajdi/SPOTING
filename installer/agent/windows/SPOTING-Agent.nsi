Unicode true
RequestExecutionLevel admin

!include "MUI2.nsh"
!include "LogicLib.nsh"
!include "nsDialogs.nsh"
!include "x64.nsh"
!include "WordFunc.nsh"

!insertmacro VersionCompare

!define APP_NAME "SPOTING Agent"
!define SERVICE_NAME "spoting-agent"
!define COMPANY_NAME "SPOTING"
!define APP_EXE "spoting-agent.exe"
!define REG_UNINSTALL "Software\Microsoft\Windows\CurrentVersion\Uninstall\SPOTING Agent"

!ifndef SETUP_OUTPUT
!define SETUP_OUTPUT "SPOTING-Agent-Setup.exe"
!endif

Name "${APP_NAME}"
OutFile "${SETUP_OUTPUT}"
InstallDir "$PROGRAMFILES64\SPOTING Agent"
InstallDirRegKey HKLM "Software\SPOTING Agent" "InstallDir"
BrandingText "${APP_NAME}"

Var BackendUrl
Var TapakId
Var BackendUrlText
Var TapakIdText
Var DataDir
Var QueueDir
Var LogDir
Var ConfigPath

!insertmacro MUI_PAGE_WELCOME
Page custom ConfigPageCreate ConfigPageLeave
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES

!insertmacro MUI_LANGUAGE "English"

Function .onInit
  ${IfNot} ${RunningX64}
    MessageBox MB_ICONSTOP "SPOTING Agent supports 64-bit Windows only."
    Abort
  ${EndIf}

  SetRegView 64
  StrCpy $BackendUrl "http://SERVER:8000"
  StrCpy $TapakId "1"
FunctionEnd

Function ConfigPageCreate
  nsDialogs::Create 1018
  Pop $0

  ${If} $0 == error
    Abort
  ${EndIf}

  ${NSD_CreateLabel} 0 0 100% 24u "Enter the central SPOTING backend URL and tapak ID for this agent."
  Pop $0

  ${NSD_CreateLabel} 0 34u 100% 12u "Backend URL"
  Pop $0
  ${NSD_CreateText} 0 50u 100% 12u "$BackendUrl"
  Pop $BackendUrlText

  ${NSD_CreateLabel} 0 76u 100% 12u "Tapak ID"
  Pop $0
  ${NSD_CreateText} 0 92u 100% 12u "$TapakId"
  Pop $TapakIdText

  nsDialogs::Show
FunctionEnd

Function ConfigPageLeave
  ${NSD_GetText} $BackendUrlText $BackendUrl
  ${NSD_GetText} $TapakIdText $TapakId

  ${If} $BackendUrl == ""
    MessageBox MB_ICONEXCLAMATION "Backend URL is required."
    Abort
  ${EndIf}

  ${If} $TapakId == ""
    MessageBox MB_ICONEXCLAMATION "Tapak ID is required."
    Abort
  ${EndIf}
FunctionEnd

Function IsPythonAvailable
  SetRegView 64

  ClearErrors
  ReadRegStr $0 HKLM "Software\Python\PythonCore\3.13\InstallPath" ""
  ${IfNot} ${Errors}
    Push "1"
    Return
  ${EndIf}
  ClearErrors
  ReadRegStr $0 HKCU "Software\Python\PythonCore\3.13\InstallPath" ""
  ${IfNot} ${Errors}
    Push "1"
    Return
  ${EndIf}

  ClearErrors
  ReadRegStr $0 HKLM "Software\Python\PythonCore\3.12\InstallPath" ""
  ${IfNot} ${Errors}
    Push "1"
    Return
  ${EndIf}
  ClearErrors
  ReadRegStr $0 HKCU "Software\Python\PythonCore\3.12\InstallPath" ""
  ${IfNot} ${Errors}
    Push "1"
    Return
  ${EndIf}

  ClearErrors
  ReadRegStr $0 HKLM "Software\Python\PythonCore\3.11\InstallPath" ""
  ${IfNot} ${Errors}
    Push "1"
    Return
  ${EndIf}
  ClearErrors
  ReadRegStr $0 HKCU "Software\Python\PythonCore\3.11\InstallPath" ""
  ${IfNot} ${Errors}
    Push "1"
    Return
  ${EndIf}

  ClearErrors
  ReadRegStr $0 HKLM "Software\Python\PythonCore\3.10\InstallPath" ""
  ${IfNot} ${Errors}
    Push "1"
    Return
  ${EndIf}
  ClearErrors
  ReadRegStr $0 HKCU "Software\Python\PythonCore\3.10\InstallPath" ""
  ${IfNot} ${Errors}
    Push "1"
    Return
  ${EndIf}

  ClearErrors
  ReadRegStr $0 HKLM "Software\Python\PythonCore\3.9\InstallPath" ""
  ${IfNot} ${Errors}
    Push "1"
    Return
  ${EndIf}
  ClearErrors
  ReadRegStr $0 HKCU "Software\Python\PythonCore\3.9\InstallPath" ""
  ${IfNot} ${Errors}
    Push "1"
    Return
  ${EndIf}

  ClearErrors
  ReadRegStr $0 HKLM "Software\Python\PythonCore\3.8" "SysVersion"
  ${IfNot} ${Errors}
    ${VersionCompare} "$0" "3.8.10" $1
    ${If} $1 != 2
      Push "1"
      Return
    ${EndIf}
  ${EndIf}
  ClearErrors
  ReadRegStr $0 HKCU "Software\Python\PythonCore\3.8" "SysVersion"
  ${IfNot} ${Errors}
    ${VersionCompare} "$0" "3.8.10" $1
    ${If} $1 != 2
      Push "1"
      Return
    ${EndIf}
  ${EndIf}

  Push "0"
FunctionEnd

Function EnsurePython
  Call IsPythonAvailable
  Pop $0
  ${If} $0 == "1"
    Return
  ${EndIf}

  IfFileExists "$PLUGINSDIR\python-3.8.10-amd64.exe" 0 python_missing

  DetailPrint "Installing bundled Python 3.8.10 x64..."
  ExecWait '"$PLUGINSDIR\python-3.8.10-amd64.exe" /quiet InstallAllUsers=1 PrependPath=0 Include_launcher=1 Include_pip=1 Include_test=0 Shortcuts=0' $0
  ${If} $0 != 0
    MessageBox MB_ICONSTOP "Bundled Python installer failed with exit code $0."
    Abort
  ${EndIf}

  Call IsPythonAvailable
  Pop $0
  ${If} $0 != "1"
    MessageBox MB_ICONSTOP "Python 3.8.10 or newer was not detected after installation."
    Abort
  ${EndIf}

  Return

  python_missing:
    MessageBox MB_ICONSTOP "Python 3.8.10 or newer is required. Add python-3.8.10-amd64.exe to the setup package or install Python first."
    Abort
FunctionEnd

Section "Install"
  SetShellVarContext all

  SetRegView 64
  SetOutPath "$PLUGINSDIR"
  File /nonfatal "python-3.8.10-amd64.exe"
  Call EnsurePython

  StrCpy $DataDir "$APPDATA\SPOTING Agent"
  StrCpy $QueueDir "$DataDir\queue"
  StrCpy $LogDir "$DataDir\logs"
  StrCpy $ConfigPath "$DataDir\config.json"

  SetOutPath "$INSTDIR"
  File "spoting-agent.exe"

  CreateDirectory "$DataDir"
  CreateDirectory "$QueueDir"
  CreateDirectory "$LogDir"

  FileOpen $0 "$ConfigPath" w
  FileWrite $0 "{$\r$\n"
  FileWrite $0 '  "backend_url": "$BackendUrl",$\r$\n'
  FileWrite $0 '  "tapak_id": $TapakId,$\r$\n'
  FileWrite $0 '  "log_file": "spoting-agent.log",$\r$\n'
  FileWrite $0 '  "log_max_bytes": 5242880,$\r$\n'
  FileWrite $0 '  "log_backup_count": 5,$\r$\n'
  FileWrite $0 '  "poll_interval_seconds": 10,$\r$\n'
  FileWrite $0 '  "upload_retry_seconds": 30,$\r$\n'
  FileWrite $0 '  "log_level": "INFO"$\r$\n'
  FileWrite $0 "}$\r$\n"
  FileClose $0

  ExecWait '"$SYSDIR\sc.exe" stop ${SERVICE_NAME}'
  ExecWait '"$SYSDIR\sc.exe" delete ${SERVICE_NAME}'
  Sleep 2000

  ExecWait '"$SYSDIR\sc.exe" create ${SERVICE_NAME} binPath= "\"$INSTDIR\${APP_EXE}\" --config \"$ConfigPath\"" start= auto DisplayName= "${APP_NAME}"'
  ExecWait '"$SYSDIR\sc.exe" description ${SERVICE_NAME} "SPOTING host scanning agent"'
  ExecWait '"$SYSDIR\sc.exe" failure ${SERVICE_NAME} reset= 86400 actions= restart/60000/restart/60000/restart/300000'
  ExecWait '"$SYSDIR\sc.exe" start ${SERVICE_NAME}'

  WriteRegStr HKLM "Software\SPOTING Agent" "InstallDir" "$INSTDIR"
  WriteRegStr HKLM "Software\SPOTING Agent" "ConfigPath" "$ConfigPath"

  WriteUninstaller "$INSTDIR\uninstall.exe"
  WriteRegStr HKLM "${REG_UNINSTALL}" "DisplayName" "${APP_NAME}"
  WriteRegStr HKLM "${REG_UNINSTALL}" "UninstallString" '"$INSTDIR\uninstall.exe"'
  WriteRegStr HKLM "${REG_UNINSTALL}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKLM "${REG_UNINSTALL}" "Publisher" "${COMPANY_NAME}"
  WriteRegDWORD HKLM "${REG_UNINSTALL}" "NoModify" 1
  WriteRegDWORD HKLM "${REG_UNINSTALL}" "NoRepair" 1
SectionEnd

Section "Uninstall"
  SetShellVarContext all

  ExecWait '"$SYSDIR\sc.exe" stop ${SERVICE_NAME}'
  ExecWait '"$SYSDIR\sc.exe" delete ${SERVICE_NAME}'
  Sleep 2000

  Delete "$INSTDIR\${APP_EXE}"
  Delete "$INSTDIR\uninstall.exe"
  RMDir "$INSTDIR"

  DeleteRegKey HKLM "${REG_UNINSTALL}"
  DeleteRegKey HKLM "Software\SPOTING Agent"

  MessageBox MB_OK "SPOTING Agent was uninstalled. Config, logs, and queued uploads were preserved in $APPDATA\SPOTING Agent."
SectionEnd
