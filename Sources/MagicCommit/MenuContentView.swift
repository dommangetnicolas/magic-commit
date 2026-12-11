import AppKit
import ServiceManagement
import SwiftUI

// MARK: - Theme

enum Theme {
    static let magic = LinearGradient(
        colors: [Color(red: 0.55, green: 0.36, blue: 0.96), Color(red: 0.93, green: 0.35, blue: 0.62)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
    static let batch = LinearGradient(
        colors: [Color(red: 1.0, green: 0.58, blue: 0.20), Color(red: 0.93, green: 0.35, blue: 0.52)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
    static let push = LinearGradient(
        colors: [Color(red: 0.20, green: 0.55, blue: 1.0), Color(red: 0.25, green: 0.40, blue: 0.95)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
}

struct PillButtonStyle<S: ShapeStyle>: ButtonStyle {
    var fill: S
    var foreground: Color = .white
    var shadow = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .semibold))
            .labelStyle(.titleAndIcon)
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(foreground)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(fill))
            .shadow(color: .black.opacity(shadow ? 0.15 : 0), radius: 2, y: 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct IconButtonStyle: ButtonStyle {
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
            .frame(width: 24, height: 24)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.primary.opacity(configuration.isPressed ? 0.14 : hovering ? 0.08 : 0))
            )
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
    }
}

// MARK: - Panel

struct MenuContentView: View {
    @EnvironmentObject private var store: ProjectStore
    @State private var contentHeight: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.5)
            content
            Divider().opacity(0.5)
            footer
        }
        .frame(width: 400)
        .fixedSize(horizontal: false, vertical: true)
        .background(
            GeometryReader { geo in
                Color.clear.preference(key: ContentHeightKey.self, value: geo.size.height)
            }
        )
        .onPreferenceChange(ContentHeightKey.self) { contentHeight = $0 }
        .background(PanelHeightSync(height: contentHeight))
        // The MenuBarExtra window is reused, so onAppear only fires once.
        // Refresh every time the panel becomes key (i.e. is opened).
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            store.panelDidOpen()
            Task { await store.refreshAll() }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
            store.panelDidClose()
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8).fill(Theme.magic)
                Image(systemName: "wand.and.stars")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 30, height: 30)

            VStack(alignment: .leading, spacing: 1) {
                Text("Magic Commit").font(.system(size: 13, weight: .semibold))
                Text(headerSubtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .contentTransition(.opacity)
            }
            Spacer()

            Button {
                Task { await store.refreshAll() }
            } label: {
                if store.isRefreshing {
                    ProgressView().controlSize(.mini)
                } else {
                    Image(systemName: "arrow.clockwise")
                }
            }
            .buttonStyle(IconButtonStyle())
            .help("Refresh")

            SortPicker()

            Button {
                store.promptAddProjects()
            } label: {
                Image(systemName: "plus")
            }
            .buttonStyle(IconButtonStyle())
            .help("Add project…")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private var headerSubtitle: String {
        if store.projects.isEmpty { return "Add a project to get started" }
        let n = store.attentionCount
        if n == 0 { return "All projects committed & pushed" }
        let hasWorktrees = store.projects.contains { !store.linkedWorktrees(of: $0).isEmpty }
        let noun = hasWorktrees ? "checkout" : "project"
        return "\(n) \(noun)\(n == 1 ? "" : "s") need\(n == 1 ? "s" : "") attention"
    }

    @ViewBuilder
    private var content: some View {
        if store.projects.isEmpty {
            emptyState
        } else if rowCount <= 6 {
            projectList
        } else {
            ScrollView { projectList }
                .frame(height: 440)
        }
    }

    /// Number of rows shown (fold toggles are too small to count), to decide when the list should scroll.
    private var rowCount: Int {
        store.projects.reduce(0) { $0 + 1 + store.visibleWorktrees(of: $1).count }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle().fill(Color.primary.opacity(0.05))
                Image(systemName: "folder.badge.plus")
                    .font(.system(size: 24))
                    .foregroundStyle(Theme.magic)
            }
            .frame(width: 56, height: 56)
            VStack(spacing: 3) {
                Text("No projects yet").font(.system(size: 13, weight: .semibold))
                Text("Add git repositories to commit them with AI\nright from the menu bar.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Button {
                store.promptAddProjects()
            } label: {
                Label("Add Project", systemImage: "plus")
            }
            .buttonStyle(PillButtonStyle(fill: Theme.magic))
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
    }

    private var projectList: some View {
        VStack(spacing: 2) {
            ForEach(store.projects) { project in
                ProjectGroup(project: project)
            }
        }
        .padding(6)
    }

    private var footer: some View {
        HStack(spacing: 10) {
            LaunchAtLoginToggle()
            GeneratorPicker()
            Spacer()
            if let last = store.lastRefresh {
                TimelineView(.periodic(from: .now, by: 15)) { _ in
                    Text("Updated \(last.formatted(.relative(presentation: .named)))")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
            }
            Button {
                NSApp.terminate(nil)
            } label: {
                Image(systemName: "power")
            }
            .buttonStyle(IconButtonStyle())
            .keyboardShortcut("q")
            .help("Quit Magic Commit")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}

// MARK: - Sort order

/// Picks how projects are ordered (most recent activity first, or by name).
private struct SortPicker: View {
    @EnvironmentObject private var store: ProjectStore
    @AppStorage(ProjectSortOrder.defaultsKey) private var order: ProjectSortOrder = .recent

    var body: some View {
        Menu {
            Picker("Sort Projects By", selection: $order) {
                ForEach(ProjectSortOrder.allCases) { Text($0.displayName).tag($0) }
            }
            .pickerStyle(.inline)
        } label: {
            Image(systemName: "arrow.up.arrow.down")
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .buttonStyle(IconButtonStyle())
        .fixedSize()
        .help("Sort projects by \(order.displayName.lowercased())")
        .disabled(store.projects.count < 2)
        .onChange(of: order) { store.sortProjects() }
    }
}

// MARK: - Message generator

/// Picks the tool that writes commit messages (oco, or the local Claude Code or OpenCode CLI).
private struct GeneratorPicker: View {
    @AppStorage(MessageGenerator.defaultsKey) private var generator: MessageGenerator = .oco

    var body: some View {
        Menu {
            Picker("Commit messages by", selection: $generator) {
                ForEach(MessageGenerator.allCases) { Text($0.displayName).tag($0) }
            }
            .pickerStyle(.inline)
        } label: {
            Label(generator.shortName, systemImage: "sparkles")
                .font(.system(size: 11))
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .help("Tool that writes commit messages")
    }
}

// MARK: - Panel sizing

private struct ContentHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// MenuBarExtra's window grows with its content but often fails to shrink
/// back, leaving empty space at the bottom. Force the window's content height
/// to match the SwiftUI content, keeping the top edge pinned under the menu bar.
private struct PanelHeightSync: NSViewRepresentable {
    var height: CGFloat

    func makeNSView(context: Context) -> NSView { NSView() }

    func updateNSView(_ view: NSView, context: Context) {
        let height = height
        DispatchQueue.main.async {
            guard height > 0, let window = view.window else { return }
            let content = window.contentRect(forFrameRect: window.frame)
            let delta = height - content.height
            guard abs(delta) > 0.5 else { return }
            var frame = window.frame
            frame.size.height += delta
            frame.origin.y -= delta
            window.setFrame(frame, display: true)
        }
    }
}

// MARK: - Project group

/// A repository's main checkout followed by its linked worktrees. Clean worktrees
/// are folded behind a toggle unless the project is expanded.
struct ProjectGroup: View {
    @EnvironmentObject private var store: ProjectStore
    let project: Project

    var body: some View {
        let linked = store.linkedWorktrees(of: project)
        let isExpanded = store.expanded.contains(project.id)
        let shown = store.visibleWorktrees(of: project)
        let hidden = linked.count - shown.count

        VStack(alignment: .leading, spacing: 2) {
            CheckoutRow(project: project, checkout: store.mainCheckout(of: project))
            ForEach(shown) { worktree in
                CheckoutRow(project: project, checkout: worktree)
                    .padding(.leading, 22)
                    .overlay(alignment: .leading) { treeLine }
            }
            if hidden > 0 || (isExpanded && linked.contains { !store.isProminent($0) }) {
                Button {
                    withAnimation(.snappy(duration: 0.25)) { store.toggleExpanded(project) }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 8, weight: .bold))
                        Text(isExpanded
                            ? "Hide clean worktrees"
                            : "\(hidden) clean worktree\(hidden == 1 ? "" : "s")")
                    }
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 3)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.leading, 70)
            }
        }
        .animation(.snappy(duration: 0.25), value: linked)
    }

    private var treeLine: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.12))
            .frame(width: 1.5)
            .padding(.leading, 23)
            .padding(.vertical, 2)
    }
}

