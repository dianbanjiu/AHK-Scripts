#Requires AutoHotkey v2.0
#SingleInstance Force
; 设置应用程序图标
TraySetIcon("alttab.ico")


; 全局变量
windowList := []
filteredList := []
mainGui := ""
searchEdit := ""
listBox := ""
isGuiOpen := false
selectedIndex := 1
currentFilterProcess := ""  ; 当前筛选的进程名

; DPI和屏幕相关变量
dpiScale := 1.0
screenWidth := 0
screenHeight := 0
guiWidth := 500
guiHeight := 370

; 初始化DPI和屏幕信息
InitializeDPIAndScreen()

; 接管Alt+Tab热键
LAlt & Tab:: ShowWindowSwitcher()

; 初始化DPI和屏幕信息
InitializeDPIAndScreen() {
    global dpiScale, screenWidth, screenHeight, guiWidth, guiHeight

    ; 获取屏幕分辨率
    screenWidth := A_ScreenWidth
    screenHeight := A_ScreenHeight

    ; 简化的DPI检测 - 基于屏幕分辨率估算合适的缩放
    if (screenWidth >= 3840) {
        ; 4K显示器，使用1.5倍缩放
        dpiScale := 1.5
    } else if (screenWidth >= 2560) {
        ; 2K显示器，使用1.25倍缩放
        dpiScale := 1.25
    } else {
        ; 1080p及以下，使用标准缩放
        dpiScale := 1.0
    }

    ; 根据缩放调整GUI尺寸
    guiWidth := Round(500 * dpiScale)
    guiHeight := Round(370 * dpiScale)

    ; 限制最小和最大尺寸
    if (guiWidth < 400)
        guiWidth := 400
    if (guiWidth > screenWidth * 0.8)
        guiWidth := Round(screenWidth * 0.8)

    if (guiHeight < 300)
        guiHeight := 300
    if (guiHeight > screenHeight * 0.8)
        guiHeight := Round(screenHeight * 0.8)
}

; 主函数：显示窗口切换器
ShowWindowSwitcher() {
    global isGuiOpen, mainGui, searchEdit, listBox, selectedIndex, windowList, filteredList

    if (isGuiOpen) {
        NavigateNext()
        return
    }

    ; 获取窗口列表
    GetWindowList()

    ; 创建GUI界面
    CreateGUI()

    ; 计算居中位置
    centerX := (screenWidth - guiWidth) // 2
    centerY := (screenHeight - guiHeight) // 2

    ; 显示GUI并居中
    mainGui.Show("w" . guiWidth . " h" . guiHeight . " x" . centerX . " y" . centerY)

    ; 设置焦点到搜索框
    searchEdit.Focus()

    ; 切换到英文输入法
    Send("!{Shift}")

    ; 启用热键
    EnableHotkeys()

    ; 开始监控窗口焦点（移除Alt键释放监控）
    SetTimer(CheckWindowFocus, 100)

    isGuiOpen := true
}

; 获取所有可见窗口列表
GetWindowList() {
    global windowList, filteredList
    windowList := []

    ; 获取当前活动窗口
    currentHwnd := WinGetID("A")

    ; 获取所有窗口
    windows := WinGetList()

    ; 先添加当前窗口
    currentWindow := ""
    otherWindows := []

    for hwnd in windows {
        ; 跳过不可见窗口
        if !(WinGetStyle(hwnd) & 0x10000000)
            continue

        ; 跳过最小化窗口
        if (WinGetMinMax(hwnd) == -1)
            continue

        ; 获取窗口信息
        title := WinGetTitle(hwnd)
        process := WinGetProcessName(hwnd)

        ; 过滤系统窗口和空标题
        if (title == "" || IsSystemWindow(title, process))
            continue

        windowInfo := {
            hwnd: hwnd,
            title: title,
            process: process
        }

        ; 分类当前窗口和其他窗口
        if (hwnd == currentHwnd) {
            currentWindow := windowInfo
        } else {
            otherWindows.Push(windowInfo)
        }
    }

    ; 重新排列窗口列表：当前窗口放在第一位，其他窗口按原顺序
    if (currentWindow != "") {
        windowList.Push(currentWindow)
    }
    for window in otherWindows {
        windowList.Push(window)
    }

    ; 初始化过滤列表
    filteredList := windowList.Clone()
}

