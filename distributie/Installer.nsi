Unicode true
ManifestDPIAware true
RequestExecutionLevel user
SetCompressor zlib

!include "MUI2.nsh"
!include "x64.nsh"

!define GAME "Harap-Alb — Drumul încercărilor"
!define PUBLISHER "Filament Studios"
!define UNINSTALL_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\FilamentHarapAlb"

Name "${GAME}"
Caption "${GAME} — instalare"
OutFile "${OUTPUT_FILE}"
InstallDir "$LOCALAPPDATA\Filament Studios\Harap-Alb"
VIProductVersion "${GAME_VERSION}.0"
VIAddVersionKey /LANG=1048 "ProductName" "${GAME}"
VIAddVersionKey /LANG=1048 "CompanyName" "${PUBLISHER}"
VIAddVersionKey /LANG=1048 "FileDescription" "Instalator Harap-Alb pentru Windows x64"
VIAddVersionKey /LANG=1048 "FileVersion" "${GAME_VERSION}"
VIAddVersionKey /LANG=1048 "ProductVersion" "${GAME_VERSION}"
VIAddVersionKey /LANG=1048 "LegalCopyright" "Filament Studios"

!define MUI_ABORTWARNING
!define MUI_ICON "${__FILEDIR__}\Filament.ico"
!define MUI_UNICON "${__FILEDIR__}\Filament.ico"
!define MUI_FINISHPAGE_RUN "$INSTDIR\Harap-Alb.exe"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "Romanian"

Function .onInit
  ${IfNot} ${RunningX64}
    MessageBox MB_ICONSTOP "Jocul necesită Windows x64." /SD IDOK
    SetErrorLevel 1
    Quit
  ${EndIf}
FunctionEnd

Section
  SetShellVarContext current
  SetOutPath "$INSTDIR"
  File "${PAYLOAD}\Harap-Alb.exe"
  File "${PAYLOAD}\Pornire.md"
  File "${PAYLOAD}\CREDITS.md"
  File "${PAYLOAD}\Godot-LICENSE.txt"
  File "${PAYLOAD}\Godot-COPYRIGHT.txt"
  File "${__FILEDIR__}\Filament.ico"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortcut "$SMPROGRAMS\Harap-Alb.lnk" "$INSTDIR\Harap-Alb.exe" "" "$INSTDIR\Filament.ico"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayName" "${GAME}"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "Publisher" "${PUBLISHER}"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayVersion" "${GAME_VERSION}"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayIcon" "$INSTDIR\Filament.ico,0"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "UninstallString" '$\"$INSTDIR\Uninstall.exe$\"'
  WriteRegStr HKCU "${UNINSTALL_KEY}" "QuietUninstallString" '$\"$INSTDIR\Uninstall.exe$\" /S'
  WriteRegDWORD HKCU "${UNINSTALL_KEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNINSTALL_KEY}" "NoRepair" 1
SectionEnd

Section "Uninstall"
  SetShellVarContext current
  SetOutPath "$TEMP"
  ClearErrors
  Delete "$INSTDIR\Harap-Alb.exe"
  IfErrors locked
  Delete "$INSTDIR\Pornire.md"
  Delete "$INSTDIR\CREDITS.md"
  Delete "$INSTDIR\Godot-LICENSE.txt"
  Delete "$INSTDIR\Godot-COPYRIGHT.txt"
  Delete "$INSTDIR\Filament.ico"
  Delete "$INSTDIR\Uninstall.exe"
  Delete "$SMPROGRAMS\Harap-Alb.lnk"
  DeleteRegKey HKCU "${UNINSTALL_KEY}"
  RMDir "$INSTDIR"
  Goto done
locked:
  MessageBox MB_ICONSTOP "Închide jocul înainte de dezinstalare." /SD IDOK
  SetErrorLevel 1
  Abort
done:
SectionEnd
