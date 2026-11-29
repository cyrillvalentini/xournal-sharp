; Xournal# NSIS installation script for Windows
; Based on windows-setup/xournalpp.nsi of Xournal++ (by the Xournal++ Team).
; Installs next to a regular Xournal++: own folder, registry keys, file type IDs and executable name.

;--------------------------------
; NSIS setup

Unicode true

;--------------------------------
; Includes

!include "MUI2.nsh"
!include x64.nsh
!include "${SCRIPT_DIR}\..\..\..\windows-setup\FileAssociation.nsh"
!include FileFunc.nsh
!include nsDialogs.nsh

; Options for MultiUser plugin
!define MULTIUSER_INSTALLMODE_INSTDIR "XournalSharp"
!define MULTIUSER_INSTALLMODE_INSTDIR_REGISTRY_KEY "Software\XournalSharp"

!define MULTIUSER_EXECUTIONLEVEL Highest ; Mixed-mode installer that can both be per-machine or per-user
!define MULTIUSER_MUI
!define MULTIUSER_INSTALLMODE_COMMANDLINE
!define MULTIUSER_USE_PROGRAMFILES64
!include MultiUser.nsh


;--------------------------------
; Initialization

Function .onInit
	${If} ${RunningX64}
		# 64 bit code
		SetRegView 64
	${Else}
		# 32 bit code
		MessageBox MB_OK "Xournal# requires 64-bit Windows. Sorry!"
		Abort
	${EndIf}

	!insertmacro MULTIUSER_INIT
FunctionEnd

Function un.onInit
	${If} ${RunningX64}
		# 64 bit code
		SetRegView 64
	${Else}
		# 32 bit code
		MessageBox MB_OK "Xournal# requires 64-bit Windows. Sorry!"
		Abort
	${EndIf}

    !insertmacro MULTIUSER_UNINIT
FunctionEnd

; Name and file
Name "Xournal# ${XOURNALPP_VERSION}"
OutFile "${OUTPUT_INSTALLER_FILE}"

;--------------------------------
; Global Variables

Var StartMenuFolder

;--------------------------------
; Interface Settings

!define MUI_ABORTWARNING

;--------------------------------
; Pages
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_LICENSE "${LICENSE_FILE}"
!insertmacro MULTIUSER_PAGE_INSTALLMODE
!insertmacro MUI_PAGE_COMPONENTS
!define MUI_PAGE_CUSTOMFUNCTION_LEAVE OnDirectoryLeave
!insertmacro MUI_PAGE_DIRECTORY

;Start Menu Folder Page Configuration
!define MUI_STARTMENUPAGE_REGISTRY_ROOT "SHCTX"
!define MUI_STARTMENUPAGE_REGISTRY_KEY "Software\XournalSharp"
!define MUI_STARTMENUPAGE_REGISTRY_VALUENAME "StartMenuEntry"
!define MUI_STARTMENUPAGE_DEFAULTFOLDER "Xournal#"

!insertmacro MUI_PAGE_STARTMENU Application $StartMenuFolder

!insertmacro MUI_PAGE_INSTFILES

!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES

;--------------------------------
; Languages

!insertmacro MUI_LANGUAGE "English"

;-------------------------------
; Uninstall previous version

Section "" SecUninstallPrevious
	ReadRegStr $R0 SHCTX "Software\XournalSharp" ""
	${If} $R0 != ""
		DetailPrint "Removing previous version located at $R0"
		ExecWait '"$R0\Uninstall.exe /S"'
	${EndIf}
SectionEnd

;-------------------------------
; File association macros
; see https://docs.microsoft.com/en-us/windows/win32/shell/fa-file-types#registering-a-file-type

!macro SetDefaultExt EXT PROGID
	WriteRegStr SHCTX "Software\Classes\${EXT}" "" "${PROGID}"
!macroend

!macro RegisterExt EXT PROGID
	WriteRegStr SHCTX "Software\Classes\${EXT}\OpenWithProgIds" "${PROGID}" ""
	WriteRegStr SHCTX "Software\Classes\Applications\xournal-sharp.exe\SupportedTypes" "${EXT}" ""