// MARK: - Row

/// One checkout: the project's main working tree (titled with the project name)
/// or a linked worktree (titled with its branch).
struct CheckoutRow: View {
    @EnvironmentObject private var store: ProjectStore
    let project: Project
    let checkout: Worktree
    @State private var hovering = false
    @State private var showOutput = false

    private var status: GitStatus? { store.statuses[checkout.path] }
    private var activity: Activity? { store.activity[checkout.path] }
    private var log: ActionLog? { store.logs[checkout.path] }
    private var isWorktree: Bool { !checkout.isMain }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                statusIcon
                VStack(alignment: .leading, spacing: 4) {
                    title
                    detailLine
                }
                Spacer(minLength: 6)
                menu.opacity(hovering ? 1 : 0)
            }
            actions
            if let log { logView(log) }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, isWorktree ? 6 : 8)
        .background(
            RoundedRectangle(cornerRadius: 9)
                .fill(Color.primary.opacity(hovering ? 0.06 : 0))
        )
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
        .animation(.snappy(duration: 0.25), value: status)
        .animation(.snappy(duration: 0.25), value: activity)
        .animation(.snappy(duration: 0.25), value: log)
        .contextMenu { menuItems }
    }

    @ViewBuilder
    private var title: some View {
        HStack(spacing: 4) {
            if isWorktree {
                Image(systemName: "arrow.triangle.branch")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text(checkout.label)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
            } else {
                Text(project.name)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
            }
            if checkout.isLocked {
                Image(systemName: "lock.fill")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .help(checkout.lockReason.flatMap { $0.isEmpty ? nil : "Locked: \($0)" } ?? "Locked worktree")
            }
        }
        .help(checkout.path)
    }

    // MARK: Status icon

    private var statusIcon: some View {
        let (symbol, tint): (String, Color) = {
            if checkout.isBare { return ("shippingbox", .secondary) }
            guard let status else { return ("circle.dotted", .secondary) }
            if status.error != nil { return ("exclamationmark.triangle.fill", .red) }
            if status.hasChanges { return ("pencil", .orange) }
            if status.canPush { return ("arrow.up", .blue) }
            return ("checkmark", .green)
        }()
        let size: CGFloat = isWorktree ? 24 : 30
        return ZStack {
            Circle().fill(tint.opacity(0.15))
            if activity != nil {
                ProgressView().controlSize(.small).scaleEffect(isWorktree ? 0.65 : 0.8)
            } else {
                Image(systemName: symbol)
                    .font(.system(size: isWorktree ? 10 : 12, weight: .bold))
                    .foregroundStyle(tint)
            }
        }
        .frame(width: size, height: size)
        .frame(width: 30)
    }

    // MARK: Details

    @ViewBuilder
    private var detailLine: some View {
        if checkout.isBare {
            let n = store.linkedWorktrees(of: project).count
            Text("Bare repository · \(n) worktree\(n == 1 ? "" : "s")")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        } else if let activity {
            Text(activity.label)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        } else if let status {
            if let error = status.error {
                Text(error)
                    .font(.system(size: 11))
                    .foregroundStyle(.red)
                    .lineLimit(1)
            } else {
                HStack(spacing: 4) {
                    if isWorktree {
                        // The branch is the title; show where the worktree lives instead.
                        Chip(text: checkout.name, systemImage: "folder", truncates: true)
                            .help(checkout.path)
                    } else {
                        Chip(text: status.branch ?? "detached", systemImage: "arrow.triangle.branch", truncates: true)
                            .help(status.branch ?? "Detached HEAD")
                    }
                    if status.changes > 0 {
                        Chip(text: "\(status.changes)", systemImage: "pencil", tint: .orange)
                            .help("\(status.changes) changed file\(status.changes == 1 ? "" : "s")")
                    }
                    if status.wipCount > 0 {
                        Chip(text: "\(status.wipCount) WIP", systemImage: "bolt.fill", tint: .pink)
                            .help("\(status.wipCount) unpushed WIP commit\(status.wipCount == 1 ? "" : "s")")
                    }
                    if status.ahead > 0 {
                        Chip(text: "\(status.ahead)", systemImage: "arrow.up", tint: .blue)
                            .help("\(status.ahead) unpushed commit\(status.ahead == 1 ? "" : "s")")
                    }
                    if status.behind > 0 {
                        Chip(text: "\(status.behind)", systemImage: "arrow.down", tint: .purple)
                            .help("\(status.behind) commit\(status.behind == 1 ? "" : "s") behind upstream")
                    }
                }
            }
        } else {
            Text("Loading…")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
        }
    }

    // MARK: Actions

    private var hasActions: Bool {
        guard !checkout.isBare, activity == nil, let status, status.error == nil else { return false }
        return status.hasChanges || status.canPush || status.wipCount > 0
    }

    @ViewBuilder
    private var actions: some View {
        if hasActions, let status {
            HStack(spacing: 6) {
                if status.hasChanges {
                    Button {
                        store.commitWIP(checkout, in: project)
                    } label: {
                        Label("WIP", systemImage: "bolt.fill")
                    }
                    .buttonStyle(PillButtonStyle(fill: Color.primary.opacity(0.10), foreground: .primary, shadow: false))
                    .help("Quick commit with a \"WIP\" message (rename later with Batch oco)")

                    Button {
                        store.commit(checkout, in: project)
                    } label: {
                        Label("Commit", systemImage: "sparkles")
                    }
                    .buttonStyle(PillButtonStyle(fill: Theme.magic))
                    .help("Stage all changes and commit with \(MessageGenerator.current.shortName)")
                }
                if status.wipCount > 0 {
                    Button {
                        store.batchOco(checkout, in: project)
                    } label: {
                        Label("Batch oco · \(status.wipCount)", systemImage: "wand.and.stars")
                    }
                    .buttonStyle(PillButtonStyle(fill: Theme.batch))
                    .help("Rename \(status.wipCount) unpushed WIP commit\(status.wipCount == 1 ? "" : "s") with \(MessageGenerator.current.shortName)-generated messages")
                }
                if status.canPush {
                    Button {
                        store.push(checkout, in: project)
                    } label: {
                        Label("Push", systemImage: "arrow.up")
                    }
                    .buttonStyle(PillButtonStyle(fill: Theme.push))
                    .help(status.upstream.map { "Push to \($0)" } ?? "Push and set upstream")
                }
            }
            .padding(.leading, 40)
            .transition(.opacity)
        }
    }

    private var menu: some View {
        Menu {
            menuItems
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 20, height: 24)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
    }

    @ViewBuilder
    private var menuItems: some View {
        Button("Open in Finder") { NSWorkspace.shared.open(checkout.url) }
        if !checkout.isBare {
            Button("Open in Terminal") { openInTerminal() }
        }
        Button("Refresh") { Task { await store.refresh(project) } }
        Divider()
        if isWorktree {
            Button("Remove Worktree…", role: .destructive) { store.removeWorktree(checkout, in: project) }
                .disabled(!store.canRemove(checkout))
        } else {
            Button("Remove Project", role: .destructive) { store.remove(project) }
        }
    }

    // MARK: Log

    private func logView(_ log: ActionLog) -> some View {
        let tint: Color = log.succeeded ? .green : .red
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: log.succeeded ? "checkmark.circle.fill" : "xmark.octagon.fill")
                    .foregroundStyle(tint)
                Text(log.title)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 4)
                if !log.output.isEmpty && log.succeeded {
                    Button(showOutput ? "Hide" : "Details") { showOutput.toggle() }
                        .buttonStyle(.link)
                }
                Button {
                    store.dismissLog(checkout)
                    showOutput = false
                } label: {
                    Image(systemName: "xmark").font(.system(size: 9, weight: .bold))
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help("Dismiss")
            }
            .font(.system(size: 11))

            if showOutput || (!log.succeeded && !log.output.isEmpty) {
                ScrollView {
                    Text(log.output)
                        .font(.system(size: 10, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                }
                .frame(height: 110)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color.black.opacity(0.15)))
            }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 8).fill(tint.opacity(0.10)))
        .padding(.leading, 40)
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private func openInTerminal() {
        guard let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") else { return }
        NSWorkspace.shared.open([checkout.url], withApplicationAt: terminal, configuration: NSWorkspace.OpenConfiguration())
    }
}

struct Chip: View {
    var text: String
    var systemImage: String
    var tint: Color = .secondary
    /// Only the branch name may shrink; counts always stay readable.
    var truncates = false

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: systemImage).font(.system(size: 8, weight: .bold))
            Text(text).font(.system(size: 10, weight: .medium)).lineLimit(1).truncationMode(.middle)
        }
        .fixedSize(horizontal: !truncates, vertical: true)
        .foregroundStyle(tint)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Capsule().fill(tint.opacity(0.12)))
    }
}

// MARK: - Launch at login

struct LaunchAtLoginToggle: View {
    @State private var enabled = SMAppService.mainApp.status == .enabled
    @State private var error: String?

    var body: some View {
        Toggle(isOn: Binding(
            get: { enabled },
            set: { newValue in
                do {
                    if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                    error = nil
                } catch {
                    self.error = error.localizedDescription
                }
                enabled = SMAppService.mainApp.status == .enabled
            }
        )) {
            Text("Launch at login").font(.system(size: 11))
        }
        .toggleStyle(.switch)
        .controlSize(.mini)
        .help(error ?? "Start Magic Commit when you log in")
    }
}
