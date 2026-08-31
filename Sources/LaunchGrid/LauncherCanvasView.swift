import AppKit
import QuartzCore
import SwiftUI

struct LauncherCanvasView: NSViewRepresentable {
    @ObservedObject var viewModel: LaunchGridViewModel
    var onRename: (AppInfo) -> Void
    var onRenameFolder: (LaunchFolder) -> Void
    var onEscape: () -> Void
    var onFocusSearch: () -> Void

    func makeNSView(context: Context) -> LauncherCanvasNSView {
        let view = LauncherCanvasNSView()
        updateNSView(view, context: context)
        return view
    }

    func updateNSView(_ nsView: LauncherCanvasNSView, context: Context) {
        nsView.configure(
            items: viewModel.visibleItems,
            folders: viewModel.folders,
            currentPage: viewModel.currentPage,
            columns: viewModel.gridColumns,
            rows: viewModel.gridRows,
            usesVerticalScroll: viewModel.usesVerticalScroll,
            hideNames: viewModel.hideNames,
            iconStyle: viewModel.iconStyle,
            enableOptionUninstallMode: viewModel.enableOptionUninstallMode,
            onLaunch: { app in viewModel.launch(app) },
            onOpenFolder: { folder in viewModel.openFolder(folder.id) },
            onCreateSingleAppFolder: { app in viewModel.createFolder(containing: app) },
            onRename: onRename,
            onResetName: { app in viewModel.resetName(app) },
            onHide: { app in viewModel.hide(app) },
            onShow: { app in viewModel.show(app) },
            onRenameFolder: onRenameFolder,
            onUngroupFolder: { folder in viewModel.ungroupFolder(folder) },
            onReveal: { app in viewModel.revealInFinder(app) },
            onMoveToTrash: { app in viewModel.moveAppToTrash(app) },
            onCompleteUninstall: { app in viewModel.completeUninstall(app) },
            onAddToDock: { app in viewModel.addToDock(app) },
            onRefreshIcon: { app in viewModel.refreshIcon(for: app) },
            onCheckForUpdates: { app in viewModel.checkForUpdates(app) },
            onMoveAppToFolder: { app, folderID in viewModel.moveApp(app, toFolder: folderID) },
            onMoveAppToTopLevel: { app in viewModel.moveAppToTopLevel(app) },
            onMove: { draggedID, targetID in viewModel.moveItem(draggedID, before: targetID) },
            onMoveToIndex: { draggedID, index in viewModel.moveItem(draggedID, toIndex: index) },
            onCreateFolder: { firstID, secondID in viewModel.createFolder(with: firstID, and: secondID) },
            onAddToFolder: { appID, folderID in
                guard let app = viewModel.apps.first(where: { $0.id == appID }) else {
                    return
                }
                viewModel.addApp(app, toFolder: folderID)
            },
            onOpenSettings: {
                NotificationCenter.default.post(name: .launchGridShowSettings, object: nil)
            },
            onRefresh: {
                Task {
                    await viewModel.refreshApps()
                }
            },
            onReorganize: { viewModel.reorganizeLayout() },
            onToggleBrowsingStyle: { viewModel.setUsesVerticalScroll(!viewModel.usesVerticalScroll) },
            onExportBackup: { viewModel.exportBackup() },
            onImportBackup: { viewModel.importBackup() },
            onPageChanged: { page in viewModel.setPage(page) },
            onClose: {
                NotificationCenter.default.post(name: .launchGridHideLauncher, object: nil)
            },
            onEscape: onEscape,
            onFocusSearch: onFocusSearch,
            onLaunchFirst: { viewModel.launchFirstVisibleApp() }
        )
    }
}

final class LauncherCanvasNSView: NSView {
    private struct GridMetrics {
        let columns: Int
        let rows: Int
        let cellWidth: CGFloat
        let cellHeight: CGFloat
        let origin: CGPoint
        let iconSize: CGFloat
    }

    private var items: [LauncherDisplayItem] = []
    private var folders: [LaunchFolder] = []
    private var currentPage = 0
    private var columns = 7
    private var rows = 4
    private var usesVerticalScroll = false
    private var verticalOffsetY: CGFloat = 0
    private var hideNames = false
    private var iconStyle: LauncherIconStyle = .native
    private var enableOptionUninstallMode = true

    private var hoveredAppID: String?
    private var selectedItemID: String?
    private var iconCache: [String: NSImage] = [:]
    private var iconCacheAccessOrder: [String] = []
    private var trackingArea: NSTrackingArea?

    private var scrollAccumulator: CGFloat = 0
    private var scrollVelocityX: CGFloat = 0
    private var lastScrollSampleAt: CFTimeInterval = 0
    private var scrollSettleTimer: Timer?
    private var verticalScrollVelocity: CGFloat = 0
    private var lastVerticalScrollSampleAt: CFTimeInterval = 0
    private var verticalMomentumTimer: Timer?
    private var verticalMomentumLastAt: CFTimeInterval = 0
    private var interactiveOffsetX: CGFloat = 0
    private var mouseDownPoint: NSPoint?
    private var mouseDownItem: LauncherDisplayItem?
    private var isPageDragging = false
    private var draggingItem: LauncherDisplayItem?
    private var draggingPoint: NSPoint?
    private var lastDragPageFlipAt: CFTimeInterval = 0
    private var dragEdgePagingTimer: Timer?
    private var dragEdgeDirection: Int?
    private var editMode = false
    private var isOptionKeyDown = false
    private var suppressClickAfterLongPress = false
    private var longPressTimer: Timer?
    private var editModeAnimationTimer: Timer?
    private var animationTimer: Timer?
    private var animationStartedAt: CFTimeInterval = 0
    private var animationDuration: CFTimeInterval = 0.22
    private var animationFromOffset: CGFloat = 0
    private var animationToOffset: CGFloat = 0
    private var animationTargetPage: Int?

    private var onLaunch: (AppInfo) -> Void = { _ in }
    private var onOpenFolder: (LaunchFolder) -> Void = { _ in }
    private var onCreateSingleAppFolder: (AppInfo) -> Void = { _ in }
    private var onRename: (AppInfo) -> Void = { _ in }
    private var onResetName: (AppInfo) -> Void = { _ in }
    private var onHide: (AppInfo) -> Void = { _ in }
    private var onShow: (AppInfo) -> Void = { _ in }
    private var onRenameFolder: (LaunchFolder) -> Void = { _ in }
    private var onUngroupFolder: (LaunchFolder) -> Void = { _ in }
    private var onReveal: (AppInfo) -> Void = { _ in }
    private var onMoveToTrash: (AppInfo) -> Void = { _ in }
    private var onCompleteUninstall: (AppInfo) -> Void = { _ in }
    private var onAddToDock: (AppInfo) -> Void = { _ in }
    private var onRefreshIcon: (AppInfo) -> Void = { _ in }
    private var onCheckForUpdates: (AppInfo) -> Void = { _ in }
    private var onMoveAppToFolder: (AppInfo, String) -> Void = { _, _ in }
    private var onMoveAppToTopLevel: (AppInfo) -> Void = { _ in }
    private var onMove: (String, String) -> Void = { _, _ in }
    private var onMoveToIndex: (String, Int) -> Void = { _, _ in }
    private var onCreateFolder: (String, String) -> Void = { _, _ in }
    private var onAddToFolder: (String, String) -> Void = { _, _ in }
    private var onOpenSettings: () -> Void = {}
    private var onRefresh: () -> Void = {}
    private var onReorganize: () -> Void = {}
    private var onToggleBrowsingStyle: () -> Void = {}
    private var onExportBackup: () -> Void = {}
    private var onImportBackup: () -> Void = {}
    private var onPageChanged: (Int) -> Void = { _ in }
    private var onClose: () -> Void = {}
    private var onEscape: () -> Void = {}
    private var onFocusSearch: () -> Void = {}
    private var onLaunchFirst: () -> Void = {}

    override var acceptsFirstResponder: Bool {
        true
    }

    override var isFlipped: Bool {
        true
    }

    override var isOpaque: Bool {
        false
    }

    private var pageSize: Int {
        max(1, columns * rows)
    }

    private var pages: [[LauncherDisplayItem]] {
        guard !items.isEmpty else {
            return []
        }

        return stride(from: 0, to: items.count, by: pageSize).map { start in
            Array(items[start..<min(start + pageSize, items.count)])
        }
    }

