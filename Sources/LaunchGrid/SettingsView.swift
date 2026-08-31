import AppKit
import SwiftUI

private enum SettingsTab: String, CaseIterable, Identifiable {
    case behavior
    case sources
    case hidden
    case backup
    case system

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .behavior:
            return "Behavior"
        case .sources:
            return "Sources"
        case .hidden:
            return "Hidden"
        case .backup:
            return "Backup"
        case .system:
            return "System"
        }
    }

    var subtitle: String {
        switch self {
        case .behavior:
            return "Window, grid, gestures"
        case .sources:
            return "Indexed app locations"
        case .hidden:
            return "Restore hidden apps"
        case .backup:
            return "Import and export layout"
        case .system:
            return "macOS integration"
        }
    }

    var systemImage: String {
        switch self {
        case .behavior:
            return "switch.2"
        case .sources:
            return "folder"
        case .hidden:
            return "eye.slash"
        case .backup:
            return "externaldrive"
        case .system:
            return "macwindow"
        }
    }
}

struct SettingsView: View {
    @ObservedObject var viewModel: LaunchGridViewModel
    @StateObject private var iconCache = SettingsIconCache()
    @State private var selectedTab: SettingsTab = .behavior

    var body: some View {
        HStack(spacing: 0) {
            settingsSidebar

            Divider()
                .overlay(Color.primary.opacity(0.06))

            VStack(spacing: 0) {
                settingsHeader

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        selectedTabContent
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 4)
                    .padding(.bottom, 18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollIndicators(.visible)

                statusStrip
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 780, height: 640)
        .background(.ultraThinMaterial)
    }

    private var settingsSidebar: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 9) {
                    Image(systemName: "square.grid.3x3.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.primary.opacity(0.76))
                        .frame(width: 30, height: 30)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 9, style: .continuous))

                    VStack(alignment: .leading, spacing: 1) {
                        Text("LaunchGrid")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                        Text("\(viewModel.apps.count) apps")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 12)

            ForEach(SettingsTab.allCases) { tab in
                sidebarButton(tab)
            }

            Spacer(minLength: 12)