!macroend

!macro AddProgId PROGID CMD DESC
	; Define ProgId. See https://docs.microsoft.com/en-us/windows/win32/shell/fa-progids
	WriteRegStr SHCTX "Software\Classes\${PROGID}" "" "${DESC}"
	WriteRegStr SHCTX "Software\Classes\${PROGID}\DefaultIcon" "" '"${CMD}",0'
	WriteRegStr SHCTX "Software\Classes\${PROGID}\shell" "" "open"
	WriteRegStr SHCTX "Software\Classes\${PROGID}\shell\open\command" "" '"${CMD}" "%1"'
	WriteRegStr SHCTX "Software\Classes\${PROGID}\shell\edit" "" "Edit with Xournal#"
	WriteRegStr SHCTX "Software\Classes\${PROGID}\shell\edit\command" "" '"${CMD}" "%1"'
!macroend

!macro DeleteProgId PROGID
	; See https://docs.microsoft.com/en-us/windows/win32/shell/fa-file-types#deleting-registry-information-during-uninstallation
	DeleteRegKey SHCTX "Software\Classes\${PROGID}"
!macroend

!define SHCNE_ASSOCCHANGED 0x08000000
!define SHCNE_CREATE 0x2
!define SHCNE_DELETE 0x4

!define SHCNF_IDLIST 0x0
!define SHCNF_PATH 0x1
!define SHCNF_FLUSH 0x1000

!macro RefreshShellIconCreate FILEPATH
	DetailPrint "Refreshing shell icon create ${FILEPATH}"
	System::Call 'shell32::SHChangeNotify(i ${SHCNE_CREATE}, i ${SHCNF_FLUSH} | ${SHCNF_PATH}, w "${FILEPATH}", i 0)'
!macroend

!macro RefreshShellIconDelete FILEPATH
	DetailPrint "Refreshing shell icon delete ${FILEPATH}"
	System::Call 'shell32::SHChangeNotify(i ${SHCNE_DELETE}, i ${SHCNF_FLUSH} | ${SHCNF_PATH}, w "${FILEPATH}", i 0)'
!macroend

;-------------------------------
; Installer Sections

Section "Associate .xopp files with Xournal#" SecFileXopp
	!insertmacro SetDefaultExt ".xopp" "XournalSharp.File"
SectionEnd

Section "Associate .xopt files with Xournal#" SecFileXopt
	!insertmacro SetDefaultExt ".xopt" "XournalSharp.Template"
SectionEnd

Section "Associate .xoj files with Xournal#" SecFileXoj
	!insertmacro SetDefaultExt ".xoj" "XournalSharp.Xournal"
SectionEnd

Section /o "Associate .sba files (Saber notes) with Xournal#" SecFileSba
	!insertmacro SetDefaultExt ".sba" "XournalSharp.Saber"
SectionEnd

Function OnDirectoryLeave
    ${IfNot} ${FileExists} "$INSTDIR\*.*"
        Return
    ${EndIf}
        
    ; Initialize Flag: 1 = Empty, 0 = Not Empty
    StrCpy $1 1 
    
    FindFirst $2 $3 "$INSTDIR\*.*"
    
	${If} $2 == ""
		Return
	${EndIf}

    ${Do}
        ${If} $3 != "."
        ${AndIf} $3 != ".."
            StrCpy $1 0
            ${Break}
        ${EndIf}
        ClearErrors
        FindNext $2 $3

        ${If} ${Errors}
            ${Break}
        ${EndIf}
    ${Loop}
    FindClose $2

    ; Check the result
    ${If} $1 == 0
        MessageBox MB_ICONEXCLAMATION|MB_YESNO|MB_DEFBUTTON2 \
        "The folder $INSTDIR is not empty.$\r$\nDo you want to continue using this folder?" \
        IDYES ignore

        Abort
        
        ignore:
    ${EndIf}
FunctionEnd

Function .onVerifyInstDir
    ; Get last component of path
    ${GetFileName} $INSTDIR $0
    
    ${If} $0 != "XournalSharp"
        StrCpy $INSTDIR "$INSTDIR\XournalSharp"
    ${EndIf}