    private var totalPages: Int {
        max(pages.count, 1)
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.masksToBounds = false
        layer?.contentsScale = NSScreen.main?.backingScaleFactor ?? 2
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(reduceMemoryFootprint),
            name: .launchGridReduceMemoryFootprint,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(refreshIconNotification(_:)),
            name: .launchGridRefreshIcon,
            object: nil
        )
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        wantsLayer = true
        layer?.masksToBounds = false
        layer?.contentsScale = NSScreen.main?.backingScaleFactor ?? 2
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(reduceMemoryFootprint),
            name: .launchGridReduceMemoryFootprint,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    func configure(
        items: [LauncherDisplayItem],
        folders: [LaunchFolder],
        currentPage: Int,
        columns: Int,
        rows: Int,
        usesVerticalScroll: Bool,
        hideNames: Bool,
        iconStyle: LauncherIconStyle,
        enableOptionUninstallMode: Bool,
        onLaunch: @escaping (AppInfo) -> Void,
        onOpenFolder: @escaping (LaunchFolder) -> Void,
        onCreateSingleAppFolder: @escaping (AppInfo) -> Void,
        onRename: @escaping (AppInfo) -> Void,
        onResetName: @escaping (AppInfo) -> Void,
        onHide: @escaping (AppInfo) -> Void,
        onShow: @escaping (AppInfo) -> Void,
        onRenameFolder: @escaping (LaunchFolder) -> Void,
        onUngroupFolder: @escaping (LaunchFolder) -> Void,
        onReveal: @escaping (AppInfo) -> Void,
        onMoveToTrash: @escaping (AppInfo) -> Void,
        onCompleteUninstall: @escaping (AppInfo) -> Void,
        onAddToDock: @escaping (AppInfo) -> Void,
        onRefreshIcon: @escaping (AppInfo) -> Void,
        onCheckForUpdates: @escaping (AppInfo) -> Void,
        onMoveAppToFolder: @escaping (AppInfo, String) -> Void,
        onMoveAppToTopLevel: @escaping (AppInfo) -> Void,
        onMove: @escaping (String, String) -> Void,
        onMoveToIndex: @escaping (String, Int) -> Void,
        onCreateFolder: @escaping (String, String) -> Void,
        onAddToFolder: @escaping (String, String) -> Void,
        onOpenSettings: @escaping () -> Void,
        onRefresh: @escaping () -> Void,
        onReorganize: @escaping () -> Void,
        onToggleBrowsingStyle: @escaping () -> Void,
        onExportBackup: @escaping () -> Void,
        onImportBackup: @escaping () -> Void,
        onPageChanged: @escaping (Int) -> Void,
        onClose: @escaping () -> Void,
        onEscape: @escaping () -> Void,
        onFocusSearch: @escaping () -> Void,
        onLaunchFirst: @escaping () -> Void
    ) {
        let nextColumns = min(max(columns, 5), 10)
        let nextRows = min(max(rows, 3), 6)
        let nextPageSize = max(1, nextColumns * nextRows)
        let nextTotalPages = max(Int(ceil(Double(items.count) / Double(nextPageSize))), 1)
        let clampedInputPage = min(max(currentPage, 0), nextTotalPages - 1)
        let previousVerticalOffsetY = verticalOffsetY
        let didRenderInputChange = self.items != items
            || self.folders != folders
            || self.columns != nextColumns
            || self.rows != nextRows
            || self.usesVerticalScroll != usesVerticalScroll
            || self.hideNames != hideNames
            || self.iconStyle != iconStyle
            || self.enableOptionUninstallMode != enableOptionUninstallMode
            || (animationTimer == nil && self.currentPage != clampedInputPage)

        self.items = items
        self.folders = folders
        self.columns = nextColumns
        self.rows = nextRows
        self.usesVerticalScroll = usesVerticalScroll
        self.hideNames = hideNames
        self.iconStyle = iconStyle
        self.enableOptionUninstallMode = enableOptionUninstallMode
        self.onLaunch = onLaunch
        self.onOpenFolder = onOpenFolder
        self.onCreateSingleAppFolder = onCreateSingleAppFolder
        self.onRename = onRename
        self.onResetName = onResetName
        self.onHide = onHide
        self.onShow = onShow
        self.onRenameFolder = onRenameFolder
        self.onUngroupFolder = onUngroupFolder
        self.onReveal = onReveal
        self.onMoveToTrash = onMoveToTrash
        self.onCompleteUninstall = onCompleteUninstall
        self.onAddToDock = onAddToDock
        self.onRefreshIcon = onRefreshIcon
        self.onCheckForUpdates = onCheckForUpdates
        self.onMoveAppToFolder = onMoveAppToFolder
        self.onMoveAppToTopLevel = onMoveAppToTopLevel
        self.onMove = onMove
        self.onMoveToIndex = onMoveToIndex
        self.onCreateFolder = onCreateFolder
        self.onAddToFolder = onAddToFolder
        self.onOpenSettings = onOpenSettings
        self.onRefresh = onRefresh
        self.onReorganize = onReorganize
        self.onToggleBrowsingStyle = onToggleBrowsingStyle
        self.onExportBackup = onExportBackup
        self.onImportBackup = onImportBackup
        self.onPageChanged = onPageChanged
        self.onClose = onClose
        self.onEscape = onEscape
        self.onFocusSearch = onFocusSearch
        self.onLaunchFirst = onLaunchFirst

        if animationTimer == nil {
            self.currentPage = clampedInputPage
        }
        verticalOffsetY = clamp(verticalOffsetY, 0, maxVerticalOffset())

        trimIconCache(keeping: preferredIconIDsForCache())
        if let selectedItemID, !items.contains(where: { $0.id == selectedItemID }) {
            self.selectedItemID = nil
        }
        updateHover(with: window?.mouseLocationOutsideOfEventStream)
        if didRenderInputChange || previousVerticalOffsetY != verticalOffsetY {
            needsDisplay = true
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.acceptsMouseMovedEvents = true
        layer?.contentsScale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2

        DispatchQueue.main.async { [weak self] in
            guard let self else {
                return
            }
            self.window?.makeFirstResponder(self)
        }
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        if newWindow == nil {
            longPressTimer?.invalidate()
            longPressTimer = nil
            editModeAnimationTimer?.invalidate()
            editModeAnimationTimer = nil
            animationTimer?.invalidate()
            animationTimer = nil
            scrollSettleTimer?.invalidate()
            scrollSettleTimer = nil
            verticalMomentumTimer?.invalidate()
            verticalMomentumTimer = nil
            dragEdgePagingTimer?.invalidate()
            dragEdgePagingTimer = nil
            dragEdgeDirection = nil
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }

        let area = NSTrackingArea(
            rect: bounds,
            options: [.activeInKeyWindow, .mouseMoved, .mouseEnteredAndExited, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        autoreleasepool {
            if items.isEmpty {
                drawEmptyState()
                return
            }

            if usesVerticalScroll {
                drawScrollingContent()
                drawDraggedTileIfNeeded()
                return
            }

            for page in visiblePageIndicesForDrawing() {
                let pageOffset = CGFloat(page - currentPage) * bounds.width + interactiveOffsetX
                guard abs(pageOffset) < bounds.width + 24 else {
                    continue
                }
                drawPage(page, offsetX: pageOffset)
            }
            drawDraggedTileIfNeeded()
        }
    }

    override func mouseMoved(with event: NSEvent) {
        updateHover(with: convert(event.locationInWindow, from: nil))
    }

    override func mouseExited(with event: NSEvent) {
        hoveredAppID = nil
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        let point = convert(event.locationInWindow, from: nil)
        mouseDownPoint = point
        mouseDownItem = hitItem(at: point)
        isPageDragging = false
        draggingItem = nil
        draggingPoint = nil
        suppressClickAfterLongPress = false
        scheduleLongPressIfNeeded(for: mouseDownItem)
    }

    override func rightMouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        let point = convert(event.locationInWindow, from: nil)
        guard let item = hitItem(at: point) else {
            showBackgroundContextMenu(event: event)
            return
        }
        showContextMenu(for: item, event: event)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let mouseDownPoint else {
            return
        }

        let point = convert(event.locationInWindow, from: nil)
        let distance = hypot(point.x - mouseDownPoint.x, point.y - mouseDownPoint.y)

        guard let mouseDownItem else {
            handleBlankDrag(from: mouseDownPoint, to: point, distance: distance)
            return
        }

        guard distance > 6 || draggingItem != nil else {
            return
        }

        cancelLongPress()
        draggingItem = mouseDownItem
        draggingPoint = point
        maybePageWhileDragging(at: point)
        updateDragEdgePaging(at: point)
        updateHover(with: point)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        defer {
            cancelLongPress()
            mouseDownPoint = nil
            mouseDownItem = nil
            isPageDragging = false
            draggingItem = nil
            draggingPoint = nil
            stopDragEdgePaging()
            suppressClickAfterLongPress = false
            needsDisplay = true
        }

        let point = convert(event.locationInWindow, from: nil)
        if let deleteApp = hitDeleteBadge(at: point) {
            onCompleteUninstall(deleteApp)
            return
        }

        if let draggingItem {
            if let target = hitItem(at: point), target.id != draggingItem.id {
                handleDrop(draggingItem, on: target, at: point)
            } else if let index = dropIndex(at: point) {
                onMoveToIndex(draggingItem.id, index)
            }
            return
        }

        if isPageDragging {
            finishPageDrag()
            return
        }

        if suppressClickAfterLongPress {
            return
        }

        guard let mouseDownItem, hitItem(at: point)?.id == mouseDownItem.id else {
            if mouseDownItem == nil {
                onClose()
            }
            return
        }
        selectedItemID = mouseDownItem.id
        open(mouseDownItem)
    }

    override func scrollWheel(with event: NSEvent) {
        if draggingItem != nil {
            handleScrollWhileDragging(event)
            return
        }

        if usesVerticalScroll {
            handleVerticalScroll(event)
            return
        }

        guard totalPages > 1 else {
            return
        }

        if animationTimer != nil {
            animationTimer?.invalidate()
            animationTimer = nil
            animationTargetPage = nil
        }

        let scale: CGFloat = event.hasPreciseScrollingDeltas ? 1 : 14
        let deltaX = event.scrollingDeltaX * scale
        let deltaY = event.scrollingDeltaY * scale
        let dominantDelta = dominantPagedScrollDelta(deltaX: deltaX, deltaY: deltaY)
        guard abs(dominantDelta) > 0.35 else {
            return
        }

        let hasNoPhase = event.phase.isEmpty && event.momentumPhase.isEmpty
        if !event.hasPreciseScrollingDeltas && hasNoPhase {
            animate(to: dominantDelta > 0 ? currentPage + 1 : currentPage - 1)
            return
        }

        let now = CACurrentMediaTime()
        let isFreshGesture = event.phase == .began || lastScrollSampleAt == 0 || now - lastScrollSampleAt > 0.18
        if isFreshGesture {
            scrollAccumulator = -interactiveOffsetX
            scrollVelocityX = 0
        }

        let elapsed = lastScrollSampleAt == 0 ? 1.0 / 60.0 : max(now - lastScrollSampleAt, 1.0 / 120.0)
        lastScrollSampleAt = now
        scrollAccumulator += dominantDelta
        let instantVelocity = -dominantDelta / CGFloat(elapsed)
        scrollVelocityX = scrollVelocityX * 0.68 + instantVelocity * 0.32
        interactiveOffsetX = constrainedPagedOffset(interactiveOffsetX - dominantDelta)
        needsDisplay = true

        let shouldSettle = event.phase == .ended
            || event.phase == .cancelled
            || event.momentumPhase == .ended

        if shouldSettle {
            finishScroll()
        } else {
            scheduleScrollSettle()
        }
    }

    private func handleVerticalScroll(_ event: NSEvent) {
        verticalMomentumTimer?.invalidate()
        verticalMomentumTimer = nil

        let deltaX = event.scrollingDeltaX * (event.hasPreciseScrollingDeltas ? 1 : 8)
        let deltaY = event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 1 : 8)
        guard abs(deltaY) >= abs(deltaX) * 0.50 else {
            return
        }

        let now = CACurrentMediaTime()
        let elapsed = lastVerticalScrollSampleAt == 0 ? 1.0 / 60.0 : max(now - lastVerticalScrollSampleAt, 1.0 / 120.0)
        let movement = -deltaY
        verticalOffsetY = clamp(verticalOffsetY + movement, 0, maxVerticalOffset())
        verticalScrollVelocity = verticalScrollVelocity * 0.54 + (movement / CGFloat(elapsed)) * 0.46
        lastVerticalScrollSampleAt = now
        needsDisplay = true

        if event.momentumPhase == .ended || event.momentumPhase == .cancelled {
            verticalScrollVelocity = 0
            lastVerticalScrollSampleAt = 0
            return
        }

        let endedDirectGesture = event.momentumPhase.isEmpty
            && (event.phase == .ended || event.phase == .cancelled)
        let wheelImpulse = !event.hasPreciseScrollingDeltas
            && event.phase.isEmpty
            && event.momentumPhase.isEmpty

        if endedDirectGesture || wheelImpulse {
            startVerticalMomentumIfNeeded()
        }
    }

    override func swipe(with event: NSEvent) {
        guard !usesVerticalScroll else {
            return
        }

        guard totalPages > 1 else {
            return
        }

        if event.deltaX < 0 {
            animate(to: currentPage + 1)
        } else if event.deltaX > 0 {
            animate(to: currentPage - 1)
        }
    }

    override func otherMouseDown(with event: NSEvent) {
        guard !usesVerticalScroll, totalPages > 1 else {
            super.otherMouseDown(with: event)
            return
        }

        switch event.buttonNumber {
        case 3:
            animate(to: currentPage - 1)
        case 4:
            animate(to: currentPage + 1)
        default:
            super.otherMouseDown(with: event)
        }
    }

    private func dominantPagedScrollDelta(deltaX: CGFloat, deltaY: CGFloat) -> CGFloat {
        if abs(deltaX) >= abs(deltaY) * 0.62 {
            return deltaX
        }

        // Mouse wheels and some trackpad settings report page intent on the vertical axis.
        return -deltaY
    }

    private func visiblePageIndicesForDrawing() -> [Int] {
        guard pages.indices.contains(currentPage) else {
            return []
        }

        guard abs(interactiveOffsetX) > 1 else {
            return [currentPage]
        }

        let adjacentPage = currentPage + (interactiveOffsetX < 0 ? 1 : -1)
        let values = [currentPage, adjacentPage].filter { pages.indices.contains($0) }
        return values.sorted()
    }

    override func flagsChanged(with event: NSEvent) {
        let nextOptionState = event.modifierFlags.contains(.option)
        guard nextOptionState != isOptionKeyDown else {
            super.flagsChanged(with: event)
            return
        }

        isOptionKeyDown = nextOptionState
        if nextOptionState {
            setEditMode(true)
        } else if mouseDownItem == nil {
            setEditMode(false)
        }
    }

    override func keyDown(with event: NSEvent) {
        let characters = event.charactersIgnoringModifiers?.lowercased() ?? ""

        if event.modifierFlags.contains(.command), characters == "f" {
            onFocusSearch()
            return
        }
        if event.modifierFlags.contains(.command), characters == "," {
            onOpenSettings()
            return
        }

        switch event.keyCode {
        case 53:
            if editMode {
                setEditMode(false)
            } else {
                onEscape()
            }
        case 123:
            if event.modifierFlags.contains(.command), !usesVerticalScroll {
                animate(to: currentPage - 1)
            } else {
                moveSelection(horizontal: -1, vertical: 0)
            }
        case 124:
            if event.modifierFlags.contains(.command), !usesVerticalScroll {
                animate(to: currentPage + 1)
            } else {
                moveSelection(horizontal: 1, vertical: 0)
            }
        case 125:
            moveSelection(horizontal: 0, vertical: 1)
        case 126:
            moveSelection(horizontal: 0, vertical: -1)
        case 36:
            openSelectedItem()
        case 51, 117:
            moveSelectedAppToTrashIfRequested(event)
        case 49:
            onLaunchFirst()
        default:
            super.keyDown(with: event)
        }
    }

    private func handleBlankDrag(from start: NSPoint, to point: NSPoint, distance: CGFloat) {
        guard !usesVerticalScroll, totalPages > 1 else {
            return
        }

        let horizontalDistance = point.x - start.x
        guard abs(horizontalDistance) > 8 || isPageDragging else {
            return
        }

        guard abs(horizontalDistance) > max(abs(point.y - start.y) * 0.55, 8) else {
            return
        }

        isPageDragging = true
        interactiveOffsetX = interactivePagedOffset(forAccumulator: -horizontalDistance)
        needsDisplay = true
    }

    private func scheduleLongPressIfNeeded(for item: LauncherDisplayItem?) {
        cancelLongPress()
        guard item != nil else {
            return
        }

        let timer = Timer(timeInterval: 0.55, repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.suppressClickAfterLongPress = true
                self?.setEditMode(true)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        longPressTimer = timer
    }

    private func cancelLongPress() {
        longPressTimer?.invalidate()
        longPressTimer = nil
    }

    private func setEditMode(_ value: Bool) {
        guard editMode != value else {
            return
        }

        editMode = value
        if value {
            startEditModeAnimation()
        } else {
            stopEditModeAnimation()
        }
        needsDisplay = true
    }

    private func startEditModeAnimation() {
        guard editModeAnimationTimer == nil else {
            return
        }

        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.needsDisplay = true
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        editModeAnimationTimer = timer
    }

    private func stopEditModeAnimation() {
        editModeAnimationTimer?.invalidate()
        editModeAnimationTimer = nil
    }

    @objc private func reduceMemoryFootprint() {
        longPressTimer?.invalidate()
        longPressTimer = nil
        scrollSettleTimer?.invalidate()
        scrollSettleTimer = nil
        verticalMomentumTimer?.invalidate()
        verticalMomentumTimer = nil
        animationTimer?.invalidate()
        animationTimer = nil
        editModeAnimationTimer?.invalidate()
        editModeAnimationTimer = nil
        dragEdgePagingTimer?.invalidate()
        dragEdgePagingTimer = nil
        dragEdgeDirection = nil
        animationTargetPage = nil
        interactiveOffsetX = 0
        draggingItem = nil
        draggingPoint = nil
        iconCache.removeAll(keepingCapacity: false)
        iconCacheAccessOrder.removeAll(keepingCapacity: false)
    }

    @objc private func refreshIconNotification(_ notification: Notification) {
        guard let id = notification.object as? String else {
            iconCache.removeAll(keepingCapacity: false)
            iconCacheAccessOrder.removeAll(keepingCapacity: false)
            needsDisplay = true
            return
        }

        iconCache.removeValue(forKey: id)
        iconCacheAccessOrder.removeAll { $0 == id }
        needsDisplay = true
    }

    private func finishPageDrag() {
        let threshold = max(min(bounds.width * 0.16, 140), 70)
        if interactiveOffsetX <= -threshold {
            animate(to: currentPage + 1)
        } else if interactiveOffsetX >= threshold {
            animate(to: currentPage - 1)
        } else {
            animate(to: currentPage)
        }
    }

    private func moveSelection(horizontal: Int, vertical: Int) {
        guard !items.isEmpty else {
            return
        }

        let currentIndex = selectedItemID.flatMap { id in
            items.firstIndex { $0.id == id }
        } ?? min(currentPage * pageSize, items.count - 1)

        let delta = horizontal + vertical * max(columns, 1)
        let nextIndex = min(max(currentIndex + delta, 0), items.count - 1)
        selectedItemID = items[nextIndex].id

        if usesVerticalScroll {
            centerSelectedItemIfNeeded(index: nextIndex)
        } else {
            let nextPage = nextIndex / pageSize
            if nextPage != currentPage {
                animate(to: nextPage)
            } else {
                needsDisplay = true
            }
        }
    }

    private func openSelectedItem() {
        guard let selectedItemID,
              let item = items.first(where: { $0.id == selectedItemID }) ?? pages[safe: currentPage]?.first else {
            onLaunchFirst()
            return
        }
        open(item)
    }

    private func centerSelectedItemIfNeeded(index: Int) {
        let metrics = gridMetrics(centerVertically: false)
        let row = index / metrics.columns
        let tileMidY = metrics.origin.y + CGFloat(row) * metrics.cellHeight + metrics.cellHeight / 2
        verticalOffsetY = clamp(tileMidY - bounds.height / 2, 0, maxVerticalOffset())
        needsDisplay = true
    }

    private func moveSelectedAppToTrashIfRequested(_ event: NSEvent) {
        guard event.modifierFlags.contains(.option),
              enableOptionUninstallMode,
              let selectedItemID,
              case .app(let app) = items.first(where: { $0.id == selectedItemID }) else {
            return
        }
        onCompleteUninstall(app)
    }

    private func maybePageWhileDragging(at point: NSPoint) {
        guard !usesVerticalScroll, totalPages > 1, animationTimer == nil else {
            return
        }

        let now = CACurrentMediaTime()
        guard now - lastDragPageFlipAt > 0.34 else {
            return
        }

        let edgeWidth = max(bounds.width * 0.08, 64)
        if point.x <= bounds.minX + edgeWidth, currentPage > 0 {
            lastDragPageFlipAt = now
            animate(to: currentPage - 1)
        } else if point.x >= bounds.maxX - edgeWidth, currentPage < totalPages - 1 {
            lastDragPageFlipAt = now
            animate(to: currentPage + 1)
        }
    }

    private func updateDragEdgePaging(at point: NSPoint) {
        guard draggingItem != nil else {
            stopDragEdgePaging()
            return
        }

        if usesVerticalScroll {
            let edgeHeight = max(bounds.height * 0.12, 58)
            if point.y <= bounds.minY + edgeHeight {
                startDragEdgePaging(direction: -1)
            } else if point.y >= bounds.maxY - edgeHeight {
                startDragEdgePaging(direction: 1)
            } else {
                stopDragEdgePaging()
            }
            return
        }

        guard totalPages > 1 else {
            stopDragEdgePaging()
            return
        }

        let edgeWidth = max(bounds.width * 0.08, 64)
        if point.x <= bounds.minX + edgeWidth, currentPage > 0 {
            startDragEdgePaging(direction: -1)
        } else if point.x >= bounds.maxX - edgeWidth, currentPage < totalPages - 1 {
            startDragEdgePaging(direction: 1)
        } else {
            stopDragEdgePaging()
        }
    }

    private func startDragEdgePaging(direction: Int) {
        dragEdgeDirection = direction
        guard dragEdgePagingTimer == nil else {
            return
        }

        let timer = Timer(timeInterval: 0.28, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleDragEdgeTimer()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        dragEdgePagingTimer = timer
    }

    private func stopDragEdgePaging() {
        dragEdgePagingTimer?.invalidate()
        dragEdgePagingTimer = nil
        dragEdgeDirection = nil
    }

    private func handleDragEdgeTimer() {
        guard let direction = dragEdgeDirection, draggingItem != nil else {
            stopDragEdgePaging()
            return
        }

        if usesVerticalScroll {
            let amount = CGFloat(direction) * max(gridMetrics(centerVertically: false).cellHeight * 0.33, 32)
            verticalOffsetY = clamp(verticalOffsetY + amount, 0, maxVerticalOffset())
            needsDisplay = true
            return
        }

        guard animationTimer == nil else {
            return
        }

        let nextPage = currentPage + direction
        guard pages.indices.contains(nextPage) else {
            return
        }
        lastDragPageFlipAt = CACurrentMediaTime()
        animate(to: nextPage)
    }

    private func handleScrollWhileDragging(_ event: NSEvent) {
        guard draggingItem != nil else {
            return
        }

        let scale: CGFloat = event.hasPreciseScrollingDeltas ? 1 : 12
        let deltaX = event.scrollingDeltaX * scale
        let deltaY = event.scrollingDeltaY * scale

        if usesVerticalScroll {
            verticalMomentumTimer?.invalidate()
            verticalMomentumTimer = nil
            verticalOffsetY = clamp(verticalOffsetY - deltaY, 0, maxVerticalOffset())
            needsDisplay = true
            return
        }

        let dominantDelta = dominantPagedScrollDelta(deltaX: deltaX, deltaY: deltaY)
        guard abs(dominantDelta) > 18, animationTimer == nil else {
            return
        }

        let now = CACurrentMediaTime()
        guard now - lastDragPageFlipAt > 0.26 else {
            return
        }
        lastDragPageFlipAt = now
        animate(to: dominantDelta > 0 ? currentPage + 1 : currentPage - 1)
    }

    private func scheduleScrollSettle() {
        scrollSettleTimer?.invalidate()
        let timer = Timer(timeInterval: 0.16, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.finishScroll()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        scrollSettleTimer = timer
    }

    private func open(_ item: LauncherDisplayItem) {
        switch item {
        case .app(let app):
            onLaunch(app)
        case .folder(let folder, _):
            onOpenFolder(folder)
        }
    }

    private func handleDrop(_ dragged: LauncherDisplayItem, on target: LauncherDisplayItem, at point: NSPoint) {
        let targetTile = tileRect(for: target.id)
        let createZone = targetTile?.insetBy(dx: (targetTile?.width ?? 0) * 0.24, dy: (targetTile?.height ?? 0) * 0.18)
        let isCreateIntent = NSEvent.modifierFlags.contains(.option) || createZone?.contains(point) == true

        switch (dragged, target) {
        case (.app(let draggedApp), .app(let targetApp)):
            if isCreateIntent {
                onCreateFolder(draggedApp.id, targetApp.id)
            } else {
                onMove(draggedApp.id, targetApp.id)
            }
        case (.app(let draggedApp), .folder(let folder, _)):
            if isCreateIntent {
                onAddToFolder(draggedApp.id, folder.id)
            } else {
                onMove(draggedApp.id, folder.id)
            }
        case (.folder(let folder, _), .app(let targetApp)):
            onMove(folder.id, targetApp.id)
        case (.folder(let folder, _), .folder(let targetFolder, _)):
            onMove(folder.id, targetFolder.id)
        }
    }

    private func finishScroll() {
        scrollSettleTimer?.invalidate()
        scrollSettleTimer = nil

        defer {
            scrollAccumulator = 0
            scrollVelocityX = 0
            lastScrollSampleAt = 0
        }

        let distanceThreshold = max(min(bounds.width * 0.095, 84), 38)
        let velocityThreshold: CGFloat = 260
        let projectedOffset = interactiveOffsetX + scrollVelocityX * 0.14

        guard abs(projectedOffset) >= distanceThreshold || abs(scrollVelocityX) >= velocityThreshold else {
            animate(to: currentPage)
            return
        }

        animate(to: currentPage + (projectedOffset < 0 ? 1 : -1))
    }

    private func animate(to requestedPage: Int) {
        scrollSettleTimer?.invalidate()
        scrollSettleTimer = nil
        let targetPage = min(max(requestedPage, 0), totalPages - 1)
        animationTimer?.invalidate()

        animationFromOffset = interactiveOffsetX
        animationTargetPage = targetPage == currentPage ? nil : targetPage
        if targetPage > currentPage {
            animationToOffset = -bounds.width
        } else if targetPage < currentPage {
            animationToOffset = bounds.width
        } else {
            animationToOffset = 0
        }

        animationStartedAt = CACurrentMediaTime()
        let remainingDistance = abs(animationToOffset - animationFromOffset)
        let normalizedDistance = min(max(remainingDistance / max(bounds.width, 1), 0), 1)
        animationDuration = animationTargetPage == nil ? 0.16 : 0.20 + 0.07 * CFTimeInterval(normalizedDistance)

        let timer = Timer(
            timeInterval: preferredFrameInterval(),
            target: self,
            selector: #selector(stepAnimationTimer(_:)),
            userInfo: nil,
            repeats: true
        )
        RunLoop.main.add(timer, forMode: .common)
        animationTimer = timer
    }

    @objc private func stepAnimationTimer(_ timer: Timer) {
        stepAnimation(timer)
    }

    private func stepAnimation(_ timer: Timer) {
        let elapsed = CACurrentMediaTime() - animationStartedAt
        let progress = min(max(elapsed / animationDuration, 0), 1)
        let eased = pageEase(CGFloat(progress))
        interactiveOffsetX = animationFromOffset + (animationToOffset - animationFromOffset) * eased
        needsDisplay = true

        guard progress >= 1 else {
            return
        }

        timer.invalidate()
        animationTimer = nil

        if let animationTargetPage {
            currentPage = animationTargetPage
            onPageChanged(animationTargetPage)
        }

        animationTargetPage = nil
        interactiveOffsetX = 0
        needsDisplay = true
        updateHover(with: window?.mouseLocationOutsideOfEventStream)
    }

    private func interactivePagedOffset(forAccumulator accumulator: CGFloat) -> CGFloat {
        constrainedPagedOffset(-accumulator)
    }

    private func constrainedPagedOffset(_ rawOffset: CGFloat) -> CGFloat {
        let limit = max(bounds.width * 0.96, 220)

        if currentPage == 0, rawOffset > 0 {
            return rubberBand(rawOffset, dimension: bounds.width)
        }
        if currentPage >= totalPages - 1, rawOffset < 0 {
            return -rubberBand(-rawOffset, dimension: bounds.width)
        }
        return clamp(rawOffset, -limit, limit)
    }

    private func rubberBand(_ offset: CGFloat, dimension: CGFloat) -> CGFloat {
        let distance = max(offset, 0)
        let dimension = max(dimension, 1)
        let constant: CGFloat = 0.48
        return min((constant * distance * dimension) / (dimension + constant * distance), 118)
    }

    private func pageEase(_ progress: CGFloat) -> CGFloat {
        let progress = clamp(progress, 0, 1)
        return 1 - pow(1 - progress, 3)
    }

    private func startVerticalMomentumIfNeeded() {
        guard usesVerticalScroll, maxVerticalOffset() > 0, abs(verticalScrollVelocity) > 90 else {
            verticalScrollVelocity = 0
            lastVerticalScrollSampleAt = 0
            return
        }

        verticalMomentumLastAt = CACurrentMediaTime()
        let timer = Timer(
            timeInterval: preferredFrameInterval(),
            target: self,
            selector: #selector(stepVerticalMomentumTimer(_:)),
            userInfo: nil,
            repeats: true
        )
        RunLoop.main.add(timer, forMode: .common)
        verticalMomentumTimer = timer
    }

    @objc private func stepVerticalMomentumTimer(_ timer: Timer) {
        stepVerticalMomentum(timer)
    }

    private func stepVerticalMomentum(_ timer: Timer) {
        let now = CACurrentMediaTime()
        let elapsed = min(max(now - verticalMomentumLastAt, 1.0 / 120.0), 1.0 / 30.0)
        verticalMomentumLastAt = now

        let previousOffset = verticalOffsetY
        verticalOffsetY = clamp(verticalOffsetY + verticalScrollVelocity * CGFloat(elapsed), 0, maxVerticalOffset())
        let hitBoundary = verticalOffsetY == previousOffset
            && (verticalOffsetY == 0 || verticalOffsetY == maxVerticalOffset())

        verticalScrollVelocity *= pow(0.86, CGFloat(elapsed) * 60)
        needsDisplay = true

        if abs(verticalScrollVelocity) < 12 || hitBoundary {
            timer.invalidate()
            verticalMomentumTimer = nil
            verticalScrollVelocity = 0
            lastVerticalScrollSampleAt = 0
        }
    }

    private func drawPage(_ pageIndex: Int, offsetX: CGFloat) {
        guard pages.indices.contains(pageIndex) else {
            return
        }

        let metrics = gridMetrics()
        let pageItems = pages[pageIndex]

        for (index, item) in pageItems.enumerated() {
            let row = index / metrics.columns
            let column = index % metrics.columns
            let tile = tileRect(row: row, column: column, metrics: metrics).offsetBy(dx: offsetX, dy: 0)
            drawItem(item, in: tile)
        }
    }

    private func drawScrollingContent() {
        let metrics = gridMetrics(centerVertically: false)
        for (index, item) in items.enumerated() {
            let row = index / metrics.columns
            let column = index % metrics.columns
            let tile = tileRect(row: row, column: column, metrics: metrics)
                .offsetBy(dx: 0, dy: -verticalOffsetY)
            guard tile.intersects(bounds.insetBy(dx: -40, dy: -80)) else {
                continue
            }
            drawItem(item, in: tile)
        }
    }

    private func drawItem(_ item: LauncherDisplayItem, in tile: NSRect) {
        if draggingItem?.id == item.id {
            NSGraphicsContext.saveGraphicsState()
            NSColor.clear.setFill()
            tile.fill()
            NSGraphicsContext.restoreGraphicsState()
        }

        switch item {
        case .app(let app):
            drawMaybeWiggling(item, in: tile) {
                drawApp(app, in: tile)
                drawSelectionHighlightIfNeeded(for: item, in: tile)
                if editMode && draggingItem?.id != item.id {
                    drawDeleteBadge(in: tile)
                }
            }
        case .folder(let folder, let apps):
            drawMaybeWiggling(item, in: tile) {
                drawFolder(folder, apps: apps, in: tile)
                drawSelectionHighlightIfNeeded(for: item, in: tile)
            }
        }
    }

    private func drawMaybeWiggling(_ item: LauncherDisplayItem, in tile: NSRect, draw: () -> Void) {
        guard editMode, draggingItem?.id != item.id else {
            draw()
            return
        }

        let seed = Double(abs(item.id.hashValue % 11)) * 0.34
        let degrees = sin(CACurrentMediaTime() * 9.2 + seed) * 1.35
        let transform = NSAffineTransform()
        transform.translateX(by: tile.midX, yBy: tile.midY)
        transform.rotate(byDegrees: degrees)
        transform.translateX(by: -tile.midX, yBy: -tile.midY)

        NSGraphicsContext.saveGraphicsState()
        transform.concat()
        draw()
        NSGraphicsContext.restoreGraphicsState()
    }

    private func drawSelectionHighlightIfNeeded(for item: LauncherDisplayItem, in tile: NSRect) {
        guard selectedItemID == item.id, abs(interactiveOffsetX) < 2 else {
            return
        }

        let lineWidth: CGFloat = 1.0
        let highlight: NSRect
        switch item {
        case .app:
            return
        case .folder:
            highlight = pixelAligned(folderIconRect(in: tile).insetBy(dx: -4, dy: -4))
        }

        let strokeRect = highlight.insetBy(dx: lineWidth / 2, dy: lineWidth / 2)
        let radius = min(strokeRect.width * 0.24, 18)
        let path = NSBezierPath(roundedRect: strokeRect, xRadius: radius, yRadius: radius)
        NSColor.controlAccentColor.withAlphaComponent(0.32).setStroke()
        path.lineWidth = lineWidth
        path.stroke()
    }

    private func appIconRect(in tile: NSRect) -> NSRect {
        let iconSize = iconSize(for: tile) * (iconStyle == .compact ? 0.88 : 1.0)
        let textHeight: CGFloat = hideNames ? 0 : (tile.height < 92 ? 24 : 34)
        let labelGap: CGFloat = hideNames ? 0 : (tile.height < 92 ? 5 : 8)
        let iconY: CGFloat
        if hideNames {
            iconY = tile.midY - iconSize / 2
        } else {
            iconY = tile.minY + max(4, (tile.height - iconSize - textHeight - labelGap) * 0.44)
        }
        return pixelAligned(NSRect(
            x: tile.midX - iconSize / 2,
            y: iconY,
            width: iconSize,
            height: iconSize
        ))
    }

    private func folderIconRect(in tile: NSRect) -> NSRect {
        let iconSize = iconSize(for: tile)
        return pixelAligned(NSRect(
            x: tile.midX - iconSize / 2,
            y: hideNames ? tile.midY - iconSize / 2 : tile.minY + max(4, (tile.height - iconSize - 40) * 0.44),
            width: iconSize,
            height: iconSize
        ))
    }

    private func pixelAligned(_ rect: NSRect) -> NSRect {
        let scale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        let minX = round(rect.minX * scale) / scale
        let minY = round(rect.minY * scale) / scale
        let maxX = round(rect.maxX * scale) / scale
        let maxY = round(rect.maxY * scale) / scale
        return NSRect(x: minX, y: minY, width: max(0, maxX - minX), height: max(0, maxY - minY))
    }

    private func drawDeleteBadge(in tile: NSRect) {
        let badge = deleteBadgeRect(for: tile)
        NSColor.black.withAlphaComponent(0.38).setFill()
        NSBezierPath(ovalIn: badge.insetBy(dx: -1, dy: -1)).fill()

        NSColor.systemRed.setFill()
        NSBezierPath(ovalIn: badge).fill()

        NSColor.white.withAlphaComponent(0.94).setStroke()
        let line = NSBezierPath()
        line.lineWidth = 2.2
        line.lineCapStyle = .round
        line.move(to: NSPoint(x: badge.minX + 6.5, y: badge.minY + 6.5))
        line.line(to: NSPoint(x: badge.maxX - 6.5, y: badge.maxY - 6.5))
        line.move(to: NSPoint(x: badge.maxX - 6.5, y: badge.minY + 6.5))
        line.line(to: NSPoint(x: badge.minX + 6.5, y: badge.maxY - 6.5))
        line.stroke()
    }

    private func deleteBadgeRect(for tile: NSRect) -> NSRect {
        let size: CGFloat = 21
        let iconRect = appIconRect(in: tile)
        return NSRect(x: iconRect.minX - 8, y: iconRect.minY - 7, width: size, height: size)
    }

    private func drawApp(_ app: AppInfo, in tile: NSRect) {
        let iconRect = appIconRect(in: tile)
        let textHeight: CGFloat = hideNames ? 0 : (tile.height < 92 ? 24 : 34)
        let labelGap: CGFloat = hideNames ? 0 : (tile.height < 92 ? 5 : 8)

        icon(for: app).draw(
            in: iconRect,
            from: .zero,
            operation: .sourceOver,
            fraction: 1,
            respectFlipped: true,
            hints: nil
        )

        guard !hideNames else {
            return
        }

        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byWordWrapping

        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: tile.height < 92 ? 11 : 12, weight: .medium),
            .foregroundColor: app.isHidden ? NSColor.secondaryLabelColor : NSColor.labelColor.withAlphaComponent(0.86),
            .paragraphStyle: paragraph
        ]
        let textWidth = min(tile.width - 14, 106)
        let textRect = NSRect(
            x: tile.midX - textWidth / 2,
            y: iconRect.maxY + labelGap,
            width: textWidth,
            height: textHeight
        )
        NSAttributedString(string: app.displayName, attributes: attributes).draw(with: textRect, options: [.usesLineFragmentOrigin])
    }

    private func gradientColors(for id: String) -> [NSColor] {
        let hue = CGFloat(abs(id.hashValue % 360)) / 360
        let companion = fmod(hue + 0.10 + CGFloat(abs(id.hashValue % 70)) / 700, 1)
        return [
            NSColor(calibratedHue: hue, saturation: 0.44, brightness: 0.96, alpha: 0.72),
            NSColor(calibratedHue: companion, saturation: 0.38, brightness: 0.82, alpha: 0.66),
            NSColor.white.withAlphaComponent(0.18)
        ]
    }

    private func drawFolder(_ folder: LaunchFolder, apps: [AppInfo], in tile: NSRect) {
        let folderRect = folderIconRect(in: tile)
        let iconSize = folderRect.width

        let radius = min(iconSize * 0.24, 18)
        let folderPath = NSBezierPath(roundedRect: folderRect, xRadius: radius, yRadius: radius)
        NSGraphicsContext.saveGraphicsState()
        if iconStyle == .colorTiles {
            NSGradient(colors: gradientColors(for: folder.id))?.draw(in: folderPath, angle: -42)
        } else {
            NSColor.controlBackgroundColor.withAlphaComponent(iconStyle == .native ? 0.46 : 0.56).setFill()
            folderPath.fill()
        }
        NSGraphicsContext.restoreGraphicsState()

        NSColor.white.withAlphaComponent(0.11).setFill()
        NSBezierPath(roundedRect: folderRect.insetBy(dx: 1.2, dy: 1.2), xRadius: radius - 1, yRadius: radius - 1).fill()
        NSColor.white.withAlphaComponent(0.20).setStroke()
        folderPath.stroke()

        let previewSize = floor((iconSize - 18) / 3)
        for (index, app) in apps.prefix(9).enumerated() {
            let row = index / 3
            let column = index % 3
            let previewRect = NSRect(
                x: folderRect.minX + 6 + CGFloat(column) * (previewSize + 3),
                y: folderRect.minY + 6 + CGFloat(row) * (previewSize + 3),
                width: previewSize,
                height: previewSize
            )
            icon(for: app).draw(
                in: previewRect,
                from: .zero,
                operation: .sourceOver,
                fraction: 1,
                respectFlipped: true,
                hints: nil
            )
        }

        guard !hideNames else {
            return
        }

        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byWordWrapping
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: tile.height < 92 ? 11 : 12, weight: .medium),
            .foregroundColor: NSColor.labelColor.withAlphaComponent(0.88),
            .paragraphStyle: paragraph
        ]
        let textWidth = min(tile.width - 14, 106)
        let textRect = NSRect(
            x: tile.midX - textWidth / 2,
            y: folderRect.maxY + (tile.height < 92 ? 5 : 8),
            width: textWidth,
            height: tile.height < 92 ? 24 : 34
        )
        NSAttributedString(string: folder.name, attributes: attributes).draw(with: textRect, options: [.usesLineFragmentOrigin])
    }

