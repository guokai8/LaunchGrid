import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject var viewModel: LaunchGridViewModel
    @State private var renameTarget: AppInfo?
    @State private var renameFolderTarget: LaunchFolder?
    @FocusState private var searchFocused: Bool

    var body: some View {
        ZStack {
            LaunchSurface(
                style: viewModel.backgroundStyle,
                tintOpacity: viewModel.backgroundTintOpacity,
                blurStrength: viewModel.backgroundBlurStrength
            )

            VStack(spacing: 0) {
                toolbar
                    .padding(.top, 20)

                launcherGrid
                    .frame(maxWidth: 1100, maxHeight: .infinity)
                    .padding(.horizontal, 28)
                    .padding(.top, 10)
                    .padding(.bottom, 16)
            }

            windowDragRegions

            if let folder = viewModel.openedFolder {
                FolderOverlayView(
                    folder: folder,
                    apps: viewModel.openedFolderApps,
                    hideNames: viewModel.hideNames,
                    iconStyle: viewModel.iconStyle,
                    onClose: { viewModel.closeFolder() },
                    onRename: { renameFolderTarget = folder },
                    onUngroup: { viewModel.ungroupFolder(folder) },
                    onLaunch: { viewModel.launch($0) },
                    onRemove: { viewModel.removeAppFromFolder($0) },
                    onMove: { appID, index in viewModel.moveAppInFolder(appID, folderID: folder.id, toIndex: index) }
                )
                .transition(.opacity.combined(with: .scale(scale: 0.985)))
            }
        }
        .background(launcherWindowChrome)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(launcherWindowBorder)
        .foregroundStyle(.primary)
        .preferredColorScheme(viewModel.colorSchemePreference.preferredColorScheme)
        .sheet(item: $renameTarget) { app in
            RenameSheet(app: app) { newName in
                viewModel.rename(app, to: newName)
            }
        }
        .sheet(item: $renameFolderTarget) { folder in
            FolderRenameSheet(folder: folder) { newName in
                viewModel.renameFolder(folder, to: newName)
            }
        }
        .onChange(of: viewModel.searchText) { _, _ in
            viewModel.setPage(0)
        }
        .onAppear {
            focusSearchSoon()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            if viewModel.returnToFirstPageOnOpen {
                viewModel.setPage(0)
            }
            focusSearchSoon()
        }
    }

    private var launcherWindowChrome: some View {
        RoundedRectangle(cornerRadius: 30, style: .continuous)
            .fill(Color(nsColor: .windowBackgroundColor).opacity(0.06))
            .overlay(
                LinearGradient(
                    colors: [
                        .white.opacity(0.10),
                        .clear,
                        .black.opacity(0.035)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                LinearGradient(
                    colors: [.white.opacity(0.09), .clear],
                    startPoint: .top,
                    endPoint: .center
                )
            )
    }

    private var windowDragRegions: some View {
        GeometryReader { proxy in
            let protectedToolbarWidth: CGFloat = 590
            let sideWidth = max(0, (proxy.size.width - protectedToolbarWidth) / 2)

            ZStack(alignment: .top) {
                WindowDragHandle()
                    .frame(height: 16)
                    .frame(maxWidth: .infinity)

                HStack(spacing: 0) {
                    WindowDragHandle()
                        .frame(width: sideWidth, height: 76)

                    Spacer(minLength: protectedToolbarWidth)

                    WindowDragHandle()
                        .frame(width: sideWidth, height: 76)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityHidden(true)
    }

    private var launcherWindowBorder: some View {
        RoundedRectangle(cornerRadius: 30, style: .continuous)
            .strokeBorder(
                LinearGradient(
                    colors: [.white.opacity(0.28), .white.opacity(0.08), .black.opacity(0.08)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.8
            )
    }

    private var toolbar: some View {
        HStack(spacing: 8) {
            searchField

            iconButton(systemName: viewModel.isRefreshing ? "arrow.triangle.2.circlepath" : "arrow.clockwise", help: "Refresh Apps") {
                Task {
                    await viewModel.refreshApps()
                }
            }

            iconButton(systemName: "slider.horizontal.3", help: "Settings") {
                NotificationCenter.default.post(name: .launchGridShowSettings, object: nil)
            }
        }
        .padding(6)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .background(
            LinearGradient(
                colors: [.white.opacity(0.13), .black.opacity(0.035)],
                startPoint: .top,
                endPoint: .bottom
            ),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.white.opacity(0.20), lineWidth: 0.8)
        )
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.secondary.opacity(0.9))

            TextField("Search", text: $viewModel.searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .focused($searchFocused)
                .onSubmit {
                    viewModel.launchFirstVisibleApp()
                }

            if !viewModel.searchText.isEmpty {
                Button {
                    viewModel.searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Clear search")
            }
        }
        .padding(.horizontal, 13)
        .frame(width: 430, height: 38)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .background(
            LinearGradient(
                colors: [.white.opacity(0.16), .black.opacity(0.015)],
                startPoint: .top,
                endPoint: .bottom
            ),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(.white.opacity(0.24), lineWidth: 1)
        )
    }

    private func iconButton(systemName: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .semibold))
                .frame(width: 38, height: 38)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .background(
                    LinearGradient(
                        colors: [.white.opacity(0.12), .black.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(.white.opacity(0.20), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary.opacity(0.72))
        .help(help)
    }

    private var pagedGrid: some View {
        VStack(spacing: 18) {
            LauncherCanvasView(
                viewModel: viewModel,
                onRename: { renameTarget = $0 },
                onRenameFolder: { renameFolderTarget = $0 },
                onEscape: { handleEscape() },
                onFocusSearch: { searchFocused = true }
            )
            .frame(minHeight: 430)
            .contentShape(Rectangle())

            Spacer(minLength: 4)

            if !viewModel.usesVerticalScroll {
                pageControls
            }
        }
        .animation(.smooth(duration: 0.20), value: viewModel.currentPage)
    }

    private var launcherGrid: some View {
        pagedGrid
    }

    private var pageControls: some View {
        HStack(spacing: 7) {
            ForEach(0..<max(viewModel.visiblePages.count, 1), id: \.self) { index in
                Button {
                    viewModel.setPage(index)
                } label: {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(Color.primary.opacity(index == viewModel.currentPage ? 0.46 : 0.16))
                        .frame(width: index == viewModel.currentPage ? 18 : 7, height: 6)
                }
                .buttonStyle(.plain)
                .help("Page \(index + 1)")
            }
        }
        .padding(.horizontal, 10)
        .frame(minWidth: 76)
        .frame(height: 24)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .opacity(viewModel.visiblePages.count > 1 ? 1 : 0)
    }

    private func handleEscape() {
        if viewModel.openedFolder != nil {
            viewModel.closeFolder()
        } else if !viewModel.searchText.isEmpty {
            viewModel.searchText = ""
        } else {
            NotificationCenter.default.post(name: .launchGridHideLauncher, object: nil)
        }
    }

    private func focusSearchSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            searchFocused = true
        }
    }
}

private struct WindowDragHandle: NSViewRepresentable {
    func makeNSView(context: Context) -> WindowDragHandleView {
        WindowDragHandleView()
    }

    func updateNSView(_ nsView: WindowDragHandleView, context: Context) {}
}

private final class WindowDragHandleView: NSView {
    override var mouseDownCanMoveWindow: Bool {
        true
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        guard let window else {
            return
        }
        window.makeKeyAndOrderFront(nil)
        window.performDrag(with: event)
    }
}

struct LaunchSurface: View {
    let style: LauncherBackgroundStyle
    let tintOpacity: Double
    let blurStrength: Double

    var body: some View {
        ZStack {
            switch style {
            case .liquidGlass:
                VisualEffectView(material: .underWindowBackground, blendingMode: .behindWindow)
                    .opacity(blurStrength)
                    .ignoresSafeArea()
                Color(nsColor: .controlBackgroundColor)
                    .opacity(max(tintOpacity, 0.12))
                    .ignoresSafeArea()
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.10),
                        Color.clear,
                        Color.black.opacity(0.055)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                    .ignoresSafeArea()
            case .darkGlass:
                VisualEffectView(material: .underWindowBackground, blendingMode: .behindWindow)
                    .opacity(blurStrength)
                    .ignoresSafeArea()
                Color.black
                    .opacity(max(tintOpacity, 0.28))
                    .ignoresSafeArea()
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.12),
                        Color.clear,
                        Color.black.opacity(0.24)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            case .clear:
                Color.clear
                    .ignoresSafeArea()
            }
        }
        .contentShape(Rectangle())
    }
}

struct RenameSheet: View {
    let app: AppInfo
    let onSave: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name: String

    init(app: AppInfo, onSave: @escaping (String) -> Void) {
        self.app = app
        self.onSave = onSave
        self._name = State(initialValue: app.displayName)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Rename")
                .font(.title3.weight(.semibold))

            TextField("Name", text: $name)
                .textFieldStyle(.roundedBorder)

            HStack {
                Spacer()
                Button("Cancel") {
                    dismiss()
                }
                Button("Save") {
                    onSave(name)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 360)
    }
}

struct FolderOverlayView: View {
    let folder: LaunchFolder
    let apps: [AppInfo]
    let hideNames: Bool
    let iconStyle: LauncherIconStyle
    let onClose: () -> Void
    let onRename: () -> Void
    let onUngroup: () -> Void
    let onLaunch: (AppInfo) -> Void
    let onRemove: (AppInfo) -> Void
    let onMove: (String, Int) -> Void

    @State private var draggingAppID: String?

    private var columns: [GridItem] {
        Array(repeating: GridItem(.fixed(96), spacing: 14), count: 4)
    }

    var body: some View {
        ZStack {
            VisualEffectView(material: .hudWindow, blendingMode: .withinWindow)
                .opacity(0.74)
                .ignoresSafeArea()
                .onTapGesture(perform: onClose)

            VStack(spacing: 16) {
                HStack(spacing: 10) {
                    Button(action: onRename) {
                        Text(folder.name)
                            .font(.system(size: 20, weight: .medium, design: .rounded))
                            .lineLimit(1)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Rename Folder")

                    Text("\(apps.count)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Spacer()

                    Button(action: onRename) {
                        Image(systemName: "pencil")
                            .frame(width: 30, height: 30)
                    }
                    .buttonStyle(SoftIconButtonStyle())
                    .help("Rename")

                    Button(action: onUngroup) {
                        Image(systemName: "square.grid.3x3.slash")
                            .frame(width: 30, height: 30)
                    }
                    .buttonStyle(SoftIconButtonStyle())
                    .help("Ungroup")

                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .frame(width: 30, height: 30)
                    }
                    .buttonStyle(SoftIconButtonStyle())
                    .help("Close")
                }

                ScrollView {
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(apps) { app in
                            FolderAppTile(
                                app: app,
                                hideName: hideNames,
                                iconStyle: iconStyle,
                                onLaunch: { onLaunch(app) },
                                onRemove: { onRemove(app) }
                            )
                            .opacity(draggingAppID == app.id ? 0.45 : 1)
                            .onDrag {
                                draggingAppID = app.id
                                return NSItemProvider(object: app.id as NSString)
                            }
                            .onDrop(
                                of: [.plainText],
                                delegate: FolderAppDropDelegate(
                                    targetApp: app,
                                    apps: apps,
                                    draggingAppID: $draggingAppID,
                                    onMove: onMove
                                )
                            )
                        }
                    }
                    .padding(.vertical, 2)
                    .animation(.smooth(duration: 0.18), value: apps.map(\.id))
                }
                .frame(maxHeight: 430)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .frame(width: 520)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .background(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.15),
                        Color.clear,
                        Color.black.opacity(0.045)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 22, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.white.opacity(0.22), lineWidth: 0.8)
            )
        }
    }
}

struct FolderAppTile: View {
    let app: AppInfo
    let hideName: Bool
    let iconStyle: LauncherIconStyle
    let onLaunch: () -> Void
    let onRemove: () -> Void

    var body: some View {
        Button(action: onLaunch) {
            VStack(spacing: 7) {
                ZStack {
                    Image(nsImage: icon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: iconStyle == .compact ? 48 : 54, height: iconStyle == .compact ? 48 : 54)
                }
                .frame(width: 68, height: 68)

                if !hideName {
                    Text(app.displayName)
                        .font(.system(size: 11, weight: .medium))
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .frame(width: 86, height: 28, alignment: .top)
                }
            }
            .frame(width: 96, height: hideName ? 74 : 96)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Open", action: onLaunch)
            Button("Remove from Folder", action: onRemove)
        }
        .help(app.launchPath)
    }

    private var icon: NSImage {
        let image = NSWorkspace.shared.icon(forFile: app.launchPath)
        image.size = NSSize(width: 64, height: 64)
        return image
    }
}

private struct FolderAppDropDelegate: DropDelegate {
    let targetApp: AppInfo
    let apps: [AppInfo]
    @Binding var draggingAppID: String?
    let onMove: (String, Int) -> Void

    func dropEntered(info: DropInfo) {
        guard let draggingAppID,
              draggingAppID != targetApp.id,
              let targetIndex = apps.firstIndex(where: { $0.id == targetApp.id }) else {
            return
        }
        onMove(draggingAppID, targetIndex)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggingAppID = nil
        return true
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }
}

struct FolderRenameSheet: View {
    let folder: LaunchFolder
    let onSave: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name: String

    init(folder: LaunchFolder, onSave: @escaping (String) -> Void) {
        self.folder = folder
        self.onSave = onSave
        self._name = State(initialValue: folder.name)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Rename Folder")
                .font(.title3.weight(.semibold))

            TextField("Name", text: $name)
                .textFieldStyle(.roundedBorder)

            HStack {
                Spacer()
                Button("Cancel") {
                    dismiss()
                }
                Button("Save") {
                    onSave(name)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 360)
    }
}

struct VisualEffectView: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

private extension LauncherColorSchemePreference {
    var preferredColorScheme: ColorScheme? {
        switch self {
        case .system:
            return nil
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }
}

struct SoftIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.primary.opacity(configuration.isPressed ? 0.52 : 0.76))
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(.primary.opacity(configuration.isPressed ? 0.05 : 0.08), lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}