FunctionEnd

Section "Xournal#" SecXournalpp
	; Required
	SectionIn RO

	SetOutPath "$INSTDIR"

	; Files to put into the setup
	File /r ${SETUP_DIR}\*

	; Set install information
	WriteRegStr SHCTX "Software\XournalSharp" "" '"$INSTDIR"'

	; Set program information
	WriteRegStr SHCTX "Software\Classes\Applications\xournal-sharp.exe" "" '"$INSTDIR\bin\xournal-sharp.exe"'
	WriteRegStr SHCTX "Software\Classes\Applications\xournal-sharp.exe" "FriendlyAppName" "Xournal#"
	WriteRegExpandStr SHCTX "Software\Classes\Applications\xournal-sharp.exe" "DefaultIcon" '"$INSTDIR\bin\xournal-sharp.exe",0'
	WriteRegStr SHCTX "Software\Microsoft\Windows\CurrentVersion\App Paths\xournal-sharp.exe" "" '"$INSTDIR\bin\xournal-sharp.exe"'

	; Add file type information
	!insertmacro RegisterExt ".xopp" "XournalSharp.File"
	!insertmacro RegisterExt ".xopt" "XournalSharp.Template"
	!insertmacro RegisterExt ".xoj" "XournalSharp.Xournal"
	!insertmacro RegisterExt ".pdf" "XournalSharp.AnnotatePdf"
	!insertmacro RegisterExt ".sba" "XournalSharp.Saber"
	push $R0
	StrCpy $R0 "$INSTDIR\bin\xournal-sharp.exe"
	!insertmacro AddProgId "XournalSharp.File" "$R0" "Xournal++ file"
	!insertmacro AddProgId "XournalSharp.Template" "$R0" "Xournal++ template file"
	!insertmacro AddProgId "XournalSharp.Xournal" "$R0" "Xournal file"
	!insertmacro AddProgId "XournalSharp.AnnotatePdf" "$R0" "PDF file"
	!insertmacro AddProgId "XournalSharp.Saber" "$R0" "Saber note"
	pop $R0

	; Create uninstaller
	WriteUninstaller "$INSTDIR\Uninstall.exe"
	; Add uninstall entry. See https://docs.microsoft.com/en-us/windows/win32/msi/uninstall-registry-key
	WriteRegStr SHCTX "Software\Microsoft\Windows\CurrentVersion\Uninstall\XournalSharp" "DisplayIcon" '"$INSTDIR\bin\xournal-sharp.exe"'
	WriteRegStr SHCTX "Software\Microsoft\Windows\CurrentVersion\Uninstall\XournalSharp" "DisplayName" "Xournal#"
	WriteRegStr SHCTX "Software\Microsoft\Windows\CurrentVersion\Uninstall\XournalSharp" "DisplayVersion" "${XOURNALPP_VERSION}"
	WriteRegStr SHCTX "Software\Microsoft\Windows\CurrentVersion\Uninstall\XournalSharp" "Publisher" "Cyrill Valentini (based on Xournal++)"
	WriteRegStr SHCTX "Software\Microsoft\Windows\CurrentVersion\Uninstall\XournalSharp" "URLInfoAbout" "https://github.com/cyrillvalentini/xournal-sharp"
	WriteRegStr SHCTX "Software\Microsoft\Windows\CurrentVersion\Uninstall\XournalSharp" "InstallLocation" '"$INSTDIR"'
	WriteRegStr SHCTX "Software\Microsoft\Windows\CurrentVersion\Uninstall\XournalSharp" "UninstallString" '"$INSTDIR\Uninstall.exe"'
	WriteRegDWORD SHCTX "Software\Microsoft\Windows\CurrentVersion\Uninstall\XournalSharp" "NoModify" 1
	WriteRegDWORD SHCTX "Software\Microsoft\Windows\CurrentVersion\Uninstall\XournalSharp" "NoRepair" 1

	!insertmacro MUI_STARTMENU_WRITE_BEGIN Application
		;Create shortcuts
		CreateDirectory "$SMPROGRAMS\$StartMenuFolder"
		CreateShortcut "$SMPROGRAMS\$StartMenuFolder\Xournal#.lnk" '"$INSTDIR\bin\xournal-sharp.exe"'
		CreateShortcut "$SMPROGRAMS\$StartMenuFolder\Uninstall.lnk" '"$INSTDIR\Uninstall.exe"'
		
		!insertmacro RefreshShellIconCreate "$SMPROGRAMS\$StartMenuFolder\Xournal#.lnk"
	!insertmacro MUI_STARTMENU_WRITE_END

	!insertmacro RefreshShellIcons