; 判断是否为系统窗口
IsSystemWindow(title, process) {
    systemProcesses := ["dwm.exe", "winlogon.exe", "csrss.exe", "explorer.exe"]
    systemTitles := ["Program Manager", "Desktop Window Manager", "Windows Input Experience"]

    for sysProcess in systemProcesses {
        if (process == sysProcess && title == "")
            return true
    }

    for sysTitle in systemTitles {
        if (InStr(title, sysTitle))
            return true
    }

    return false
}

; 创建GUI界面
CreateGUI() {
    global mainGui, searchEdit, listBox, filteredList, selectedIndex, dpiScale, guiWidth, guiHeight

    ; 计算DPI缩放后的控件尺寸
    margin := Round(10 * dpiScale)
    searchLabelWidth := Round(50 * dpiScale)
    searchLabelHeight := Round(24 * dpiScale)
    searchEditX := Round(65 * dpiScale)
    searchEditY := Round(10 * dpiScale)
    searchEditWidth := guiWidth - searchEditX - margin
    searchEditHeight := Round(24 * dpiScale)

    listBoxY := Round(45 * dpiScale)
    listBoxWidth := guiWidth - (margin * 2)
    listBoxHeight := guiHeight - listBoxY - margin

    ; 计算字体大小和图标大小
    fontSize12 := Round(12 * dpiScale)
    fontSize13 := Round(13 * dpiScale)
    iconSize := Round(16 * dpiScale)

    ; 创建主窗口
    mainGui := Gui("+AlwaysOnTop -Caption +ToolWindow", "窗口切换器")
    mainGui.BackColor := 0x2D2D30

    ; 添加搜索框
    searchLabel := mainGui.AddText("x" . margin . " y" . Round(12 * dpiScale) . " w" . searchLabelWidth . " h" .
    searchLabelHeight . " cWhite +Center", "搜索:")
    searchLabel.SetFont("s" . fontSize13)
    searchEdit := mainGui.AddEdit("x" . searchEditX . " y" . searchEditY . " w" . searchEditWidth . " h" .
        searchEditHeight . " Background0x3C3C3C cWhite -Border -VScroll")
    searchEdit.SetFont("s" . fontSize12)

    ; 设置搜索框内边距实现垂直居中
    DllCall("SendMessage", "Ptr", searchEdit.Hwnd, "UInt", 0xD3, "Ptr", Round(2 * dpiScale), "Ptr", Round(2 * dpiScale))

    ; 添加列表框
    listBox := mainGui.AddListView("x" . margin . " y" . listBoxY . " w" . listBoxWidth . " h" . listBoxHeight .
        " -Multi -Hdr Background0x383838 cWhite", ["窗口标题", "进程名"])
    listBox.SetFont("s" . fontSize12)

    ; 填充列表
    UpdateListView()

    ; 绑定事件
    searchEdit.OnEvent("Change", OnSearchTextChange)
    listBox.OnEvent("DoubleClick", SwitchToSelectedWindow)
    mainGui.OnEvent("Close", CloseGUI)

    ; 设置列宽（根据DPI缩放）
    col1Width := Round(350 * dpiScale)
    col2Width := Round(120 * dpiScale)
    listBox.ModifyCol(1, col1Width)
    listBox.ModifyCol(2, col2Width)

    ; 选中第二项（跳过当前窗口）
    if (filteredList.Length > 1) {
        listBox.Modify(2, "Select Focus")
        selectedIndex := 2
    } else if (filteredList.Length > 0) {
        listBox.Modify(1, "Select Focus")
        selectedIndex := 1
    }
}

