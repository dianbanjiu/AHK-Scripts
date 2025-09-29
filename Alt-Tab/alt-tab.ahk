#Requires AutoHotkey v2.0
#SingleInstance Force
; 设置应用程序图标（仅在文件存在时）
if (FileExist("alttab.ico")) {
    TraySetIcon("alttab.ico")
}

; 全局变量
windowList := []
filteredList := []
mainGui := ""
searchEdit := ""
listBox := ""
isGuiOpen := false
selectedIndex := 1
currentFilterProcess := ""  ; 当前筛选的进程名
previousSelectedIndex := 1  ; 进入筛选前的选中位置
initialDirection := "down"  ; 初始打开方向

; 屏幕相关变量
screenWidth := A_ScreenWidth
screenHeight := A_ScreenHeight
guiWidth := 500
guiHeight := 370

; 接管Alt+Tab热键
!Tab:: ShowWindowSwitcher()

; Alt+Shift+Tab热键
+!Tab:: ShowWindowSwitcherUp()

; 主函数：显示窗口切换器
ShowWindowSwitcher() {
    global isGuiOpen, mainGui, searchEdit, listBox, selectedIndex, windowList, filteredList, initialDirection

    if (isGuiOpen) {
        NavigateNext()
        return
    }

    ; 设置初始方向
    initialDirection := "down"

    ; 获取窗口列表
    GetWindowList()

    ; 创建GUI界面，向下导航（选中第二项）
    CreateGUI("down")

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

; 主函数：向上显示窗口切换器
ShowWindowSwitcherUp() {
    global isGuiOpen, mainGui, searchEdit, listBox, selectedIndex, windowList, filteredList, initialDirection

    if (isGuiOpen) {
        NavigateUp()
        return
    }

    ; 设置初始方向
    initialDirection := "up"

    ; 获取窗口列表
    GetWindowList()

    ; 创建GUI界面，向上导航（选中最后一项）
    CreateGUI("up")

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

        ; 获取窗口信息
        title := WinGetTitle(hwnd)
        process := WinGetProcessName(hwnd)

        ; 过滤系统窗口、空标题和自身进程
        if (title == "" || IsSystemWindow(title, process) || IsSelfProcess(process))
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

; 判断是否为自身进程
IsSelfProcess(process) {
    ; 获取当前脚本的进程名
    currentProcess := ProcessGetName(DllCall("GetCurrentProcessId"))

    ; 检查是否匹配
    return (process == currentProcess)
}

; 创建GUI界面
CreateGUI(direction := "down") {
    global mainGui, searchEdit, listBox, filteredList, selectedIndex, guiWidth, guiHeight

    ; 控件尺寸
    margin := 10
    searchLabelWidth := 50
    searchLabelHeight := 24
    searchEditX := 65
    searchEditY := 10
    searchEditWidth := guiWidth - searchEditX - margin
    searchEditHeight := 24

    listBoxY := 45
    listBoxWidth := guiWidth - (margin * 2)
    listBoxHeight := guiHeight - listBoxY - margin

    ; 创建主窗口
    mainGui := Gui("+AlwaysOnTop -Caption +ToolWindow", "窗口切换器")
    mainGui.BackColor := 0x2D2D30

    ; 添加搜索框
    searchLabel := mainGui.AddText("x" . margin . " y12 w" . searchLabelWidth . " h" . searchLabelHeight .
        " cWhite +Center", "搜索:")
    searchLabel.SetFont("s13")
    searchEdit := mainGui.AddEdit("x" . searchEditX . " y" . searchEditY . " w" . searchEditWidth . " h" .
        searchEditHeight . " Background0x3C3C3C cWhite -Border -VScroll")
    searchEdit.SetFont("s12")

    ; 设置搜索框内边距实现垂直居中
    DllCall("SendMessage", "Ptr", searchEdit.Hwnd, "UInt", 0xD3, "Ptr", 2, "Ptr", 2)

    ; 添加列表框
    listBox := mainGui.AddListView("x" . margin . " y" . listBoxY . " w" . listBoxWidth . " h" . listBoxHeight .
        " -Multi -Hdr Background0x383838 cWhite", ["窗口标题", "进程名"])
    listBox.SetFont("s12")

    ; 填充列表
    UpdateListView()

    ; 绑定事件
    searchEdit.OnEvent("Change", OnSearchTextChange)
    listBox.OnEvent("DoubleClick", SwitchToSelectedWindow)
    mainGui.OnEvent("Close", CloseGUI)

    ; 设置列宽
    listBox.ModifyCol(1, 350)
    listBox.ModifyCol(2, 120)

    ; 根据方向选中不同位置
    if (direction == "up") {
        ; Alt+Shift+Tab - 选中最后一项
        if (filteredList.Length > 0) {
            selectedIndex := filteredList.Length
            listBox.Modify(selectedIndex, "Select Focus")
        }
    } else {
        ; Alt+Tab - 选中第二项（跳过当前窗口）
        if (filteredList.Length > 1) {
            listBox.Modify(2, "Select Focus")
            selectedIndex := 2
        } else if (filteredList.Length > 0) {
            listBox.Modify(1, "Select Focus")
            selectedIndex := 1
        }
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
    global filteredList, selectedIndex, listBox, initialDirection
    if (filteredList.Length <= 1)
        return

    ; 根据初始方向决定导航方向
    if (initialDirection == "up") {
        ; 如果是Alt+Shift+Tab打开的，继续向上导航
        selectedIndex--
        if (selectedIndex < 1)
            selectedIndex := filteredList.Length
    } else {
        ; 如果是Alt+Tab打开的，向下导航
        selectedIndex++
        if (selectedIndex > filteredList.Length)
            selectedIndex := 1
    }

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
    global filteredList, selectedIndex, windowList, currentFilterProcess, searchEdit, previousSelectedIndex

    if (filteredList.Length == 0 || selectedIndex < 1 || selectedIndex > filteredList.Length)
        return

    ; 记住进入筛选前的位置（只在第一次进入筛选时记住）
    if (currentFilterProcess == "") {
        previousSelectedIndex := selectedIndex
    }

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
    global filteredList, windowList, selectedIndex, currentFilterProcess, searchEdit, previousSelectedIndex

    ; 恢复显示所有窗口
    filteredList := windowList.Clone()
    currentFilterProcess := ""

    ; 清空搜索框
    searchEdit.Text := ""

    ; 恢复之前的选中位置
    selectedIndex := previousSelectedIndex

    ; 确保索引在有效范围内
    if (selectedIndex > filteredList.Length)
        selectedIndex := filteredList.Length
    if (selectedIndex < 1)
        selectedIndex := 1

    ; 更新显示
    UpdateListView()
}

; 关闭选中的窗口
CloseSelectedWindow(*) {
    global filteredList, selectedIndex, windowList, currentFilterProcess, searchEdit, previousSelectedIndex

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

        ; 如果筛选后的列表为空，回到汇总列表
        if (filteredList.Length == 0) {
            ; 恢复显示所有窗口
            filteredList := windowList.Clone()
            currentFilterProcess := ""

            ; 清空搜索框
            searchEdit.Text := ""

            ; 恢复之前的选中位置
            selectedIndex := previousSelectedIndex

            ; 确保索引在有效范围内
            if (selectedIndex > filteredList.Length)
                selectedIndex := filteredList.Length
            if (selectedIndex < 1 && filteredList.Length > 0)
                selectedIndex := 1
        } else {
            ; 调整选中索引（在筛选列表中）
            if (selectedIndex > filteredList.Length)
                selectedIndex := filteredList.Length
            if (selectedIndex < 1 && filteredList.Length > 0)
                selectedIndex := 1
        }
    } else {
        ; 没有进程筛选，直接使用完整列表
        filteredList := windowList.Clone()

        ; 调整选中索引
        if (selectedIndex > filteredList.Length)
            selectedIndex := filteredList.Length
        if (selectedIndex < 1 && filteredList.Length > 0)
            selectedIndex := 1
    }

    ; 更新显示
    UpdateListView()

    ; 只有当汇总窗口也全部关闭时才自动关闭GUI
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
    previousSelectedIndex := 1
    initialDirection := "down"
}