SectionEnd

;--------------------------------
; Descriptions

; Language strings
LangString DESC_SecXournalpp ${LANG_ENGLISH} "Xournal# executable"
LangString DESC_SecFileXopp ${LANG_ENGLISH} "Open .xopp files with Xournal#"
LangString DESC_SecFileXopt ${LANG_ENGLISH} "Open .xopt files with Xournal#"
LangString DESC_SecFileXoj ${LANG_ENGLISH} "Open .xoj files with Xournal#"
LangString DESC_SecFileSba ${LANG_ENGLISH} "Open .sba files (exported from Saber) with Xournal#"

; Assign language strings to sections
!insertmacro MUI_FUNCTION_DESCRIPTION_BEGIN
	!insertmacro MUI_DESCRIPTION_TEXT ${SecXournalpp} $(DESC_SecXournalpp)
	!insertmacro MUI_DESCRIPTION_TEXT ${SecFileXopp} $(DESC_SecFileXopp)
	!insertmacro MUI_DESCRIPTION_TEXT ${SecFileXopt} $(DESC_SecFileXopt)
	!insertmacro MUI_DESCRIPTION_TEXT ${SecFileXoj} $(DESC_SecFileXoj)
	!insertmacro MUI_DESCRIPTION_TEXT ${SecFileSba} $(DESC_SecFileSba)
!insertmacro MUI_FUNCTION_DESCRIPTION_END

;--------------------------------
; Uninstaller

Section "Uninstall"

	SetRegView 64

	; FIXME: ask if the user wants to uninstall the user or system wide install
	ReadRegStr $0 HKCU "Software\XournalSharp" ""
	${IF} $0 == ""
		SetShellVarContext all
	${ELSE}
		SetShellVarContext current
	${ENDIF}

	; Remove registry keys
	DeleteRegKey SHCTX "Software\XournalSharp"
	DeleteRegKey SHCTX "Software\Classes\Applications\xournal-sharp.exe"
	DeleteRegKey SHCTX "Software\Microsoft\Windows\CurrentVersion\App Paths\xournal-sharp.exe"
	DeleteRegKey SHCTX "Software\Microsoft\Windows\CurrentVersion\Uninstall\XournalSharp"

	!insertmacro DeleteProgId "XournalSharp.File"
	!insertmacro DeleteProgId "XournalSharp.Template"
	!insertmacro DeleteProgId "XournalSharp.Xournal"
	!insertmacro DeleteProgId "XournalSharp.AnnotatePdf"
	!insertmacro DeleteProgId "XournalSharp.Saber"

	; Clean up start menu
	!insertmacro MUI_STARTMENU_GETFOLDER Application $StartMenuFolder
	Delete "$SMPROGRAMS\$StartMenuFolder\Xournal#.lnk"
	Delete "$SMPROGRAMS\$StartMenuFolder\Uninstall.lnk"
	RMDir "$SMPROGRAMS\$StartMenuFolder"

	; Remove files
	RMDir /r "$INSTDIR\bin"
	RMDir /r "$INSTDIR\lib"
	RMDir /r "$INSTDIR\share"
	RMDir /r "$INSTDIR\ui"
	Delete "$INSTDIR\Uninstall.exe"
	RMDir "$INSTDIR"

	!insertmacro RefreshShellIconDelete "$SMPROGRAMS\$StartMenuFolder\Xournal#.lnk"
	!insertmacro RefreshShellIcons
SectionEnd
