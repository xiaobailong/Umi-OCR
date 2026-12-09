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

    // ========================= 【实时边界约束】 =========================
    // 目标：窗口在拖动 / 缩放过程中，任何时刻都不允许整块拖出屏幕，
    // 也不允许任意一条边或一个角落跑到屏幕可见范围之外。
    // 规则：
    //   1. 窗口完整落在某块屏幕内 —— 放行（正常情况）。
    //   2. 窗口跨越两块及以上屏幕 —— 视为跨屏拖动，只约束在所有屏幕的包围盒内，
    //      保证多显示器下可以正常把窗口拖到另一块屏幕。
    //   3. 其它（只与一块屏幕重叠、或完全没有重叠）—— 强制钳制进该屏幕（或最近屏幕），
    //      尺寸超屏时按屏幕尺寸收小，避免整窗比屏幕还大。
    property bool _clamping: false // 防止修正动作递归触发

    // 两块矩形的重叠面积
    function overlapArea(s, x, y, w, h) {
        const x1 = Math.max(x, s.virtualX)
        const y1 = Math.max(y, s.virtualY)
        const x2 = Math.min(x + w, s.virtualX + s.width)
        const y2 = Math.min(y + h, s.virtualY + s.height)
        if(x2 <= x1 || y2 <= y1)
            return 0
        return (x2 - x1) * (y2 - y1)
    }

    // 返回完整包含该矩形的屏幕，没有则返回 null
    function screenContaining(x, y, w, h) {
        const list = Qt.application.screens
        for(let i = 0, l = list.length; i < l; i++) {
            const s = list[i]
            if(x >= s.virtualX && y >= s.virtualY
                && x + w <= s.virtualX + s.width
                && y + h <= s.virtualY + s.height)
                return s
        }
        return null
    }

    // 返回与矩形重叠面积最大的屏幕；完全没有重叠时返回最近的屏幕
    function nearestScreen(x, y, w, h) {
        const list = Qt.application.screens
        let best = null
        let bestArea = 0
        for(let i = 0, l = list.length; i < l; i++) {
            const a = overlapArea(list[i], x, y, w, h)
            if(a > bestArea) {
                bestArea = a
                best = list[i]
            }
        }
        if(best)
            return best
        const cx = x + w / 2
        const cy = y + h / 2
        let nearest = null
        let nearestDis = Infinity
        for(let i = 0, l = list.length; i < l; i++) {
            const s = list[i]
            const dx = Math.max(s.virtualX - cx, 0, cx - (s.virtualX + s.width))
            const dy = Math.max(s.virtualY - cy, 0, cy - (s.virtualY + s.height))
            const dis = dx * dx + dy * dy
            if(dis < nearestDis) {
                nearestDis = dis
                nearest = s
            }
        }
        return nearest
    }

    // 所有屏幕的包围盒 [x, y, w, h]
    function screensBounds() {
        const list = Qt.application.screens
        if(!list || list.length === 0)
            return null
        let x1 = Infinity, y1 = Infinity, x2 = -Infinity, y2 = -Infinity
        for(let i = 0, l = list.length; i < l; i++) {
            const s = list[i]
            x1 = Math.min(x1, s.virtualX)
            y1 = Math.min(y1, s.virtualY)
            x2 = Math.max(x2, s.virtualX + s.width)
            y2 = Math.max(y2, s.virtualY + s.height)
        }
        return [x1, y1, x2 - x1, y2 - y1]
    }

    // 把窗口几何钳制到一块矩形区域内（尺寸超区域时按区域收小）
    function clampInto(x, y, w, h, sx, sy, sw, sh) {
        if(!sw || !sh)
            return [x, y, w, h]
        if(w > sw)
            w = sw
        if(h > sh)
            h = sh
        x = Math.max(sx, Math.min(x, sx + sw - w))
        y = Math.max(sy, Math.min(y, sy + sh - h))
        return [Math.round(x), Math.round(y), Math.round(w), Math.round(h)]
    }

    // 实时校正窗口位置与尺寸，使其始终落在屏幕可见范围内
    function clampWindow() {
        if(_clamping)
            return
        // 只有普通窗口状态需要约束（最大化/全屏/最小化/隐藏由系统管理）
        const vis = mainWin.visibility
        if(vis === Window.Maximized || vis === Window.FullScreen
            || vis === Window.Minimized || vis === Window.Hidden)
            return
        const x = mainWin.x
        const y = mainWin.y
        const w = mainWin.width
        const h = mainWin.height
        // 1. 完整落在某块屏幕内，无需处理
        if(screenContaining(x, y, w, h))
            return
        // 统计重叠的屏幕数量
        const list = Qt.application.screens
        let hits = 0
        for(let i = 0, l = list.length; i < l; i++) {
            if(overlapArea(list[i], x, y, w, h) > 0)
                hits++
        }
        let g
        // 2. 跨屏拖动：只约束在所有屏幕的包围盒内
        if(hits >= 2) {
            const b = screensBounds()
            g = b ? clampInto(x, y, w, h, b[0], b[1], b[2], b[3]) : [x, y, w, h]
        }
        // 3. 单屏 / 无重叠：强制钳回该屏幕（或最近屏幕）
        else {
            const s = nearestScreen(x, y, w, h)
            g = s ? clampInto(x, y, w, h, s.virtualX, s.virtualY, s.width, s.height) : [x, y, w, h]
        }
        if(g[0] === x && g[1] === y && g[2] === w && g[3] === h)
            return
        _clamping = true
        if(g[2] !== w)
            mainWin.width = g[2]
        if(g[3] !== h)
            mainWin.height = g[3]
        mainWin.x = g[0]
        mainWin.y = g[1]
        _clamping = false
    }

    // 窗口位置/尺寸变化时立即校正（拖动、缩放、贴边过程中都生效）
    Connections {
        target: mainWin
        function onXChanged() { clampWindow() }
        function onYChanged() { clampWindow() }
        function onWidthChanged() { clampWindow() }
        function onHeightChanged() { clampWindow() }
        function onVisibilityChanged() {
            if(mainWin.visibility === Window.Windowed)
                Qt.callLater(clampWindow)
        }
    }

    // ========================= 【保存量】 =========================

    // 主窗口属性初始化
    Component.onCompleted: {
        uiScale = calcUiScale(getPrimaryScreen()) // 先算分辨率适配系数
        if(mainWin.size_) // 只写入适配系数，最终缩放 = 用户设置(baseScale) × 适配系数
            mainWin.size_.dpiScale = uiScale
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
    // 判断窗口位置是否可见：窗口至少要有 120px 落在屏幕内，否则视为"跑到屏幕外"
    function isPosVisible(x, y, w, h) {
        const s = findScreen(x, y)
        if(!s)
            return false
        const availW = screenW(s)
        const availH = screenH(s)
        if(!availW || !availH)
            return false
        const minVisible = 120
        return x <= s.virtualX + availW - minVisible
            && x >= s.virtualX - w + minVisible
            && y <= s.virtualY + availH - minVisible
            && y >= s.virtualY - h + minVisible
    }

    // 计算窗口在指定屏幕居中的坐标
    function centerPos(w, h, s) {
        if(!s)
            s = getPrimaryScreen()
        if(!s)
            return [0, 0]
        return [
            Math.round(s.virtualX + (screenW(s) - w) / 2),
            Math.round(s.virtualY + (screenH(s) - h) / 2)
        ]
    }

    // 读取窗口尺寸与位置。
    // isCheck==true 表示程序启动：此时一律居中显示（尺寸沿用历史记录，约束后）。
    // isCheck==false 表示从托盘/截图后恢复：沿用历史位置，位置非法则居中。
    function loadGeometry(isCheck=false) {
        const primary = getPrimaryScreen()
        if(!primary) {
            console.log("未获取到屏幕信息，跳过窗口尺寸恢复")
            return
        }
        // 解析历史记录 "x,y,w,h"
        let x = NaN, y = NaN, w = NaN, h = NaN
        let raw = qmlapp.globalConfigs.getValue("window.geometry")
        raw = (raw === undefined || raw === null) ? "" : String(raw)
        const arr = raw.split(",")
        if(arr.length >= 4 && arr[0] !== "") {
            x = parseInt(arr[0])
            y = parseInt(arr[1])
            w = parseInt(arr[2])
            h = parseInt(arr[3])
        }
        const hasSize = !isNaN(w) && !isNaN(h) && w > 0 && h > 0
        const hasPos = !isNaN(x) && !isNaN(y)
        // 尺寸：历史记录合法则沿用（约束到屏幕合理范围），否则用自适应默认尺寸
        const size = hasSize ? fitSize(w, h, primary) : calcDefaultSize(primary)
        const cw = size[0]
        const ch = size[1]
        // 默认居中
        let pos = centerPos(cw, ch, primary)
        let cx = pos[0]
        let cy = pos[1]
        // 非启动场景（托盘恢复等）：位置合法则沿用
        if(!isCheck && hasPos && isPosVisible(x, y, cw, ch)) {
            const g = fitGeometry(x, y, cw, ch, findScreen(x, y))
            cx = g[0]
            cy = g[1]
        }
        applyGeometry(cx, cy, cw, ch, primary)
        console.log(isCheck ? "启动居中" : "恢复窗口位置", cx, cy, cw, ch)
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
            // 兜底：如果窗口跑到屏幕外（只露出一点或完全不可见），重新居中，避免"点开却找不到窗口"
            if(!isPosVisible(mx, my, mw, mh)) {
                const s = mScreen ? mScreen : getPrimaryScreen()
                const pos = centerPos(mw, mh, s)
                applyGeometry(pos[0], pos[1], mw, mh, s)
                console.log("窗口在屏幕外，已重新居中", pos[0], pos[1])
            }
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
