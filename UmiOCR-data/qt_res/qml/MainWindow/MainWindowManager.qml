// ===========================================
// =============== 主窗口管理器 ===============
// ===========================================

import QtQuick 2.15
import QtQuick.Window 2.15

Item {
    property var mainWin // 主窗口的引用
    property var screens: Qt.application.screens // 屏幕属性的引用

    property var mScreen: mainWin.screen ? mainWin.screen : getPrimaryScreen()
    property int mx: mainWin.x
    property int my: mainWin.y
    property int mw: mainWin.width
    property int mh: mainWin.height
    // 最小宽高
    property int minW: 300
    property int minH: 300

    // ========================= 【自适应尺寸】 =========================
    // 设计基准：1080p 屏幕上窗口约为 800x500。
    // 窗口尺寸按屏幕尺寸的比例取值，并限制最大占屏比例与绝对上限，
    // 保证任何分辨率下窗口都不会铺满屏幕、也不会因历史最大化记录而撑满。
    property int baseW: 800 // 基准宽
    property int baseH: 500 // 基准高
    property real maxWidthFactor: 0.80 // 最大宽度占屏幕宽度的比例
    property real maxHeightFactor: 0.75 // 最大高度占屏幕高度的比例
    property int absMaxW: 1000 // 绝对最大宽（避免超大屏下窗口过大）
    property int absMaxH: 660 // 绝对最大高
    property real uiScale: 1 // 界面缩放系数，供 Size_ 使用

    // ========================= 【保存量】 =========================

    // 主窗口属性初始化
    Component.onCompleted: {
        uiScale = calcUiScale(getPrimaryScreen()) // 先算界面缩放
        if(mainWin.size_) // 应用界面缩放（避免初始化顺序问题，此处用赋值而非绑定）
            mainWin.size_.scale = uiScale
        loadGeometry(true) // 恢复上次大小位置
        // 启动时可见
        const visi = !qmlapp.globalConfigs.getValue("window.startupInvisible")
        setVisibility(visi)
        if(!visi) {
            qmlapp.popup.simple(qsTr("欢迎使用 Umi-OCR"), qsTr("已启用后台模式，可通过快捷键使用功能。"))
        }
    }

    // ========================= 【自适应计算】 =========================

    // 获取主屏幕。Qt.application.primaryScreen 在部分 Qt5 版本不存在，这里做兼容。
    function getPrimaryScreen() {
        const list = Qt.application.screens
        if(list && list.length > 0)
            return list[0]
        return null
    }

    // 屏幕宽高。注意 desktopAvailableWidth/Height 是"虚拟桌面"聚合尺寸，
    // 多显示器时会返回所有屏幕之和，不能用来算单个窗口，这里统一用单屏尺寸。
    function screenW(s) {
        return (s && s.width > 0) ? s.width : 0
    }
    function screenH(s) {
        return (s && s.height > 0) ? s.height : 0
    }

    // 计算界面缩放：跟随窗口默认宽与基准宽的比例，限制在 0.9~1.15 之间
    function calcUiScale(s) {
        const size = calcDefaultSize(s)
        let k = size[0] / baseW
        k = Math.max(0.9, Math.min(1.15, k))
        return Math.round(k * 100) / 100
    }

    // 把一组宽高约束到指定屏幕的合理范围内（等比缩放，不拉伸变形）
    function fitSize(w, h, s) {
        if(!s)
            s = mScreen
        if(!s)
            return [w, h]
        const availW = screenW(s)
        const availH = screenH(s)
        if(!availW || !availH)
            return [w, h]
        // 允许的最大尺寸：占屏比例上限 与 绝对上限 取小
        let maxW = Math.min(Math.round(availW * maxWidthFactor), absMaxW)
        let maxH = Math.min(Math.round(availH * maxHeightFactor), absMaxH)
        maxW = Math.max(maxW, Math.min(minW, availW))
        maxH = Math.max(maxH, Math.min(minH, availH))
        // 等比缩小
        let k = 1
        if(w > maxW)
            k = Math.min(k, maxW / w)
        if(h > maxH)
            k = Math.min(k, maxH / h)
        w = Math.round(w * k)
        h = Math.round(h * k)
        // 下限
        if(w < minW)
            w = Math.min(minW, availW)
        if(h < minH)
            h = Math.min(minH, availH)
        return [w, h]
    }

    // 计算自适应默认尺寸（首次启动、或历史记录非法时使用）
    // 按屏幕尺寸的比例取初始大小，并收敛到基准尺寸附近：
    // 1080p 上约 800x500，小屏自动收小，4K 等大屏也不会放大到铺满屏幕。
    function calcDefaultSize(s) {
        if(!s)
            s = mScreen
        if(!s)
            return [baseW, baseH]
        const availW = screenW(s)
        const availH = screenH(s)
        if(!availW || !availH)
            return [baseW, baseH]
        let w = Math.round(availW * 0.55)
        let h = Math.round(availH * 0.58)
        // 收敛到合理范围：不小于 640x420，不大于 1000x660（屏幕本身更小时以屏幕为准）
        w = Math.max(640, Math.min(absMaxW, w))
        h = Math.max(420, Math.min(absMaxH, h))
        return fitSize(w, h, s)
    }

    // 找出坐标所在的屏幕，找不到则返回主屏
    function findScreen(x, y) {
        const list = Qt.application.screens
        for(let i = 0, l = list.length; i < l; i++) {
            const s = list[i]
            if(x >= s.virtualX && x <= s.virtualX + s.width
                && y >= s.virtualY && y <= s.virtualY + s.height)
                return s
        }
        return getPrimaryScreen()
    }

    // 把窗口约束到屏幕内：尺寸等比缩放 + 位置不出界
    function fitGeometry(x, y, w, h, s) {
        if(!s)
            s = findScreen(x, y)
        if(!s)
            s = getPrimaryScreen()
        if(!s)
            return [x, y, w, h, null]
        const availW = screenW(s)
        const availH = screenH(s)
        // 尺寸约束
        const size = fitSize(w, h, s)
        w = size[0]
        h = size[1]
        // 位置约束（高度方向预留 40px 给任务栏，避免窗口底部被遮住）
        const reserveH = Math.min(40, Math.round(availH * 0.05))
        if(x < s.virtualX)
            x = s.virtualX
        else if(x > s.virtualX + availW - w)
            x = s.virtualX + availW - w
        if(y < s.virtualY)
            y = s.virtualY
        else if(y > s.virtualY + availH - reserveH - h)
            y = s.virtualY + availH - reserveH - h
        return [x, y, w, h, s]
    }

    // 应用一组几何参数到主窗口
    function applyGeometry(x, y, w, h, s) {
        if(s)
            mainWin.screen = s
        mainWin.x = x
        mainWin.y = y
        mainWin.width = w
        mainWin.height = h
    }

    // ========================= 【记录窗口位置大小】 =========================


    Connections {
        target: mainWin
        function onClosing() {
            saveGeometry()
        }
    }
    // 保存窗口位置与大小。
    // 最大化/全屏状态下不保存（否则会把"铺满屏幕"的尺寸记下来，下次启动直接撑满），
    // 这样下次启动仍恢复到最大化之前的窗口尺寸。
    function saveGeometry() {
        const vis = mainWin.visibility
        if(vis === Window.Maximized || vis === Window.FullScreen) {
            console.log("窗口处于最大化/全屏状态，跳过尺寸记录")
            return
        }
        // 约束到合理范围后再保存
        const g = fitGeometry(mx, my, mw, mh, mScreen)
        let xywh = [g[0], g[1], g[2], g[3]]
        xywh = xywh.join(",")
        qmlapp.globalConfigs.setValue("window.geometry", xywh, false, true)
        console.log("保存窗口位置", xywh)
    }
    // 读取。isCheck==true时进行位置安全检查，避免窗口出现在屏幕外
    function loadGeometry(isCheck=false) {
        const primary = getPrimaryScreen()
        if(!primary) {
            console.log("未获取到屏幕信息，跳过窗口尺寸恢复")
            return
        }
        // 历史记录
        let xywh = qmlapp.globalConfigs.getValue("window.geometry")
        xywh = (xywh === undefined || xywh === null) ? "" : String(xywh)
        xywh = xywh.split(",")
        if(xywh.length < 4 || xywh[0] === "") {
            // 首次启动：按屏幕分辨率计算自适应尺寸，并居中显示
            const size = calcDefaultSize(primary)
            const w = size[0]
            const h = size[1]
            const availW = screenW(primary)
            const availH = screenH(primary)
            const x = Math.round(primary.virtualX + (availW - w) / 2)
            const y = Math.round(primary.virtualY + (availH - h) / 2)
            applyGeometry(x, y, w, h, primary)
            console.log("未读取到窗口位置，使用自适应默认尺寸", x, y, w, h)
            return
        }
        for(let i=0; i<4; i++)
            xywh[i] = parseInt(xywh[i])
        let [x, y, w, h] = xywh
        if(isNaN(x) || isNaN(y) || isNaN(w) || isNaN(h)) {
            const size = calcDefaultSize(primary)
            const availW = screenW(primary)
            const availH = screenH(primary)
            applyGeometry(
                Math.round(primary.virtualX + (availW - size[0]) / 2),
                Math.round(primary.virtualY + (availH - size[1]) / 2),
                size[0], size[1], primary)
            console.log("窗口位置记录非法，使用自适应默认尺寸", size)
            return
        }
        // 安全检查，避免窗口出现在屏幕外或尺寸过大
        if(isCheck) {
            const g = fitGeometry(x, y, w, h)
            applyGeometry(g[0], g[1], g[2], g[3], g[4])
            console.log("读取窗口位置（已约束）", g[0], g[1], g[2], g[3])
            return
        }
        // 不检查时，仅限制尺寸上限，避免铺满屏幕
        const g = fitGeometry(x, y, w, h, findScreen(x, y))
        applyGeometry(g[0], g[1], g[2], g[3], g[4])
        console.log("读取窗口位置", g[0], g[1], g[2], g[3])
    }
    // 兼容旧接口：检查窗口位置，返回检查后的值
    function checkGeometry(x, y, w, h) {
        const g = fitGeometry(x, y, w, h)
        return [g[0], g[1], g[2], g[3]]
    }


    // ========================= 【接口】 =========================

    // 返回主窗口是否可见
    function getVisibility() {
        return mainWin.visibility==2||mainWin.visibility==4||mainWin.visibility==5
    }

    // 设置主窗口可见性。 false 隐藏， true 恢复。
    function setVisibility(flag) {
        if(flag) {
            mainWin.visibility = Window.Windowed // 状态为可见
            mainWin.requestActivate() // 激活窗口
            mainWin.raise() // 弹到顶层
        }
        else {
            mainWin.visibility = Window.Hidden
        }
    }

    // 关闭主窗口
    function close() {
        // 隐藏
        if(qmlapp.globalConfigs.getValue("window.closeWin2Hide")) {
            setVisibility(false)
        }
        // 关闭
        else {
            quit()
        }
    }

    // 退出主窗口
    function quit() {
        saveGeometry()
        Qt.quit()
    }

    // 检查主窗口初始化屏幕位置，防止出界及过大
    function checkScreen() {
        const g = fitGeometry(mx, my, mw, mh, mScreen)
        applyGeometry(g[0], g[1], g[2], g[3], g[4])
    }
}
