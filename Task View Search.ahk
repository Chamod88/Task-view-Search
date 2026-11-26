#Requires AutoHotkey v2.0
#SingleInstance Force

; ==============================================================================
; Task View Search - Floating Search Overlay for Windows Task View
; Detects when Task View (Win+Tab or 3-finger swipe up) is open.
; ==============================================================================

global gTVS := 0
global gTaskViewOpen := false

SetTimer(CheckTaskView, 100)

CheckTaskView() {
    global gTVS, gTaskViewOpen
    isOpen := IsTaskViewActive()

    if (isOpen && !gTaskViewOpen) {
        gTaskViewOpen := true
        ShowTVS()
    } else if (!isOpen && gTaskViewOpen) {
        ; Check if our own GUI currently has focus
        if (gTVS && WinActive("ahk_id " gTVS.Hwnd))
            return
        gTaskViewOpen := false
        CloseTVS()
    }
}

IsTaskViewActive() {
    return WinActive("ahk_class MultitaskingViewFrame")
        || WinExist("ahk_class MultitaskingViewFrame")
        || (WinActive("ahk_class Windows.UI.Core.CoreWindow") && WinGetTitle("A") = "Task View")
}

; In case user starts typing directly in Task View
#HotIf IsTaskViewActive()
~a::
~b::
~c::
~d::
~e::
~f::
~g::
~h::
~i::
~j::
~k::
~l::
~m::
~n::
~o::
~p::
~q::
~r::
~s::
~t::
~u::
~v::
~w::
~x::
~y::
~z::
~1::
~2::
~3::
~4::
~5::
~6::
~7::
~8::
~9::
~0:: {
    global gTVS
    if (!gTVS || !WinExist("ahk_id " gTVS.Hwnd))
        ShowTVS()
}
#HotIf

ShowTVS() {
    global gTVS
    if (gTVS && WinExist("ahk_id " gTVS.Hwnd))
        return

    windows := GetSwitchableWindows()

    g := Gui("-Caption +AlwaysOnTop +ToolWindow", "Task View Search")
    g.BackColor := "101010"
    g.MarginX := 16
    g.MarginY := 14

    ; Top search input
    g.SetFont("s11 cFFFFFF Norm", "Segoe UI")
    editSearch := g.Add("Edit", "w560 Center -E0x200 Background1C1C1C cFFFFFF", "")

    ; Results List
    g.SetFont("s10 cEAEAEA Norm", "Segoe UI")
    lv := g.Add("ListView", "w560 r7 -Hdr -Multi -E0x200 Background101010 cFFFFFF +LV0x10000", ["#", "Window", "Desktop"])
    lv.ModifyCol(1, 40)
    lv.ModifyCol(2, 410)
    lv.ModifyCol(3, 105)

    il := BuildWindowImageList(windows)
    lv.SetImageList(il, 1) ; 1 = small icon

    gTVS := {
        Hwnd: g.Hwnd,
        Gui: g,
        Edit: editSearch,
        LV: lv,
        IL: il,
        Windows: windows,
        Filtered: [],
        OpenedAt: A_TickCount
    }

    PopulateList("")

    editSearch.OnEvent("Change", (*) => PopulateList(editSearch.Value))
    lv.OnEvent("DoubleClick", (*) => ActivateSelected())
    g.OnEvent("Escape", CloseTVS)
    g.OnEvent("Close", CloseTVS)

    ApplyAcrylicStyle(g.Hwnd)

    ; Position near top-center of screen over Task View
    screenWidth := A_ScreenWidth
    posX := (screenWidth - 592) // 2
    posY := 110
    g.Show("x" posX " y" posY " AutoSize")

    try WinActivate("ahk_id " g.Hwnd)
    try editSearch.Focus()

    OnMessage(0x0100, OnWmKeyDown)
}

PopulateList(query) {
    global gTVS
    if !gTVS
        return

    filtered := []
    terms := []
    for part in StrSplit(Trim(StrLower(query)), " ") {
        if (part != "")
            terms.Push(part)
    }

    lv := gTVS.LV
    lv.Opt("-Redraw")
    lv.Delete()

    for win in gTVS.Windows {
        haystack := StrLower(win.Title " " win.Process " " win.Path)
        matched := true
        for term in terms {
            if !InStr(haystack, term) {
                matched := false
                break
            }
        }
        if matched {
            filtered.Push(win)
            idx := filtered.Length
            badge := (idx <= 9) ? "[" idx "]" : ""
            deskText := win.OnCurrent ? "Current" : "Desktop 2+"
            lv.Add("Icon" win.IconIndex, badge, win.Title "  (" win.Process ")", deskText)
        }
    }

    gTVS.Filtered := filtered
    if (filtered.Length > 0)
        lv.Modify(1, "Select Focus")
    lv.Opt("+Redraw")
}