    private func iconSize(for tile: NSRect) -> CGFloat {
        min(76, max(50, min(tile.width - 34, tile.height - 42)))
    }

    private func drawDraggedTileIfNeeded() {
        guard let draggingItem, let draggingPoint else {
            return
        }

        let metrics = gridMetrics(centerVertically: usesVerticalScroll == false)
        let tile = NSRect(
            x: draggingPoint.x - metrics.cellWidth / 2,
            y: draggingPoint.y - metrics.cellHeight / 2,
            width: metrics.cellWidth,
            height: metrics.cellHeight
        )

        NSGraphicsContext.saveGraphicsState()
        NSColor.labelColor.withAlphaComponent(0.08).setFill()
        NSBezierPath(roundedRect: tile.insetBy(dx: 7, dy: 5), xRadius: 14, yRadius: 14).fill()
        NSGraphicsContext.restoreGraphicsState()

        drawItem(draggingItem, in: tile)
    }

    private func drawEmptyState() {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 14, weight: .medium),
            .foregroundColor: NSColor.secondaryLabelColor,
            .paragraphStyle: paragraph
        ]
        let rect = NSRect(x: bounds.minX, y: bounds.midY - 12, width: bounds.width, height: 24)
        NSAttributedString(string: "No applications found", attributes: attributes).draw(in: rect)
    }

    private func gridMetrics(centerVertically: Bool = true) -> GridMetrics {
        let safeBounds = bounds.insetBy(dx: 18, dy: 10)
        let columnCount = max(columns, 1)
        let rowCount = max(rows, 1)
        let cellWidth = max(90, min(138, floor(safeBounds.width / CGFloat(columnCount))))
        let cellHeight = max(86, min(140, floor(safeBounds.height / CGFloat(rowCount))))
        let gridWidth = cellWidth * CGFloat(columnCount)
        let gridHeight = cellHeight * CGFloat(rowCount)
        let originY: CGFloat
        if centerVertically {
            originY = bounds.midY - gridHeight / 2
        } else {
            originY = safeBounds.minY + 4
        }
        let origin = CGPoint(x: bounds.midX - gridWidth / 2, y: originY)
        let iconSize = min(76, max(50, min(cellWidth - 34, cellHeight - 42)))

        return GridMetrics(
            columns: columnCount,
            rows: rowCount,
            cellWidth: cellWidth,
            cellHeight: cellHeight,
            origin: origin,
            iconSize: iconSize
        )
    }

    private func tileRect(row: Int, column: Int, metrics: GridMetrics) -> NSRect {
        NSRect(
            x: metrics.origin.x + CGFloat(column) * metrics.cellWidth,
            y: metrics.origin.y + CGFloat(row) * metrics.cellHeight,
            width: metrics.cellWidth,
            height: metrics.cellHeight
        )
    }

    private func hitItem(at point: NSPoint) -> LauncherDisplayItem? {
        if usesVerticalScroll {
            return hitScrollingItem(at: point)
        }

        guard pages.indices.contains(currentPage), animationTimer == nil else {
            return nil
        }

        let metrics = gridMetrics()
        let pageItems = pages[currentPage]
        for (index, item) in pageItems.enumerated() {
            let row = index / metrics.columns
            let column = index % metrics.columns
            let tile = tileRect(row: row, column: column, metrics: metrics)
                .offsetBy(dx: interactiveOffsetX, dy: 0)
                .insetBy(dx: 4, dy: 3)
            if tile.contains(point) {
                return item
            }
        }
        return nil
    }

    private func hitScrollingItem(at point: NSPoint) -> LauncherDisplayItem? {
        let metrics = gridMetrics(centerVertically: false)
        for (index, item) in items.enumerated() {
            let row = index / metrics.columns
            let column = index % metrics.columns
            let tile = tileRect(row: row, column: column, metrics: metrics)
                .offsetBy(dx: 0, dy: -verticalOffsetY)
                .insetBy(dx: 4, dy: 3)
            if tile.contains(point) {
                return item
            }
        }
        return nil
    }

    private func hitDeleteBadge(at point: NSPoint) -> AppInfo? {
        guard editMode else {
            return nil
        }

        for item in visibleHitTestItems() {
            guard case .app(let app) = item.item,
                  deleteBadgeRect(for: item.tile).contains(point) else {
                continue
            }
            return app
        }
        return nil
    }

    private func dropIndex(at point: NSPoint) -> Int? {
        guard isPointInsideGrid(point) else {
            return nil
        }

        let metrics = gridMetrics(centerVertically: !usesVerticalScroll)
        let adjustedY = usesVerticalScroll ? point.y + verticalOffsetY : point.y
        let row = Int(floor((adjustedY - metrics.origin.y) / metrics.cellHeight))
        let column = Int(floor((point.x - metrics.origin.x) / metrics.cellWidth))
        guard row >= 0, column >= 0, column < metrics.columns else {
            return nil
        }

        let pageOffset = usesVerticalScroll ? 0 : currentPage * pageSize
        return min(pageOffset + row * metrics.columns + column, items.count)
    }

    private func isPointInsideGrid(_ point: NSPoint) -> Bool {
        let metrics = gridMetrics(centerVertically: !usesVerticalScroll)
        let rowsToCover: Int
        if usesVerticalScroll {
            rowsToCover = max(Int(ceil(Double(items.count) / Double(max(metrics.columns, 1)))), 1)
        } else {
            rowsToCover = metrics.rows
        }
        let height = CGFloat(rowsToCover) * metrics.cellHeight
        let visibleGrid = NSRect(
            x: metrics.origin.x,
            y: usesVerticalScroll ? metrics.origin.y - verticalOffsetY : metrics.origin.y,
            width: CGFloat(metrics.columns) * metrics.cellWidth,
            height: height
        ).insetBy(dx: -8, dy: -8)
        return visibleGrid.contains(point)
    }

    private func visibleHitTestItems() -> [(item: LauncherDisplayItem, tile: NSRect)] {
        let metrics = gridMetrics(centerVertically: !usesVerticalScroll)

        if usesVerticalScroll {
            return items.enumerated().compactMap { index, item in
                let row = index / metrics.columns
                let column = index % metrics.columns
                let tile = tileRect(row: row, column: column, metrics: metrics)
                    .offsetBy(dx: 0, dy: -verticalOffsetY)
                    .insetBy(dx: 4, dy: 3)
                guard tile.intersects(bounds.insetBy(dx: -40, dy: -80)) else {
                    return nil
                }
                return (item, tile)
            }
        }

        guard pages.indices.contains(currentPage) else {
            return []
        }

        return pages[currentPage].enumerated().map { index, item in
            let row = index / metrics.columns
            let column = index % metrics.columns
            let tile = tileRect(row: row, column: column, metrics: metrics)
                .offsetBy(dx: interactiveOffsetX, dy: 0)
                .insetBy(dx: 4, dy: 3)
            return (item, tile)
        }
    }

    private func tileRect(for itemID: String) -> NSRect? {
        if usesVerticalScroll {
            let metrics = gridMetrics(centerVertically: false)
            guard let index = items.firstIndex(where: { $0.id == itemID }) else {
                return nil
            }
            let row = index / metrics.columns
            let column = index % metrics.columns
            return tileRect(row: row, column: column, metrics: metrics)
                .offsetBy(dx: 0, dy: -verticalOffsetY)
        }

        guard pages.indices.contains(currentPage),
              let index = pages[currentPage].firstIndex(where: { $0.id == itemID }) else {
            return nil
        }

        let metrics = gridMetrics()
        let row = index / metrics.columns
        let column = index % metrics.columns
        return tileRect(row: row, column: column, metrics: metrics)
            .offsetBy(dx: interactiveOffsetX, dy: 0)
    }

    private func maxVerticalOffset() -> CGFloat {
        let metrics = gridMetrics(centerVertically: false)
        let rowCount = CGFloat(max(Int(ceil(Double(items.count) / Double(max(metrics.columns, 1)))), 1))
        let contentHeight = rowCount * metrics.cellHeight + 20
        return max(0, contentHeight - bounds.height)
    }

    private func updateHover(with point: NSPoint?) {
        guard let point else {
            if hoveredAppID != nil {
                hoveredAppID = nil
                needsDisplay = true
            }
            return
        }

        let next = hitItem(at: point)?.id
        guard next != hoveredAppID else {
            return
        }
        hoveredAppID = next
        needsDisplay = true
    }

    private func showContextMenu(for item: LauncherDisplayItem, event: NSEvent) {
        switch item {
        case .app(let app):
            showAppContextMenu(for: app, event: event)
        case .folder(let folder, _):
            showFolderContextMenu(for: folder, event: event)
        }
    }

    private func showAppContextMenu(for app: AppInfo, event: NSEvent) {
        let menu = NSMenu()
        menu.addItem(menuItem("Open", action: #selector(openSelectedApp(_:)), app: app))
        menu.addItem(menuItem("Rename", action: #selector(renameSelectedApp(_:)), app: app))
        if app.customName != nil {
            menu.addItem(menuItem("Reset Name", action: #selector(resetSelectedAppName(_:)), app: app))
        }
        if !app.isHidden {
            menu.addItem(menuItem("New Folder", action: #selector(createFolderForSelectedApp(_:)), app: app))
        }
        if !folders.isEmpty {
            menu.addItem(moveToFolderMenuItem(for: app))
        }
        menu.addItem(menuItem("Reveal in Finder", action: #selector(revealSelectedApp(_:)), app: app))
        menu.addItem(menuItem("Add to Dock", action: #selector(addSelectedAppToDock(_:)), app: app))
        menu.addItem(menuItem("Refresh Icon", action: #selector(refreshSelectedAppIcon(_:)), app: app))
        menu.addItem(menuItem("Check for Updates", action: #selector(checkSelectedAppForUpdates(_:)), app: app))
        menu.addItem(.separator())
        if app.isHidden {
            menu.addItem(menuItem("Show in LaunchGrid", action: #selector(showSelectedApp(_:)), app: app))
        } else {
            menu.addItem(menuItem("Hide from LaunchGrid", action: #selector(hideSelectedApp(_:)), app: app))
        }
        menu.addItem(.separator())
        menu.addItem(menuItem("Move to Trash...", action: #selector(moveSelectedAppToTrash(_:)), app: app))
        menu.addItem(menuItem("Complete Uninstall...", action: #selector(completeUninstallSelectedApp(_:)), app: app))
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    private func showFolderContextMenu(for folder: LaunchFolder, event: NSEvent) {
        let menu = NSMenu()
        menu.addItem(folderMenuItem("Open", action: #selector(openSelectedFolder(_:)), folder: folder))
        menu.addItem(folderMenuItem("Rename Folder", action: #selector(renameSelectedFolder(_:)), folder: folder))
        menu.addItem(.separator())
        menu.addItem(folderMenuItem("Ungroup Folder", action: #selector(ungroupSelectedFolder(_:)), folder: folder))
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    private func showBackgroundContextMenu(event: NSEvent) {
        let menu = NSMenu()
        menu.addItem(actionMenuItem("Settings", action: #selector(openSettingsFromMenu(_:))))
        menu.addItem(actionMenuItem("Refresh Apps", action: #selector(refreshFromMenu(_:))))
        menu.addItem(actionMenuItem("Reorganize Layout", action: #selector(reorganizeFromMenu(_:))))
        menu.addItem(actionMenuItem(usesVerticalScroll ? "Use Paged Browsing" : "Use Scroll Browsing", action: #selector(toggleBrowsingStyleFromMenu(_:))))
        menu.addItem(actionMenuItem(editMode ? "Exit Edit Mode" : "Enter Edit Mode", action: #selector(toggleEditModeFromMenu(_:))))
        menu.addItem(.separator())
        menu.addItem(actionMenuItem("Export Backup", action: #selector(exportBackupFromMenu(_:))))
        menu.addItem(actionMenuItem("Import Backup", action: #selector(importBackupFromMenu(_:))))
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    private func menuItem(_ title: String, action: Selector, app: AppInfo) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.representedObject = app.id
        return item
    }

    private func folderMenuItem(_ title: String, action: Selector, folder: LaunchFolder) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.representedObject = folder.id
        return item
    }

    private func moveToFolderMenuItem(for app: AppInfo) -> NSMenuItem {
        let item = NSMenuItem(title: "Move to Folder", action: nil, keyEquivalent: "")
        let submenu = NSMenu(title: "Move to Folder")

        let topLevel = NSMenuItem(title: "Top Level", action: #selector(moveSelectedAppToTopLevel(_:)), keyEquivalent: "")
        topLevel.target = self
        topLevel.representedObject = app.id
        submenu.addItem(topLevel)

        submenu.addItem(.separator())
        for folder in folders.sorted(by: { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }) {
            guard !folder.appIDs.contains(app.id) else {
                continue
            }
            let folderItem = NSMenuItem(title: folder.name, action: #selector(moveSelectedAppToFolder(_:)), keyEquivalent: "")
            folderItem.target = self
            folderItem.representedObject = AppFolderMenuAction(appID: app.id, folderID: folder.id)
            submenu.addItem(folderItem)
        }

        item.submenu = submenu
        return item
    }

    private func actionMenuItem(_ title: String, action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func openSelectedApp(_ sender: NSMenuItem) {
        performMenuAction(sender, onLaunch)
    }

    @objc private func renameSelectedApp(_ sender: NSMenuItem) {
        performMenuAction(sender, onRename)
    }

    @objc private func resetSelectedAppName(_ sender: NSMenuItem) {
        performMenuAction(sender, onResetName)
    }

    @objc private func createFolderForSelectedApp(_ sender: NSMenuItem) {
        performMenuAction(sender, onCreateSingleAppFolder)
    }

    @objc private func revealSelectedApp(_ sender: NSMenuItem) {
        performMenuAction(sender, onReveal)
    }

    @objc private func moveSelectedAppToTrash(_ sender: NSMenuItem) {
        performMenuAction(sender, onMoveToTrash)
    }

    @objc private func completeUninstallSelectedApp(_ sender: NSMenuItem) {
        performMenuAction(sender, onCompleteUninstall)
    }

    @objc private func addSelectedAppToDock(_ sender: NSMenuItem) {
        performMenuAction(sender, onAddToDock)
    }

    @objc private func refreshSelectedAppIcon(_ sender: NSMenuItem) {
        performMenuAction(sender, onRefreshIcon)
    }

    @objc private func checkSelectedAppForUpdates(_ sender: NSMenuItem) {
        performMenuAction(sender, onCheckForUpdates)
    }

    @objc private func moveSelectedAppToTopLevel(_ sender: NSMenuItem) {
        performMenuAction(sender, onMoveAppToTopLevel)
    }

    @objc private func moveSelectedAppToFolder(_ sender: NSMenuItem) {
        guard let action = sender.representedObject as? AppFolderMenuAction,
              let app = visibleApps().first(where: { $0.id == action.appID }) else {
            return
        }
        onMoveAppToFolder(app, action.folderID)
    }

    @objc private func hideSelectedApp(_ sender: NSMenuItem) {
        performMenuAction(sender, onHide)
    }

    @objc private func showSelectedApp(_ sender: NSMenuItem) {
        performMenuAction(sender, onShow)
    }

    @objc private func openSelectedFolder(_ sender: NSMenuItem) {
        performFolderMenuAction(sender, onOpenFolder)
    }

    @objc private func renameSelectedFolder(_ sender: NSMenuItem) {
        performFolderMenuAction(sender, onRenameFolder)
    }

    @objc private func ungroupSelectedFolder(_ sender: NSMenuItem) {
        performFolderMenuAction(sender, onUngroupFolder)
    }

    @objc private func openSettingsFromMenu(_ sender: NSMenuItem) {
        onOpenSettings()
    }

    @objc private func refreshFromMenu(_ sender: NSMenuItem) {
        onRefresh()
    }

    @objc private func reorganizeFromMenu(_ sender: NSMenuItem) {
        onReorganize()
    }

    @objc private func toggleBrowsingStyleFromMenu(_ sender: NSMenuItem) {
        onToggleBrowsingStyle()
    }

    @objc private func exportBackupFromMenu(_ sender: NSMenuItem) {
        onExportBackup()
    }

    @objc private func importBackupFromMenu(_ sender: NSMenuItem) {
        onImportBackup()
    }

    @objc private func toggleEditModeFromMenu(_ sender: NSMenuItem) {
        setEditMode(!editMode)
    }

    private func performMenuAction(_ sender: NSMenuItem, _ action: (AppInfo) -> Void) {
        guard let id = sender.representedObject as? String,
              let app = visibleApps().first(where: { $0.id == id }) else {
            return
        }
        action(app)
    }

    private func performFolderMenuAction(_ sender: NSMenuItem, _ action: (LaunchFolder) -> Void) {
        guard let id = sender.representedObject as? String,
              case .folder(let folder, _) = items.first(where: { $0.id == id }) else {
            return
        }
        action(folder)
    }

    private func visibleApps() -> [AppInfo] {
        items.flatMap { item -> [AppInfo] in
            switch item {
            case .app(let app):
                return [app]
            case .folder(_, let apps):
                return apps
            }
        }
    }

    private func icon(for app: AppInfo) -> NSImage {
        if let image = iconCache[app.id] {
            recordIconAccess(app.id)
            return image
        }

        let image = rasterizedIcon(forFile: app.launchPath)
        iconCache[app.id] = image
        recordIconAccess(app.id)
        trimIconCache(keeping: preferredIconIDsForCache().union([app.id]))
        return image
    }

    private func rasterizedIcon(forFile path: String) -> NSImage {
        let targetSize = NSSize(width: 80, height: 80)
        let scale = min(max(window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2, 1), 2)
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

    private func recordIconAccess(_ id: String) {
        iconCacheAccessOrder.removeAll { $0 == id }
        iconCacheAccessOrder.append(id)
    }

    private func trimIconCache(keeping preferredIDs: Set<String>) {
        let availableIDs = Set(items.flatMap(\.appIDs))
        iconCache = iconCache.filter { availableIDs.contains($0.key) }
        iconCacheAccessOrder = iconCacheAccessOrder.filter { iconCache[$0] != nil }

        let limit = iconCacheLimit()
        guard iconCache.count > limit else {
            return
        }

        let protectedIDs = preferredIDs.intersection(Set(iconCache.keys))
        while iconCache.count > limit {
            let evictionIndex = iconCacheAccessOrder.firstIndex { !protectedIDs.contains($0) }
                ?? iconCacheAccessOrder.startIndex
            guard iconCacheAccessOrder.indices.contains(evictionIndex) else {
                return
            }

            let evictedID = iconCacheAccessOrder.remove(at: evictionIndex)
            iconCache.removeValue(forKey: evictedID)
        }
    }

    private func iconCacheLimit() -> Int {
        let multiplier = usesVerticalScroll ? 2 : 3
        return max(56, min(160, pageSize * multiplier))
    }

    private func preferredIconIDsForCache() -> Set<String> {
        guard !items.isEmpty else {
            return []
        }

        if usesVerticalScroll {
            return preferredScrollingIconIDsForCache()
        }

        let indices = [currentPage - 1, currentPage, currentPage + 1]
            .filter { pages.indices.contains($0) }

        return Set(indices.flatMap { pages[$0].flatMap(\.appIDs) })
    }

    private func preferredScrollingIconIDsForCache() -> Set<String> {
        guard bounds.height > 1 else {
            return Set(items.prefix(pageSize * 2).flatMap(\.appIDs))
        }

        let metrics = gridMetrics(centerVertically: false)
        let paddedTop = verticalOffsetY - metrics.origin.y - metrics.cellHeight * 2
        let paddedBottom = verticalOffsetY + bounds.height - metrics.origin.y + metrics.cellHeight * 2
        let firstRow = max(0, Int(floor(paddedTop / metrics.cellHeight)))
        let lastRow = max(firstRow, Int(ceil(paddedBottom / metrics.cellHeight)))
        let startIndex = min(firstRow * metrics.columns, items.count)
        let endIndex = min((lastRow + 1) * metrics.columns, items.count)

        guard startIndex < endIndex else {
            return []
        }

        return Set(items[startIndex..<endIndex].flatMap(\.appIDs))
    }

    private func preferredFrameInterval() -> TimeInterval {
        let fps = window?.screen?.maximumFramesPerSecond
            ?? NSScreen.main?.maximumFramesPerSecond
            ?? 60
        let clampedFPS = min(max(fps, 60), 120)
        return 1.0 / Double(clampedFPS)
    }

    private func clamp(_ value: CGFloat, _ lower: CGFloat, _ upper: CGFloat) -> CGFloat {
        min(max(value, lower), upper)
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

private struct AppFolderMenuAction {
    let appID: String
    let folderID: String
}