; 更新ListView显示
UpdateListView() {
    global listBox, filteredList, selectedIndex
    listBox.Delete()

    for window in filteredList {
        ; 不使用图标，专注于基本功能
        listBox.Add(, window.title, window.process)
    }

    ; 重新选中项目
    if (selectedIndex > filteredList.Length)
        selectedIndex := filteredList.Length
    if (selectedIndex < 1)
        selectedIndex := 1

    if (filteredList.Length > 0) {
        listBox.Modify(selectedIndex, "Select Focus")
    }
}

; 搜索文本变化事件
OnSearchTextChange(*) {
    global searchEdit, windowList, filteredList, selectedIndex, currentFilterProcess
    searchText := searchEdit.Text
    filteredList := []

    ; 确定要搜索的源列表
    sourceList := []
    if (currentFilterProcess != "") {
        ; 如果有进程筛选，只在筛选结果中搜索
        for window in windowList {
            if (window.process == currentFilterProcess) {
                sourceList.Push(window)
            }
        }
    } else {
        ; 没有进程筛选，在所有窗口中搜索
        sourceList := windowList.Clone()
    }

    ; 如果搜索为空，显示源列表所有窗口
    if (searchText == "") {
        filteredList := sourceList.Clone()
    } else {
        ; 在源列表中过滤窗口
        for window in sourceList {
            if (InStr(window.title, searchText) || InStr(window.process, searchText)) {
                filteredList.Push(window)
            }
        }
    }

    ; 重置选中索引 - 搜索时默认选中第一项
    selectedIndex := 1

    ; 更新显示
    UpdateListView()
}

; 启用热键
EnableHotkeys() {
    HotKey("Enter", SwitchToSelectedWindow, "On")
    HotKey("Escape", CloseGUI, "On")
    HotKey("Up", NavigateUp, "On")
    HotKey("Down", NavigateDown, "On")
    HotKey("Tab", NavigateDown, "On")
    HotKey("+Tab", NavigateUp, "On")
    HotKey("!Right", FilterBySameProcess, "On")     ; Alt+右键：筛选相同进程
    HotKey("!Left", ShowAllWindows, "On")           ; Alt+左键：显示全部
    HotKey("!F4", CloseSelectedWindow, "On")        ; Alt+F4：关闭选中窗口
}

; 禁用热键
DisableHotkeys() {
    try {
        HotKey("Enter", "Off")
        HotKey("Escape", "Off")
        HotKey("Up", "Off")
        HotKey("Down", "Off")
        HotKey("Tab", "Off")
        HotKey("+Tab", "Off")
        HotKey("!Right", "Off")
        HotKey("!Left", "Off")
        HotKey("!F4", "Off")
    }
}

; 向上导航
NavigateUp(*) {
    global filteredList, selectedIndex, listBox
    if (filteredList.Length == 0)
        return

    selectedIndex--
    if (selectedIndex < 1)
        selectedIndex := filteredList.Length

    listBox.Modify(selectedIndex, "Select Focus")
}

; 向下导航
NavigateDown(*) {
    global filteredList, selectedIndex, listBox
    if (filteredList.Length == 0)
        return

    selectedIndex++
    if (selectedIndex > filteredList.Length)
        selectedIndex := 1

    listBox.Modify(selectedIndex, "Select Focus")
}

; 连续按Tab时的下一个窗口
NavigateNext() {
    global filteredList, selectedIndex, listBox
    if (filteredList.Length <= 1)
        return

    selectedIndex++
    if (selectedIndex > filteredList.Length)
        selectedIndex := 1

    listBox.Modify(selectedIndex, "Select Focus")
}

