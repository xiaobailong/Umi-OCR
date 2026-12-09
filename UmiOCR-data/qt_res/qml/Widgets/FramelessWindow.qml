// ==================================================
// =============== 无边框窗口，支持拖拽 ===============
// ==================================================

import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Window 2.15

Window {
    id: win
    flags: Qt.FramelessWindowHint // 无边框

    // 把目标坐标约束在当前屏幕的可见范围内，
    // 保证窗口不会拖出屏幕，也不会出现任意一条边或一个角在屏幕外。
    function clampPos(x, y) {
        const s = win.screen
        if(!s)
            return [x, y]
        const nx = Math.max(s.virtualX, Math.min(x, s.virtualX + s.width - win.width))
        const ny = Math.max(s.virtualY, Math.min(y, s.virtualY + s.height - win.height))
        return [Math.round(nx), Math.round(ny)]
    }

    // 校正当前窗口位置（尺寸/位置变化、初次显示时调用）
    function clampWindow() {
        if(!visible)
            return
        const p = clampPos(win.x, win.y)
        if(p[0] !== win.x)
            win.x = p[0]
        if(p[1] !== win.y)
            win.y = p[1]
    }

    // 尺寸变化后可能越界（如内容撑大窗口），延迟校正
    onWidthChanged: Qt.callLater(clampWindow)
    onHeightChanged: Qt.callLater(clampWindow)
    // 显示后用系统放置的初始位置再校正一次
    onVisibleChanged: Qt.callLater(clampWindow)
    Component.onCompleted: Qt.callLater(clampWindow)

    // 鼠标拖拽移动窗口
    MouseArea {
        anchors.fill: parent
        property int ox: 0
        property int oy: 0
        onPressed: {
            ox = mouse.x
            oy = mouse.y
        }
        onPositionChanged: {
            // 先算出目标位置，再钳制进屏幕范围，避免拖出屏幕
            const p = win.clampPos(win.x + mouse.x - ox, win.y + mouse.y - oy)
            win.setX(p[0])
            win.setY(p[1])
        }
    }
}