ActivateRow(rowNum) {
    global gTVS
    if (!gTVS || rowNum < 1 || rowNum > gTVS.Filtered.Length)
        return
    targetWin := gTVS.Filtered[rowNum]
    CloseTVS()
    ActivateAcrossDesktops(targetWin.Hwnd)
}

ActivateSelected(*) {
    global gTVS
    if !gTVS
        return
    row := gTVS.LV.GetNext(0, "F")
    if (row = 0 && gTVS.Filtered.Length > 0)
        row := 1
    ActivateRow(row)
}

OnWmKeyDown(wParam, lParam, msg, hwnd) {
    global gTVS
    if (!gTVS || !WinActive("ahk_id " gTVS.Hwnd))
        return

    ; Enter -> switch to selected
    if (wParam = 0x0D) {
        ActivateSelected()
        return 0
    }
    ; Escape -> close
    if (wParam = 0x1B) {
        CloseTVS()
        return 0
    }
    ; Up / Down -> navigate matches
    if (wParam = 0x26 || wParam = 0x28) {
        lv := gTVS.LV
        count := lv.GetCount()
        if (count = 0)
            return 0
        cur := lv.GetNext(0, "F")
        if (cur = 0)
            cur := 1
        next := (wParam = 0x28) ? Min(count, cur + 1) : Max(1, cur - 1)
        lv.Modify(cur, "-Select -Focus")
        lv.Modify(next, "Select Focus Vis")
        return 0
    }
    ; Numbers 1-9 -> instant switch to that slot
    num := 0
    if (wParam >= 0x31 && wParam <= 0x39)
        num := wParam - 0x30
    else if (wParam >= 0x61 && wParam <= 0x69)
        num := wParam - 0x60

    if (num > 0 && !GetKeyState("Ctrl", "P") && !GetKeyState("Alt", "P") && num <= gTVS.Filtered.Length) {
        ActivateRow(num)
        return 0
    }
}

CloseTVS(*) {
    global gTVS, gTaskViewOpen
    if !gTVS
        return
    OnMessage(0x0100, OnWmKeyDown, 0)
    try gTVS.Gui.Destroy()
    try IL_Destroy(gTVS.IL)
    gTVS := 0
    gTaskViewOpen := false
}

GetSwitchableWindows() {
    prevDHW := A_DetectHiddenWindows
    DetectHiddenWindows(true)

    result := []
    for hwnd in WinGetList() {
        title := ""
        try title := WinGetTitle(hwnd)
        if (title = "")
            continue

        style := 0
        exStyle := 0
        cls := ""
        try {
            style := WinGetStyle(hwnd)
            exStyle := WinGetExStyle(hwnd)
            cls := WinGetClass(hwnd)
        } catch {
            continue
        }

        cloaked := 0
        DllCall("dwmapi\DwmGetWindowAttribute", "Ptr", hwnd, "UInt", 14, "Int*", &cloaked, "UInt", 4)
        if (cloaked & 1 || cloaked & 4)
            continue

        if (!(style & 0x10000000) && !(cloaked & 2))
            continue
        if ((exStyle & 0x80) && !(exStyle & 0x40000))
            continue
        if (exStyle & 0x08000000)
            continue
        if (cls = "Progman" || cls = "Shell_TrayWnd" || cls = "Shell_SecondaryTrayWnd" || cls = "Windows.UI.Core.CoreWindow" || cls = "MultitaskingViewFrame")
            continue
        if (InStr(title, "Task View Search") && cls = "AutoHotkeyGUI")
            continue

        owner := DllCall("GetWindow", "Ptr", hwnd, "UInt", 4, "Ptr") ; GW_OWNER
        if (owner != 0 && !(exStyle & 0x40000))
            continue

        proc := ""
        procPath := ""
        try {
            proc := WinGetProcessName(hwnd)
            procPath := WinGetProcessPath(hwnd)
        }
        proc := RegExReplace(proc, "\.exe$", "")
        onCurr := IsWindowOnCurrentDesktop(hwnd)
        result.Push({Hwnd: hwnd, Title: title, Process: proc, Path: procPath, OnCurrent: onCurr, IconIndex: 1})
    }
    DetectHiddenWindows(prevDHW)
    return result
}

BuildWindowImageList(windows) {
    il := IL_Create(Max(windows.Length, 1), 2, 0)
    defaultIcon := DllCall("LoadIcon", "Ptr", 0, "Ptr", 32512, "Ptr")
    for i, win in windows {
        hIcon := GetWindowIcon(win.Hwnd, win.Path)
        idx := 0
        if hIcon
            idx := IL_Add(il, "HICON:" hIcon)
        if (idx = 0 && defaultIcon)
            idx := IL_Add(il, "HICON:" defaultIcon)
        win.IconIndex := (idx > 0) ? idx : 1
    }
    return il
}

