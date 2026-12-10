// CompatibilityShims.swift
// 目的：把源码中仅 macOS 26 可用的 API 收敛到一处，低版本系统走等价降级。
// 背景：上游工程 MACOSX_DEPLOYMENT_TARGET = 26.0，本机为 macOS 15.7.6 / Intel。
// 原则：不改任何业务逻辑，只做可用性判断；macOS 26 上的行为与原版完全一致。
// 生成时间：2026-12-08

import CoreImage
import SwiftUI

extension ToolbarContent {
    /// macOS 26 的 `.sharedBackgroundVisibility(.hidden)`：隐藏工具栏项背后的共享胶囊背景。
    /// 15.x 上没有该概念（工具栏本来就是扁平绘制），直接返回原内容即可。
    @ToolbarContentBuilder
    func compatHiddenSharedBackground() -> some ToolbarContent {
        if #available(macOS 26.0, *) {
            self.sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
    }
}

extension View {
    /// macOS 26 的 `.labelReservedIconWidth(_:)`：为标签图标预留固定宽度，让多行开关的图标对齐。
    /// 15.x 无此布局能力，图标宽度不齐，功能不受影响。
    @ViewBuilder
    func compatReservedIconWidth(_ width: CGFloat) -> some View {
        if #available(macOS 26.0, *) {
            self.labelReservedIconWidth(width)
        } else {
            self
        }
    }
}

extension CIRAWFilter {
    /// macOS 26 才提供的高光恢复能力。15.x 上引擎没有该能力，报告为不支持即可，
    /// 面板会因此隐藏对应开关，渲染路径也不会去设置它。
    var compatHighlightRecoverySupported: Bool {
        if #available(macOS 26.0, *) {
            return isHighlightRecoverySupported
        }
        return false
    }

    var compatHighlightRecoveryEnabled: Bool {
        if #available(macOS 26.0, *) {
            return isHighlightRecoveryEnabled
        }
        return false
    }

    func compatSetHighlightRecovery(_ enabled: Bool) {
        if #available(macOS 26.0, *) {
            isHighlightRecoveryEnabled = enabled
        }
    }
}