            VStack(alignment: .leading, spacing: 8) {
                statusBadge(
                    viewModel.hotCornerEnabled ? "Hot Corner" : "No Hot Corner",
                    systemImage: viewModel.hotCornerEnabled ? "checkmark.circle.fill" : "circle",
                    isActive: viewModel.hotCornerEnabled
                )

                statusBadge(
                    viewModel.enableTrackpadGesture ? "Trackpad" : "Trackpad Off",
                    systemImage: viewModel.enableTrackpadGesture ? "hand.draw.fill" : "hand.draw",
                    isActive: viewModel.enableTrackpadGesture
                )
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 4)
        }
        .padding(14)
        .frame(width: 188)
        .background(
            LinearGradient(
                colors: [
                    Color(nsColor: .controlBackgroundColor).opacity(0.36),
                    Color(nsColor: .windowBackgroundColor).opacity(0.08)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    private func sidebarButton(_ tab: SettingsTab) -> some View {
        let isSelected = selectedTab == tab
        return Button {
            selectedTab = tab
        } label: {
            HStack(spacing: 10) {
                Image(systemName: tab.systemImage)
                    .font(.system(size: 14, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                    .frame(width: 20)

                VStack(alignment: .leading, spacing: 1) {
                    Text(tab.title)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                    Text(tab.subtitle)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)
            }
            .padding(.horizontal, 10)
            .frame(height: 46)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.18) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isSelected ? Color.white.opacity(0.24) : Color.clear, lineWidth: 0.8)
            )
        }
        .buttonStyle(.plain)
        .foregroundStyle(isSelected ? .primary : .secondary)
    }

    private var settingsHeader: some View {
        HStack(spacing: 12) {
            Image(systemName: selectedTab.systemImage)
                .font(.system(size: 18, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .frame(width: 38, height: 38)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.white.opacity(0.20), lineWidth: 0.8)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(selectedTab.title)
                    .font(.system(size: 21, weight: .semibold, design: .rounded))
                Text(selectedTab.subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text("\(viewModel.gridColumns)x\(viewModel.gridRows)")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .padding(.horizontal, 22)
        .padding(.top, 18)
        .padding(.bottom, 14)
    }

    @ViewBuilder
    private var selectedTabContent: some View {
        switch selectedTab {
        case .behavior:
            behaviorTab
        case .sources:
            sourcesTab
        case .hidden:
            hiddenAppsTab
        case .backup:
            backupTab
        case .system:
            systemTab
        }
    }

    private var behaviorTab: some View {
        Group {
            settingsSection("Appearance", systemImage: "circle.lefthalf.filled") {
                settingRow("Background", subtitle: "Use macOS material blur instead of a fully transparent sheet.") {
                    Picker(
                        "",
                        selection: Binding(
                            get: { viewModel.backgroundStyle },
                            set: { viewModel.setBackgroundStyle($0) }
                        )
                    ) {
                        ForEach(LauncherBackgroundStyle.allCases) { style in
                            Text(style.title).tag(style)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 190)
                }

                settingRow("Color Mode", subtitle: "Follow system appearance or lock LaunchGrid to light or dark.") {
                    Picker(
                        "",
                        selection: Binding(
                            get: { viewModel.colorSchemePreference },
                            set: { viewModel.setColorSchemePreference($0) }
                        )
                    ) {
                        ForEach(LauncherColorSchemePreference.allCases) { scheme in
                            Text(scheme.title).tag(scheme)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 190)
                }

                settingRow("Icon Style", subtitle: "Choose native icons or a softer rounded tile treatment.") {
                    Picker(
                        "",
                        selection: Binding(
                            get: { viewModel.iconStyle },
                            set: { viewModel.setIconStyle($0) }
                        )
                    ) {
                        ForEach(LauncherIconStyle.allCases) { style in
                            Text(style.title).tag(style)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 190)
                }

                settingRow("Background Blur", subtitle: "Adjust how strongly the desktop blurs through the material.") {
                    HStack(spacing: 10) {
                        Slider(
                            value: Binding(
                                get: { viewModel.backgroundBlurStrength },
                                set: { viewModel.setBackgroundBlurStrength($0) }
                            ),
                            in: 0.30...1.00
                        )
                        Text("\(Int(viewModel.backgroundBlurStrength * 100))%")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .frame(width: 38, alignment: .trailing)
                    }
                    .frame(width: 220)
                    .disabled(viewModel.backgroundStyle == .clear)
                }

                settingRow("Glass Tint", subtitle: "Tune the frosted tint while keeping desktop blur visible.") {
                    HStack(spacing: 10) {
                        Slider(
                            value: Binding(
                                get: { viewModel.backgroundTintOpacity },
                                set: { viewModel.setBackgroundTintOpacity($0) }
                            ),
                            in: 0...0.45
                        )
                        Text("\(Int(viewModel.backgroundTintOpacity * 100))%")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .frame(width: 38, alignment: .trailing)
                    }
                    .frame(width: 220)
                    .disabled(viewModel.backgroundStyle == .clear)
                }
            }

            settingsSection("Display", systemImage: "rectangle.inset.filled") {
                settingRow("Browsing Style", subtitle: "Paged mode behaves like Launchpad; scroll mode uses a continuous grid.") {
                    Picker(
                        "",
                        selection: Binding(
                            get: { viewModel.usesVerticalScroll ? "scroll" : "paged" },
                            set: { viewModel.setUsesVerticalScroll($0 == "scroll") }
                        )
                    ) {
                        Text("Paged").tag("paged")
                        Text("Scroll").tag("scroll")
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 190)
                }

                settingRow("Display Mode", subtitle: "Window mode stays bounded; full screen fills the active display.") {
                    Picker(
                        "",
                        selection: Binding(
                            get: { viewModel.launchesFullScreen ? "fullscreen" : "window" },
                            set: { viewModel.setLaunchesFullScreen($0 == "fullscreen") }
                        )
                    ) {
                        Text("Window").tag("window")
                        Text("Full Screen").tag("fullscreen")
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 190)
                }

                settingRow("Display Policy", subtitle: "Pick which screen LaunchGrid opens on when multiple displays are attached.") {
                    Picker(
                        "",
                        selection: Binding(
                            get: { viewModel.displayPolicy },
                            set: { viewModel.setDisplayPolicy($0) }
                        )
                    ) {
                        ForEach(LauncherDisplayPolicy.allCases) { policy in
                            Text(policy.title).tag(policy)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 190)
                }

                settingRow("Pinned Display", subtitle: pinnedDisplaySubtitle) {
                    actionButton("Pin Current", systemImage: "pin") {
                        viewModel.pinCurrentDisplay()
                    }
                    .frame(width: 150)
                }

                switchRow("Hide app names", subtitle: "Show icon-only pages.", value: viewModel.hideNames) {
                    viewModel.setHideNames($0)
                }

                switchRow("Show hidden apps in search", subtitle: "Hidden apps stay off the grid but can still be found.", value: viewModel.showHiddenAppsInSearch) {
                    viewModel.setShowHiddenAppsInSearch($0)
                }

                switchRow("Return to first page on reopen", subtitle: "Always open at page one.", value: viewModel.returnToFirstPageOnOpen) {
                    viewModel.setReturnToFirstPageOnOpen($0)
                }
            }

            settingsSection("Input", systemImage: "hand.tap") {
                switchRow("F4 shortcut", subtitle: "Use the hardware Launchpad key when available.", value: viewModel.enableF4Shortcut) {
                    viewModel.setEnableF4Shortcut($0)
                }

                switchRow("Command-Option-Space shortcut", subtitle: "Open LaunchGrid from anywhere.", value: viewModel.enableCommandOptionSpaceShortcut) {
                    viewModel.setEnableCommandOptionSpaceShortcut($0)
                }

                switchRow("Trackpad pinch gesture", subtitle: "Pinch in to show and pinch out to close.", value: viewModel.enableTrackpadGesture) {
                    viewModel.setEnableTrackpadGesture($0)
                }

                settingRow("Pinch Sensitivity", subtitle: "Lower values trigger faster; higher values require a larger pinch.") {
                    HStack(spacing: 10) {
                        Slider(
                            value: Binding(
                                get: { viewModel.trackpadGestureSensitivity },
                                set: { viewModel.setTrackpadGestureSensitivity($0) }
                            ),
                            in: 0.18...0.70
                        )
                        Text(String(format: "%.2f", viewModel.trackpadGestureSensitivity))
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .frame(width: 38, alignment: .trailing)
                    }
                    .frame(width: 220)
                    .disabled(!viewModel.enableTrackpadGesture)
                }

                switchRow("Open hot corner", subtitle: "Move the pointer into the open corner to show LaunchGrid.", value: viewModel.hotCornerEnabled) {
                    viewModel.setHotCornerEnabled($0)
                }

                settingRow("Open Corner", subtitle: viewModel.hotCornerEnabled ? "Currently active on \(viewModel.hotCorner.title)." : "Enable the open corner before choosing a corner.") {
                    Picker(
                        "",
                        selection: Binding(
                            get: { viewModel.hotCorner },
                            set: { viewModel.setHotCorner($0) }
                        )
                    ) {
                        ForEach(HotCorner.allCases) { corner in
                            Text(corner.title).tag(corner)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 190)
                    .disabled(!viewModel.hotCornerEnabled)
                }

                switchRow("Close hot corner", subtitle: "Use a separate corner to hide LaunchGrid and settings.", value: viewModel.hotCornerCloseEnabled) {
                    viewModel.setHotCornerCloseEnabled($0)
                }

                settingRow("Close Corner", subtitle: viewModel.hotCornerCloseEnabled ? "Currently active on \(viewModel.hotCornerClose.title)." : "Enable the close corner before choosing a corner.") {
                    Picker(
                        "",
                        selection: Binding(
                            get: { viewModel.hotCornerClose },
                            set: { viewModel.setHotCornerClose($0) }
                        )
                    ) {
                        ForEach(HotCorner.allCases) { corner in
                            Text(corner.title).tag(corner)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 190)
                    .disabled(!viewModel.hotCornerCloseEnabled)
                }

                settingRow("Corner Delay", subtitle: "Use 0.00s for instant hot corner activation.") {
                    HStack(spacing: 10) {
                        Slider(
                            value: Binding(
                                get: { viewModel.hotCornerTriggerDelay },
                                set: { viewModel.setHotCornerTriggerDelay($0) }
                            ),
                            in: 0.00...1.20
                        )
                        Text(hotCornerDelayText)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .frame(width: 54, alignment: .trailing)
                    }
                    .frame(width: 220)
                    .disabled(!viewModel.hotCornerEnabled && !viewModel.hotCornerCloseEnabled)
                }

                switchRow("Option-Delete complete uninstall", subtitle: "In edit mode, Option-Delete opens the uninstall confirmation.", value: viewModel.enableOptionUninstallMode) {
                    viewModel.setEnableOptionUninstallMode($0)
                }
            }

            gridSection
            layoutSection
        }
    }

    private var gridSection: some View {
        settingsSection("Grid", systemImage: "square.grid.3x3") {
            settingRow("Preset", subtitle: "Choose a dense grid that still keeps icon labels readable.") {
                Picker(
                    "",
                    selection: Binding(
                        get: { "\(viewModel.gridColumns)x\(viewModel.gridRows)" },
                        set: { value in
                            let parts = value.split(separator: "x").compactMap { Int($0) }
                            guard parts.count == 2 else {
                                return
                            }
                            viewModel.setGridPreset(columns: parts[0], rows: parts[1])
                        }
                    )
                ) {
                    Text("7 x 5").tag("7x5")
                    Text("8 x 5").tag("8x5")
                    Text("9 x 5").tag("9x5")
                    Text("10 x 5").tag("10x5")
                    Text("7 x 6").tag("7x6")
                    Text("8 x 6").tag("8x6")
                    Text("9 x 6").tag("9x6")
                    Text("10 x 6").tag("10x6")
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(width: 190)
            }

            settingRow("Columns", subtitle: "Horizontal app count per page.") {
                Stepper(
                    "\(viewModel.gridColumns)",
                    value: Binding(
                        get: { viewModel.gridColumns },
                        set: { viewModel.setGridColumns($0) }
                    ),
                    in: 5...10
                )
                .frame(width: 128)
            }

            settingRow("Rows", subtitle: "Vertical app count per page.") {
                Stepper(
                    "\(viewModel.gridRows)",
                    value: Binding(
                        get: { viewModel.gridRows },
                        set: { viewModel.setGridRows($0) }
                    ),
                    in: 3...6
                )
                .frame(width: 128)
            }
        }
    }

    private var layoutSection: some View {
        settingsSection("Reorganize Layout", systemImage: "arrow.up.arrow.down.square") {
            settingRow("Sort By", subtitle: "Rebuild the visible order with a predictable rule.") {
                Picker(
                    "",
                    selection: Binding(
                        get: { viewModel.sortMethod },
                        set: { viewModel.setSortMethod($0) }
                    )
                ) {
                    ForEach(LayoutSortMethod.allCases) { method in
                        Text(method.title).tag(method)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(width: 190)
            }

            settingRow("Sort Order", subtitle: "Apply ascending or descending order.") {
                Picker(
                    "",
                    selection: Binding(
                        get: { viewModel.sortDirection },
                        set: { viewModel.setSortDirection($0) }
                    )
                ) {
                    ForEach(LayoutSortDirection.allCases) { direction in
                        Text(direction.title).tag(direction)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 190)
            }

            settingRow("Folder Placement", subtitle: "Choose where folders appear after reorganizing.") {
                Picker(
                    "",
                    selection: Binding(
                        get: { viewModel.folderPlacement },
                        set: { viewModel.setFolderPlacement($0) }
                    )
                ) {
                    ForEach(FolderPlacement.allCases) { placement in
                        Text(placement.title).tag(placement)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(width: 190)
            }

            switchRow("Also sort folder contents", subtitle: "Apply the same sort inside each folder.", value: viewModel.sortsFolderContents) {
                viewModel.setSortsFolderContents($0)
            }

            actionGrid {
                actionButton("Apply", systemImage: "checkmark") {
                    viewModel.reorganizeLayout()
                }
                actionButton("Ungroup", systemImage: "square.grid.3x3.slash") {
                    viewModel.ungroupAllFolders()
                }
                .disabled(viewModel.folders.isEmpty)
                actionButton("Native Layout", systemImage: "square.grid.3x3") {
                    viewModel.importNativeLaunchpadLayout()
                }
                actionButton("LaunchOS Layout", systemImage: "square.grid.3x3.topleft.filled") {
                    viewModel.importLaunchOSLayout()
                }
                actionButton("Reset", systemImage: "arrow.counterclockwise", isDestructive: true) {
                    viewModel.resetLayout()
                }
            }
        }
    }

    private var sourcesTab: some View {
        Group {
            settingsSection("Default Sources", systemImage: "internaldrive") {
                sourcePill("/Applications")
                sourcePill("~/Applications")
                sourcePill("/System/Applications")
            }

            settingsSection("Custom Sources", systemImage: "folder.badge.plus") {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Application folders")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Add folders that contain .app bundles.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    actionButton("Add Folder", systemImage: "plus") {
                        viewModel.addCustomSource()
                    }
                }

                if viewModel.customSourcePaths.isEmpty {
                    emptyPanel("No custom folders", systemImage: "folder", detail: "Default macOS application locations are still indexed.")
                } else {
                    VStack(spacing: 8) {
                        ForEach(viewModel.customSourcePaths, id: \.self) { path in
                            removablePathRow(path: path, systemImage: "folder") {
                                viewModel.removeCustomSource(path)
                            }
                        }
                    }
                }
            }

            settingsSection("Custom Apps", systemImage: "app.badge") {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Standalone apps and aliases")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Pin a specific .app bundle, alias, or symlink outside the default folders.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    actionButton("Add App", systemImage: "plus") {
                        viewModel.chooseCustomApp()
                    }
                    .frame(width: 128)
                }

                if viewModel.customAppPaths.isEmpty {
                    emptyPanel("No standalone apps", systemImage: "app", detail: "Add .app bundles or aliases that should always appear.")
                } else {
                    VStack(spacing: 8) {
                        ForEach(viewModel.customAppPaths, id: \.self) { path in
                            removablePathRow(path: path, systemImage: "app") {
                                viewModel.removeCustomApp(path)
                            }
                        }
                    }
                }
            }

            settingsSection("App Management", systemImage: "arrow.triangle.2.circlepath") {
                switchRow("Auto-refresh icons", subtitle: "Clear cached icons whenever the app index is rebuilt.", value: viewModel.autoRefreshIcons) {
                    viewModel.setAutoRefreshIcons($0)
                }

                integrationStatusRow(
                    title: "Alias support",
                    value: "Enabled",
                    isActive: true
                )

                integrationStatusRow(
                    title: "Duplicate handling",
                    value: "Bundle ID, resolved path",
                    isActive: true
                )
            }
        }
    }

    private var hiddenAppsTab: some View {
        settingsSection("Hidden Apps", systemImage: "eye.slash") {
            if viewModel.hiddenApps.isEmpty {
                emptyPanel("No hidden apps", systemImage: "eye", detail: "Apps hidden from the grid will appear here.")
            } else {
                VStack(spacing: 8) {
                    ForEach(viewModel.hiddenApps) { app in
                        HStack(spacing: 10) {
                            appIcon(path: app.launchPath)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(app.displayName)
                                    .font(.system(size: 13, weight: .semibold))
                                    .lineLimit(1)
                                Text(app.bundleIdentifier ?? app.launchPath)
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }

                            Spacer()

                            Button("Show") {
                                viewModel.show(app)
                            }
                            .buttonStyle(.bordered)
                        }
                        .padding(10)
                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
        }
    }

    private var backupTab: some View {
        Group {
            settingsSection("Layout Backup", systemImage: "externaldrive") {
                HStack(spacing: 10) {
                    actionButton("Export Backup", systemImage: "square.and.arrow.up") {
                        viewModel.exportBackup()
                    }

                    actionButton("Import Backup", systemImage: "square.and.arrow.down") {
                        viewModel.importBackup()
                    }
                }
            }

            settingsSection("Import Layout", systemImage: "square.grid.3x3") {
                actionGrid {
                    actionButton("Native Launchpad", systemImage: "square.grid.3x3") {
                        viewModel.importNativeLaunchpadLayout()
                    }
                    actionButton("LaunchOS", systemImage: "square.grid.3x3.topleft.filled") {
                        viewModel.importLaunchOSLayout()
                    }
                    actionButton("Reset Layout", systemImage: "arrow.counterclockwise", isDestructive: true) {
                        viewModel.resetLayout()
                    }
                }
            }
        }
    }

    private var systemTab: some View {
        Group {
            settingsSection("Menu & Dock", systemImage: "menubar.rectangle") {
                switchRow("Show menu bar icon", subtitle: "Keep a LaunchGrid icon in the macOS menu bar for quick access.", value: viewModel.showMenuBarIcon) {
                    viewModel.setShowMenuBarIcon($0)
                }

                switchRow("Show Dock icon", subtitle: "Show LaunchGrid as a normal Dock application.", value: viewModel.showDockIcon) {
                    viewModel.setShowDockIcon($0)
                }

                switchRow("Hide system Dock while active", subtitle: "Temporarily auto-hide the macOS Dock while LaunchGrid is open.", value: viewModel.hideSystemDock) {
                    viewModel.setHideSystemDock($0)
                }
            }

            settingsSection("Status", systemImage: "checklist") {
                integrationStatusRow(
                    title: "Menu Bar",
                    value: viewModel.showMenuBarIcon ? "Visible" : "Hidden",
                    isActive: viewModel.showMenuBarIcon
                )
                integrationStatusRow(
                    title: "Hot Corner",
                    value: hotCornerStatusText,
                    isActive: viewModel.hotCornerEnabled || viewModel.hotCornerCloseEnabled
                )
                integrationStatusRow(
                    title: "Shortcuts",
                    value: shortcutStatusText,
                    isActive: viewModel.enableF4Shortcut || viewModel.enableCommandOptionSpaceShortcut
                )
                integrationStatusRow(
                    title: "Trackpad",
                    value: viewModel.enableTrackpadGesture ? "Pinch active" : "Disabled",
                    isActive: viewModel.enableTrackpadGesture
                )
                integrationStatusRow(
                    title: "Dock Icon",
                    value: viewModel.showDockIcon ? "Visible" : "Hidden",
                    isActive: viewModel.showDockIcon
                )
            }

            settingsSection("System Settings", systemImage: "gearshape") {
                actionGrid {
                    actionButton("Accessibility", systemImage: "figure") {
                        viewModel.openAccessibilitySettings()
                    }
                    actionButton("Full Disk Access", systemImage: "lock.shield") {
                        viewModel.openFullDiskAccessSettings()
                    }
                    actionButton("Reveal App", systemImage: "app.dashed") {
                        viewModel.revealLaunchGridBundle()
                    }
                }
            }
        }
    }

    private var statusStrip: some View {
        HStack(spacing: 10) {
            Text(viewModel.statusMessage)
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer()

            Label(viewModel.usesVerticalScroll ? "Scroll" : "Paged", systemImage: viewModel.usesVerticalScroll ? "scroll" : "rectangle.split.3x1")
            Label("\(viewModel.visiblePages.count) pages", systemImage: "circle.grid.cross")
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
        .frame(height: 38)
        .background(
            Rectangle()
                .fill(Color(nsColor: .windowBackgroundColor).opacity(0.12))
        )
    }

    private func settingsSection<Content: View>(
        _ title: String,
        systemImage: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 20)
                Text(title)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                Spacer()
            }

            VStack(spacing: 8) {
                content()
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .background(
            LinearGradient(
                colors: [.white.opacity(0.13), .black.opacity(0.025)],
                startPoint: .top,
                endPoint: .bottom
            ),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.20), lineWidth: 0.8)
        )
    }

    private func settingRow<Control: View>(
        _ title: String,
        subtitle: String,
        @ViewBuilder control: () -> Control
    ) -> some View {
        HStack(alignment: .center, spacing: 18) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            control()
                .frame(minWidth: 150, alignment: .trailing)
        }
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) {
            Divider()
                .opacity(0.30)
        }
    }

    private func switchRow(
        _ title: String,
        subtitle: String,
        value: Bool,
        onChange: @escaping (Bool) -> Void
    ) -> some View {
        settingRow(title, subtitle: subtitle) {
            Toggle(
                "",
                isOn: Binding(
                    get: { value },
                    set: { onChange($0) }
                )
            )
            .labelsHidden()
            .toggleStyle(.switch)
        }
    }

    private func actionGrid<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 132), spacing: 9)],
            alignment: .leading,
            spacing: 9
        ) {
            content()
        }
        .padding(.top, 4)
    }

    private func actionButton(
        _ title: String,
        systemImage: String,
        isDestructive: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .lineLimit(1)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity)
                .frame(height: 32)
        }
        .buttonStyle(SettingsActionButtonStyle(isDestructive: isDestructive))
    }

    private func sourcePill(_ path: String) -> some View {
        HStack(spacing: 9) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Color.accentColor)
            Text(path)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 10)
        .frame(height: 32)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func removablePathRow(path: String, systemImage: String, onRemove: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 24, height: 24)
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            Text(path)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer()

            Button(action: onRemove) {
                Image(systemName: "minus.circle.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Remove source")
        }
        .padding(10)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func emptyPanel(_ title: String, systemImage: String, detail: String) -> some View {
        HStack(spacing: 11) {
            Image(systemName: systemImage)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 36, height: 36)
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 11, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(12)
        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
    }

    private func statusBadge(_ title: String, systemImage: String, isActive: Bool) -> some View {
        Label(title, systemImage: systemImage)
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .foregroundStyle(isActive ? Color.accentColor : Color.secondary)
            .padding(.horizontal, 9)
            .frame(height: 26)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }

    private func integrationStatusRow(title: String, value: String, isActive: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: isActive ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(isActive ? Color.accentColor : Color.secondary)
                .frame(width: 18)

            Text(title)
                .font(.system(size: 13, weight: .semibold))

            Spacer()

            Text(value)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.vertical, 9)
        .overlay(alignment: .bottom) {
            Divider()
                .opacity(0.30)
        }
    }

    private func appIcon(path: String) -> some View {
        Image(nsImage: iconCache.icon(forFile: path))
        .resizable()
        .aspectRatio(contentMode: .fit)
        .frame(width: 34, height: 34)
    }

    private var shortcutStatusText: String {
        var enabled: [String] = []
        if viewModel.enableF4Shortcut {
            enabled.append("F4")
        }
        if viewModel.enableCommandOptionSpaceShortcut {
            enabled.append("Command-Option-Space")
        }
        return enabled.isEmpty ? "Disabled" : enabled.joined(separator: ", ")
    }

    private var pinnedDisplaySubtitle: String {
        if let displayID = viewModel.pinnedDisplayID {
            return "Pinned display ID \(displayID). Re-pin while the pointer is on another display to change it."
        }
        return "Pin the display currently under the pointer."
    }

    private var hotCornerStatusText: String {
        var parts: [String] = []
        if viewModel.hotCornerEnabled {
            parts.append("Open \(viewModel.hotCorner.title)")
        }
        if viewModel.hotCornerCloseEnabled {
            parts.append("Close \(viewModel.hotCornerClose.title)")
        }
        return parts.isEmpty ? "Disabled" : parts.joined(separator: ", ")
    }

    private var hotCornerDelayText: String {
        viewModel.hotCornerTriggerDelay <= 0.005
            ? "Instant"
            : String(format: "%.2fs", viewModel.hotCornerTriggerDelay)
    }
}

private struct SettingsActionButtonStyle: ButtonStyle {
    let isDestructive: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isDestructive ? Color.red : Color.primary.opacity(0.82))
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke((isDestructive ? Color.red : Color.white).opacity(configuration.isPressed ? 0.18 : 0.24), lineWidth: 0.8)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

@MainActor
private final class SettingsIconCache: ObservableObject {
    private var icons: [String: NSImage] = [:]

    func icon(forFile path: String) -> NSImage {
        if let icon = icons[path] {
            return icon
        }

        let icon = rasterizedIcon(forFile: path)
        icons[path] = icon
        return icon
    }

    private func rasterizedIcon(forFile path: String) -> NSImage {
        let targetSize = NSSize(width: 36, height: 36)
        let scale = min(max(NSScreen.main?.backingScaleFactor ?? 2, 1), 2)
        let pixelSize = max(1, Int(targetSize.width * scale))

        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixelSize,
            pixelsHigh: pixelSize,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            let image = NSWorkspace.shared.icon(forFile: path)
            image.size = targetSize
            return image
        }

        bitmap.size = targetSize
        let previousContext = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSGraphicsContext.current?.imageInterpolation = .high
        NSColor.clear.setFill()
        NSRect(origin: .zero, size: targetSize).fill()

        let source = NSWorkspace.shared.icon(forFile: path)
        source.size = targetSize
        source.draw(
            in: NSRect(origin: .zero, size: targetSize),
            from: .zero,
            operation: .sourceOver,
            fraction: 1,
            respectFlipped: false,
            hints: [.interpolation: NSImageInterpolation.high]
        )
        NSGraphicsContext.current = previousContext

        let image = NSImage(size: targetSize)
        image.addRepresentation(bitmap)
        return image
    }
}