; 切换到选中的窗口
SwitchToSelectedWindow(*) {
    global filteredList, selectedIndex
    if (filteredList.Length == 0 || selectedIndex < 1 || selectedIndex > filteredList.Length)
        return

    targetWindow := filteredList[selectedIndex]
    hwnd := targetWindow.hwnd

    ; 关闭GUI
    CloseGUI()

    ; 检查窗口状态并激活
    try {
        minMax := WinGetMinMax(hwnd)

        ; 如果窗口被最小化，先恢复
        if (minMax == -1) {
            WinRestore(hwnd)
        }

        ; 激活窗口
        WinActivate(hwnd)

        ; 如果原来是最大化状态，重新最大化
        if (minMax == 1) {
            WinMaximize(hwnd)
        }
    }
}

; Alt键释放检查功能已移除 - 现在需要手动选择窗口

; 检查窗口焦点
CheckWindowFocus() {
    global isGuiOpen, mainGui
    if (!isGuiOpen)
        return

    currentWindow := WinGetID("A")
    if (currentWindow != mainGui.Hwnd) {
        ; GUI失去焦点，自动关闭
        CloseGUI()
    }
}

; 按相同进程筛选
FilterBySameProcess(*) {
    global filteredList, selectedIndex, windowList, currentFilterProcess, searchEdit

    if (filteredList.Length == 0 || selectedIndex < 1 || selectedIndex > filteredList.Length)
        return

    ; 获取当前选中窗口的进程名
    selectedWindow := filteredList[selectedIndex]
    targetProcess := selectedWindow.process
    currentFilterProcess := targetProcess

    ; 筛选相同进程的窗口
    filteredList := []
    for window in windowList {
        if (window.process == targetProcess) {
            filteredList.Push(window)
        }
    }

    ; 清空搜索框
    searchEdit.Text := ""

    ; 重置选中索引
    selectedIndex := 1

    ; 更新显示
    UpdateListView()
}

; 显示所有窗口
ShowAllWindows(*) {
    global filteredList, windowList, selectedIndex, currentFilterProcess, searchEdit

    ; 恢复显示所有窗口
    filteredList := windowList.Clone()
    currentFilterProcess := ""

    ; 清空搜索框
    searchEdit.Text := ""

    ; 重置选中索引
    selectedIndex := filteredList.Length > 1 ? 2 : 1

    ; 更新显示
    UpdateListView()
}

; 关闭选中的窗口
CloseSelectedWindow(*) {
    global filteredList, selectedIndex, windowList, currentFilterProcess

    if (filteredList.Length == 0 || selectedIndex < 1 || selectedIndex > filteredList.Length)
        return

    ; 获取要关闭的窗口
    targetWindow := filteredList[selectedIndex]
    hwnd := targetWindow.hwnd

    ; 发送关闭消息
    try {
        PostMessage(0x0010, 0, 0, hwnd)  ; WM_CLOSE
    }

    ; 等待一小段时间让窗口关闭
    Sleep(50)

    ; 重新获取窗口列表
    GetWindowList()

    ; 如果有进程筛选，重新应用筛选
    if (currentFilterProcess != "") {
        filteredList := []
        for window in windowList {
            if (window.process == currentFilterProcess) {
                filteredList.Push(window)
            }
        }
    }

    ; 调整选中索引
    if (selectedIndex > filteredList.Length)
        selectedIndex := filteredList.Length
    if (selectedIndex < 1 && filteredList.Length > 0)
        selectedIndex := 1

    ; 更新显示
    UpdateListView()

    ; 如果没有窗口了，关闭GUI
    if (filteredList.Length == 0) {
        CloseGUI()
    }
}

; 关闭GUI
CloseGUI(*) {
    global mainGui, isGuiOpen, selectedIndex
    ; 禁用热键
    DisableHotkeys()

    ; 停止定时器
    SetTimer(CheckWindowFocus, 0)

    ; 销毁GUI
    if (mainGui != "") {
        mainGui.Destroy()
        mainGui := ""
    }

    ; 重置状态
    isGuiOpen := false
    selectedIndex := 1
    currentFilterProcess := ""
}
