#Requires AutoHotkey v2.0
#SingleInstance Force
Persistent

; 대상 창에 클릭이나 키보드 입력이 없으면
; 8분~9분 사이 랜덤 시간 뒤에, 그 창 안쪽 (0, 0)에서
; Shift를 한 번 누르고 왼쪽 클릭을 한 번 합니다.
; F12로 시작 / 중지. 스크립트를 실행하면 트레이에서 대기합니다.
;
; 좌표는 창 안쪽(클라이언트) 기준입니다.
; 제목줄을 포함한 창 테두리 기준이 필요하면 PokeViewer 안의
; CoordMode "Client" 를 "Window" 로 바꾸면 됩니다.

SetTitleMatchMode(2)

class App {
    static Title := "7777106568V0161 - Desktip Viever"
    static Id := "7777106568V0161"
    static MinMs := 8 * 60 * 1000
    static MaxMs := 9 * 60 * 1000

    static Running := false
    static LastInput := 0
    static IdleLimitMs := 0
    static Poking := false
    static WarnedMissing := false
    static WarnedActivate := false
}

$F12:: {
    Toggle()
}

~*LButton::
~*RButton::
~*MButton::
~*XButton1::
~*XButton2:: {
    MarkClick()
}

kbd := InputHook("L0 V I")
kbd.NotifyNonText := true
kbd.KeyOpt("{All}", "N")
kbd.OnKeyDown := OnViewerKey
kbd.OnEnd := RestartHook
kbd.Start()

SetTimer(CheckIdle, 500)
UpdateTip()
TrayTip("트레이에서 대기 중입니다.`nF12로 시작 / 중지", "준비", "Iconi Mute")

Toggle() {
    App.Running := !App.Running
    App.WarnedMissing := false
    App.WarnedActivate := false
    if App.Running {
        ArmTimer()
        TrayTip(
            "무입력 " FormatDuration(App.IdleLimitMs) " 후 동작합니다.`n"
            . "대상 창의 클릭·키 입력만 시간을 초기화합니다.`nF12로 중지",
            "시작",
            "Iconi Mute")
    } else {
        TrayTip("감시를 중지했습니다.`nF12로 다시 시작", "중지", "Iconi Mute")
    }
    UpdateTip()
}

ArmTimer() {
    App.LastInput := A_TickCount
    App.IdleLimitMs := Random(App.MinMs, App.MaxMs)
}

NoteViewerInput() {
    if !App.Running || App.Poking
        return
    ArmTimer()
    UpdateTip()
}

MarkClick() {
    if !App.Running || App.Poking
        return
    MouseGetPos(&mx, &my, &hwnd)
    if IsViewer(hwnd)
        NoteViewerInput()
}

OnViewerKey(ih, vk, sc) {
    if !App.Running || App.Poking
        return
    if (vk = 0x7B) ; F12는 시작/중지 키
        return
    if IsViewer(WinExist("A"))
        NoteViewerInput()
}

RestartHook(ih) {
    SetTimer(() => ih.Start(), -10)
}

FindViewer() {
    if hwnd := WinExist(App.Title)
        return hwnd
    return WinExist(App.Id)
}

IsViewer(hwnd) {
    viewer := FindViewer()
    if !(viewer && hwnd)
        return false
    if (hwnd = viewer)
        return true
    root := DllCall("GetAncestor", "Ptr", hwnd, "UInt", 2, "Ptr")
    if (root = viewer)
        return true
    owner := DllCall("GetAncestor", "Ptr", hwnd, "UInt", 3, "Ptr")
    return owner = viewer
}

CheckIdle() {
    UpdateTip()
    if !App.Running || App.Poking
        return
    if (A_TickCount - App.LastInput) < App.IdleLimitMs
        return
    PokeViewer()
}

PokeViewer() {
    App.Poking := true
    originX := 0
    originY := 0
    savedMouse := false
    mouseMoved := false
    prev := 0
    try {
        hwnd := FindViewer()
        if !hwnd {
            if !App.WarnedMissing {
                App.WarnedMissing := true
                TrayTip(
                    "대상 창을 찾지 못했습니다.`n제목을 확인하세요.`n" App.Title,
                    "창 없음",
                    "Icon!")
            }
            return
        }

        prev := WinExist("A")
        CoordMode("Mouse", "Screen")
        MouseGetPos(&originX, &originY)
        savedMouse := true

        if !ActivateViewer(hwnd)
            return

        ; 창 안쪽 좌상단. 제목줄 포함 좌표는 "Window".
        CoordMode("Mouse", "Client")
        MouseMove(0, 0, 0)
        mouseMoved := true
        Sleep(30)
        SendEvent("{LShift}")
        Sleep(50)
        SendEvent("{Click 0 0}")
        Sleep(200)

        RestoreMouse(originX, originY)
        mouseMoved := false
        RestoreFocus(prev, hwnd)

        App.WarnedMissing := false
        App.WarnedActivate := false
        ArmTimer()
        TrayTip(
            "좌표 (0, 0)에 Shift 1회, 클릭 1회를 보냈습니다.`n다음 기준 "
            . FormatDuration(App.IdleLimitMs),
            "동작",
            "Iconi Mute")
    } finally {
        if mouseMoved && savedMouse
            RestoreMouse(originX, originY)
        App.Poking := false
        UpdateTip()
    }
}

ActivateViewer(hwnd) {
    WinActivate(hwnd)
    if WinWaitActive(hwnd, , 1) {
        Sleep(80)
        return true
    }
    if !App.WarnedActivate {
        App.WarnedActivate := true
        TrayTip("대상 창을 앞으로 가져오지 못했습니다.", "창", "Icon!")
    }
    return false
}

RestoreMouse(x, y) {
    CoordMode("Mouse", "Screen")
    MouseMove(x, y, 0)
}

RestoreFocus(prev, hwnd) {
    if prev && (prev != hwnd) && WinExist(prev) && WinActive(hwnd)
        WinActivate(prev)
}

UpdateTip() {
    if !App.Running {
        A_IconTip := "중지 · F12로 시작"
        return
    }
    remain := App.IdleLimitMs - (A_TickCount - App.LastInput)
    if (remain < 0)
        remain := 0
    A_IconTip := "실행 중 · 다음 동작까지 " FormatDuration(remain)
}

FormatDuration(ms) {
    if (ms < 0)
        ms := 0
    total := ms // 1000
    minutes := total // 60
    seconds := Mod(total, 60)
    return minutes "분 " seconds "초"
}