GetWindowIcon(hwnd, procPath) {
    hIcon := 0
    for iconType in [2, 0, 1] {
        res := 0
        if DllCall("SendMessageTimeout", "Ptr", hwnd, "UInt", 0x007F, "Ptr", iconType, "Ptr", 0, "UInt", 2, "UInt", 40, "Ptr*", &res) && res {
            hIcon := res
            break
        }
    }
    if !hIcon
        hIcon := DllCall("GetClassLongPtr", "Ptr", hwnd, "Int", -34, "Ptr")
    if !hIcon
        hIcon := DllCall("GetClassLongPtr", "Ptr", hwnd, "Int", -14, "Ptr")
    if (!hIcon && procPath != "" && FileExist(procPath)) {
        shfi := Buffer(A_PtrSize + 688, 0)
        if DllCall("shell32\SHGetFileInfoW", "WStr", procPath, "UInt", 0, "Ptr", shfi, "UInt", shfi.Size, "UInt", 0x101, "Ptr")
            hIcon := NumGet(shfi, 0, "Ptr")
    }
    return hIcon
}

ApplyAcrylicStyle(hwnd) {
    try {
        margins := Buffer(16, 0)
        NumPut("Int", -1, "Int", -1, "Int", -1, "Int", -1, margins)
        DllCall("dwmapi\DwmExtendFrameIntoClientArea", "Ptr", hwnd, "Ptr", margins)

        dark := 1
        DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "UInt", 20, "Int*", &dark, "UInt", 4)

        if (VerCompare(A_OSVersion, "10.0.22000") >= 0) {
            corner := 2 ; DWMWCP_ROUND
            backdrop := 3 ; DWMSBT_TRANSIENTWINDOW (Acrylic)
            DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "UInt", 33, "Int*", &corner, "UInt", 4)
            DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "UInt", 38, "Int*", &backdrop, "UInt", 4)
        }

        SetAcrylicBlur(hwnd, 0x121212, 185)
        WinSetTransparent(235, "ahk_id " hwnd)
    }
}

SetAcrylicBlur(hwnd, color := 0x121212, alpha := 185) {
    try {
        accentColor := ((alpha & 0xFF) << 24) | ((color & 0xFF) << 16) | (color & 0xFF00) | ((color >> 16) & 0xFF)
        pad := (A_PtrSize == 8) ? 4 : 0
        accentPolicy := Buffer(16, 0)
        NumPut("Int", 4, accentPolicy, 0)
        NumPut("Int", 2, accentPolicy, 4)
        NumPut("UInt", accentColor, accentPolicy, 8)
        NumPut("Int", 0, accentPolicy, 12)

        winCompDataSize := 4 + pad + A_PtrSize + 4 + pad
        winCompData := Buffer(winCompDataSize, 0)
        NumPut("Int", 19, winCompData, 0)
        NumPut("Ptr", accentPolicy.Ptr, winCompData, 4 + pad)
        NumPut("UInt", 16, winCompData, 4 + pad + A_PtrSize)
        DllCall("user32\SetWindowCompositionAttribute", "Ptr", hwnd, "Ptr", winCompData.Ptr)
    }
}

IsWindowOnCurrentDesktop(hwnd) {
    cloaked := 0
    DllCall("dwmapi\DwmGetWindowAttribute", "Ptr", hwnd, "UInt", 14, "Int*", &cloaked, "UInt", 4)
    if (cloaked & 2)
        return false

    static CLSID_VDM := "{AA509086-5CA9-4C25-8F95-589D3C07B48A}"
    static IID_IVDM  := "{A5CD92FF-29BE-454C-8D04-D82879FB3F1B}"
    try {
        vdm := ComObject(CLSID_VDM, IID_IVDM)
        onCurrent := 0
        hr := ComCall(3, vdm, "Ptr", hwnd, "Int*", &onCurrent, "Int")
        return (hr = 0) ? (onCurrent != 0) : true
    } catch {
        return true
    }
}

ActivateAcrossDesktops(hwnd) {
    if !WinExist("ahk_id " hwnd)
        return

    if (WinGetMinMax("ahk_id " hwnd) = -1)
        DllCall("ShowWindow", "Ptr", hwnd, "Int", 9)

    DllCall("user32\AllowSetForegroundWindow", "Int", -1)
    DllCall("SwitchToThisWindow", "Ptr", hwnd, "Int", 1)
    Sleep(50)
    try WinActivate("ahk_id " hwnd)
}
