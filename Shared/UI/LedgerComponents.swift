import SwiftData
import SwiftUI
import TaskCore

public struct ProjectProgressRing: View {
    public let progress: Double
    public let tint: Color
    public let size: CGFloat

    public init(progress: Double, tint: Color, size: CGFloat = 16) {
        self.progress = min(max(progress, 0), 1)
        self.tint = tint
        self.size = size
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(tint.opacity(0.12))
            Circle()
                .stroke(tint.opacity(0.8), lineWidth: 1.75)
            if progress > 0 {
                PieSliceShape(progress: progress)
                    .fill(tint)
                    .padding(2.5)
            } else {
                Circle()
                    .fill(tint.opacity(0.65))
                    .frame(width: size * 0.28, height: size * 0.28)
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel("\(Int(progress * 100))% complete")
    }
}

private struct PieSliceShape: Shape {
    let progress: Double

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        path.move(to: center)
        path.addArc(
            center: center,
            radius: radius,
            startAngle: .degrees(-90),
            endAngle: .degrees(-90 + 360 * min(max(progress, 0), 1)),
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

public struct LedgerSectionHeader: View {
    public let title: String
    public let subtitle: String?
    public let count: Int
    public let accent: Color?
    public let systemImage: String?
    public let palette: CivicPalette

    public init(
        title: String,
        subtitle: String? = nil,
        count: Int,
        accent: Color? = nil,
        systemImage: String? = nil,
        palette: CivicPalette
    ) {
        self.title = title
        self.subtitle = subtitle
        self.count = count
        self.accent = accent
        self.systemImage = systemImage
        self.palette = palette
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(accent ?? palette.inkTertiary)
                }
                Text(title.uppercased())
                    .font(CivicTypography.sectionHeader)
                    .tracking(0.8)
                    .foregroundStyle(accent ?? palette.inkSecondary)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(CivicTypography.microBadge)
                        .foregroundStyle(palette.inkTertiary)
                }
                if count > 0 {
                    Text("\(count)")
                        .font(CivicTypography.microBadge)
                        .foregroundStyle(palette.inkTertiary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(palette.surfaceSubtle))
                }
                Spacer()
            }
            Rectangle()
                .fill(palette.hairline)
                .frame(height: 1)
        }
        .padding(.top, 14)
        .padding(.bottom, 4)
    }
}

public struct TaskLedgerRow: View {
    @Environment(\.modelContext) private var modelContext

    public let task: TaskItem
    public let isSelected: Bool
    public let palette: CivicPalette
    public let hideEveningPill: Bool
    public let onToggleComplete: () -> Void
    public let onSelect: () -> Void
    public let onToggleMultiSelect: (() -> Void)?
    public let onReschedule: (QuickSchedulePreset) -> Void
    public let onStartFocus: () -> Void
    public let onDelete: () -> Void
    public let onSelectTag: ((String) -> Void)?

    @State private var swipeOffset: CGFloat = 0
    @State private var showQuickRescheduleTray: Bool = false
    @State private var isChecklistExpanded: Bool = false

    public init(
        task: TaskItem,
        isSelected: Bool,
        palette: CivicPalette,
        hideEveningPill: Bool = false,
        onToggleComplete: @escaping () -> Void,
        onSelect: @escaping () -> Void,
        onToggleMultiSelect: (() -> Void)? = nil,
        onReschedule: @escaping (QuickSchedulePreset) -> Void,
        onStartFocus: @escaping () -> Void,
        onDelete: @escaping () -> Void,
        onSelectTag: ((String) -> Void)? = nil
    ) {
        self.task = task
        self.isSelected = isSelected
        self.palette = palette
        self.hideEveningPill = hideEveningPill
        self.onToggleComplete = onToggleComplete
        self.onSelect = onSelect
        self.onToggleMultiSelect = onToggleMultiSelect
        self.onReschedule = onReschedule
        self.onStartFocus = onStartFocus
        self.onDelete = onDelete
        self.onSelectTag = onSelectTag
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 10) {
                CivicCheckbox(
                    isCompleted: task.status == .completed,
                    strokeColor: checkboxStrokeColor,
                    emerald: palette.emerald,
                    size: 19,
                    action: onToggleComplete
                )
                .padding(.top, 1)

                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(task.title)
                            .font(CivicTypography.taskTitle)
                            .foregroundStyle(task.status == .completed ? palette.inkTertiary : palette.inkPrimary)
                            .strikethrough(task.status == .completed, color: palette.inkTertiary)
                            .lineLimit(2)

                        Spacer(minLength: 8)

                        if let deadline = task.deadline {
                            let isOverdue = deadline < Calendar.current.startOfDay(for: Date()) && !task.status.isClosed
                            CivicPill(
                                "Due " + NaturalLanguageParser.shortDateLabel(deadline),
                                foreground: palette.crimson,
                                background: palette.crimsonSoft,
                                border: isOverdue ? palette.crimson.opacity(0.45) : nil,
                                systemImage: "flag.fill"
                            )
                        }
                    }

                    if hasMetadata {
                        FlowMetaRow(spacing: 6) {
                            if task.isUrgentAlarm {
                                CivicPill(
                                    "Alarm",
                                    foreground: palette.crimson,
                                    background: palette.crimsonSoft,
                                    systemImage: "bell.badge"
                                )
                            }
                            if task.isEvening && !hideEveningPill {
                                CivicPill(
                                    "Evening",
                                    foreground: palette.amber,
                                    background: palette.amberSoft,
                                    systemImage: "moon.stars"
                                )
                            }
                            if task.status == .someday {
                                CivicPill(
                                    "Someday",
                                    foreground: palette.inkSecondary,
                                    background: palette.surfaceSubtle,
                                    systemImage: "archivebox"
                                )
                            }
                            if let startDate = task.startDate, !Calendar.current.isDateInToday(startDate) {
                                CivicPill(
                                    NaturalLanguageParser.shortDateLabel(startDate),
                                    foreground: palette.inkSecondary,
                                    background: palette.surfaceSubtle,
                                    systemImage: "calendar"
                                )
                            }
                            if let project = task.project {
                                CivicPill(
                                    "#\(project.title)",
                                    foreground: palette.inkSecondary,
                                    background: palette.surfaceSubtle
                                )
                            }
                            if let badge = task.priority.shortBadge {
                                CivicPill(
                                    badge,
                                    foreground: palette.color(for: task.priority),
                                    background: palette.surfaceSubtle
                                )
                            }
                            if let rule = task.recurrence {
                                CivicPill(
                                    rule.humanSummary,
                                    foreground: palette.inkTertiary,
                                    background: palette.surfaceSubtle,
                                    systemImage: "arrow.trianglehead.2.clockwise"
                                )
                            }
                            let subTotal = (task.subtasks ?? []).count
                            if subTotal > 0 {
                                Button {
                                    withAnimation(.snappy(duration: 0.18)) {
                                        isChecklistExpanded.toggle()
                                    }
                                } label: {
                                    CivicPill(
                                        "\(task.completedSubtaskCount)/\(subTotal)",
                                        foreground: isChecklistExpanded ? palette.cobalt : palette.inkSecondary,
                                        background: isChecklistExpanded ? palette.cobaltSoft : palette.surfaceSubtle,
                                        systemImage: isChecklistExpanded ? "chevron.down" : "checklist"
                                    )
                                }
                                .buttonStyle(.plain)
                                .help("Expand checklist inline")
                            }
                            let attachCount = (task.attachments ?? []).count
                            if attachCount > 0 {
                                CivicPill(
                                    "\(attachCount)",
                                    foreground: palette.inkSecondary,
                                    background: palette.surfaceSubtle,
                                    systemImage: "paperclip"
                                )
                            }
                            ForEach((task.tags ?? []).prefix(3), id: \.id) { tag in
                                Button {
                                    onSelectTag?(tag.name)
                                } label: {
                                    Text("@\(tag.name)")
                                        .font(CivicTypography.microBadge)
                                        .foregroundStyle(palette.inkTertiary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if isChecklistExpanded && !task.sortedSubtasks.isEmpty {
                        VStack(alignment: .leading, spacing: 5) {
                            ForEach(task.sortedSubtasks) { sub in
                                HStack(spacing: 7) {
                                    CivicCheckbox(
                                        isCompleted: sub.isCompleted,
                                        strokeColor: palette.inkTertiary,
                                        emerald: palette.emerald,
                                        size: 14
                                    ) {
                                        sub.isCompleted.toggle()
                                        sub.completedAt = sub.isCompleted ? Date() : nil
                                        task.updatedAt = Date()
                                        WorkspaceService(modelContext: modelContext).saveAndNotify()
                                    }
                                    Text(sub.title)
                                        .font(.system(size: 12.5))
                                        .strikethrough(sub.isCompleted, color: palette.inkTertiary)
                                        .foregroundStyle(sub.isCompleted ? palette.inkTertiary : palette.inkSecondary)
                                        .lineLimit(1)
                                }
                            }
                        }
                        .padding(.top, 4)
                        .padding(.leading, 2)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    #if os(macOS)
                    if NSEvent.modifierFlags.contains(.command) || NSEvent.modifierFlags.contains(.shift) {
                        onToggleMultiSelect?()
                        return
                    }
                    #endif
                    onSelect()
                }
            }
            #if os(iOS)
            .padding(.horizontal, 6)
            .padding(.vertical, 10)
            #else
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            #endif
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? palette.cobaltSoft.opacity(0.65) : .clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(isSelected ? palette.cobalt.opacity(0.35) : .clear, lineWidth: 1)
            )

            if showQuickRescheduleTray {
                HStack(spacing: 8) {
                    Text("RESCHEDULE:")
                        .font(CivicTypography.microBadge)
                        .foregroundStyle(palette.inkTertiary)
                    ForEach([QuickSchedulePreset.today, .tonight, .tomorrow, .nextWeek, .someday]) { preset in
                        Button(preset.label) {
                            onReschedule(preset)
                            withAnimation(.snappy) { showQuickRescheduleTray = false }
                        }
                        .font(CivicTypography.microBadge)
                        .foregroundStyle(palette.cobalt)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(palette.cobaltSoft))
                        .buttonStyle(.plain)
                    }
                    Spacer()
                    Button {
                        withAnimation(.snappy) { showQuickRescheduleTray = false }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(palette.inkTertiary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Dismiss quick reschedule")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(palette.surfaceSubtle.opacity(0.6))
            }

            Rectangle()
                .fill(palette.hairline)
                .frame(height: 1)
                #if os(iOS)
                .padding(.leading, 38)
                #else
                .padding(.leading, 40)
                #endif
        }
        .draggable(task.id.uuidString)
        .offset(x: swipeOffset)
        .gesture(
            DragGesture(minimumDistance: 24, coordinateSpace: .local)
                .onChanged { value in
                    guard abs(value.translation.width) > abs(value.translation.height) * 1.4 else { return }
                    swipeOffset = max(-96, min(96, value.translation.width * 0.6))
                }
                .onEnded { value in
                    let dx = value.translation.width
                    withAnimation(.snappy) {
                        swipeOffset = 0
                        if dx > 72 {
                            onToggleComplete()
                        } else if dx < -72 {
                            showQuickRescheduleTray.toggle()
                        }
                    }
                }
        )
        .contextMenu {
            Button(action: onToggleComplete) {
                Label(task.status == .completed ? "Reopen Task" : "Complete Task", systemImage: "checkmark.circle")
            }
            Button(action: onStartFocus) {
                Label("Start Focus Session", systemImage: "timer")
            }
            if let onToggleMultiSelect {
                Button(action: onToggleMultiSelect) {
                    Label(isSelected ? "Deselect Task" : "Add to Selection", systemImage: "checkmark.square")
                }
            }
            Divider()
            Menu("Reschedule") {
                ForEach(QuickSchedulePreset.allCases) { preset in
                    Button(preset.label) {
                        onReschedule(preset)
                    }
                }
            }
            Divider()
            Button(role: .destructive, action: onDelete) {
                Label("Delete Task", systemImage: "trash")
            }
        }
    }

    private var checkboxStrokeColor: Color {
        if task.isUrgentAlarm || task.priority == .high {
            return palette.crimson
        }
        if task.priority == .medium {
            return palette.amber
        }
        return palette.inkTertiary
    }

    private var hasMetadata: Bool {
        task.isUrgentAlarm
            || (task.isEvening && !hideEveningPill)
            || task.status == .someday
            || (task.startDate != nil && !Calendar.current.isDateInToday(task.startDate!))
            || task.project != nil
            || task.priority != .none
            || task.recurrence != nil
            || !(task.subtasks ?? []).isEmpty
            || !(task.attachments ?? []).isEmpty
            || !(task.tags ?? []).isEmpty
    }
}

public struct BatchSelectionBar: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var allTasks: [TaskItem]
    @Bindable public var nav: CivicNavigationState
    public let palette: CivicPalette

    public init(nav: CivicNavigationState, palette: CivicPalette) {
        self.nav = nav
        self.palette = palette
    }

    private var selectedTasks: [TaskItem] {
        let ids = nav.selectedTaskIDs
        guard ids.count > 1 else { return [] }
        return allTasks.filter { ids.contains($0.id) }
    }

    public var body: some View {
        if selectedTasks.count > 1 {
            let service = WorkspaceService(modelContext: modelContext)
            HStack(spacing: 12) {
                Text("\(selectedTasks.count) selected")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(palette.cobalt)

                Divider().frame(height: 16)

                Button {
                    service.batchComplete(selectedTasks)
                    nav.showToast("Completed \(selectedTasks.count) tasks")
                    nav.clearSelection()
                } label: {
                    Label("Complete", systemImage: "checkmark.circle")
                        .font(.system(size: 12.5, weight: .medium))
                }
                .buttonStyle(.plain)

                Button {
                    nav.isBatchScheduleSheetPresented = true
                } label: {
                    Label("Schedule", systemImage: "calendar")
                        .font(.system(size: 12.5, weight: .medium))
                }
                .buttonStyle(.plain)

                Button {
                    nav.isBatchMoveSheetPresented = true
                } label: {
                    Label("Move", systemImage: "folder")
                        .font(.system(size: 12.5, weight: .medium))
                }
                .buttonStyle(.plain)

                Button(role: .destructive) {
                    let count = selectedTasks.count
                    service.batchDelete(selectedTasks)
                    nav.showToast("Deleted \(count) tasks")
                    nav.clearSelection()
                } label: {
                    Label("Delete", systemImage: "trash")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(palette.crimson)
                }
                .buttonStyle(.plain)

                Spacer(minLength: 4)

                Button {
                    nav.clearSelection()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.inkTertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear selection")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 10).fill(palette.surfaceElevated))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(palette.cobalt.opacity(0.4), lineWidth: 1))
            .shadow(color: .black.opacity(0.10), radius: 10, y: 4)
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
    }
}

private struct WrappingFlowLayout: Layout {
    let horizontalSpacing: CGFloat
    let verticalSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var lineHeight: CGFloat = 0
        var usedWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > 0 && currentX + size.width > maxWidth {
                currentX = 0
                currentY += lineHeight + verticalSpacing
                lineHeight = 0
            }
            usedWidth = max(usedWidth, currentX + size.width)
            currentX += size.width + horizontalSpacing
            lineHeight = max(lineHeight, size.height)
        }
        return CGSize(width: min(usedWidth, maxWidth), height: currentY + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > bounds.minX && currentX + size.width > bounds.maxX {
                currentX = bounds.minX
                currentY += lineHeight + verticalSpacing
                lineHeight = 0
            }
            subview.place(at: CGPoint(x: currentX, y: currentY), proposal: ProposedViewSize(size))
            currentX += size.width + horizontalSpacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}

public struct FlowMetaRow<Content: View>: View {
    public let spacing: CGFloat
    @ViewBuilder public let content: () -> Content

    public init(spacing: CGFloat = 6, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    public var body: some View {
        WrappingFlowLayout(horizontalSpacing: spacing, verticalSpacing: 5) {
            content()
        }
    }
}

public struct FocusBannerBar: View {
    public let palette: CivicPalette
    @State private var focus = FocusTimerStore.shared

    public init(palette: CivicPalette) {
        self.palette = palette
    }

    public var body: some View {
        if focus.isActive {
            HStack(spacing: 12) {
                Image(systemName: "timer")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(palette.amber)

                VStack(alignment: .leading, spacing: 2) {
                    Text(focus.activeTaskTitle)
                        .font(CivicTypography.taskTitle)
                        .foregroundStyle(palette.inkPrimary)
                        .lineLimit(1)
                    if !focus.activeProjectTitle.isEmpty {
                        Text("#\(focus.activeProjectTitle)")
                            .font(CivicTypography.microBadge)
                            .foregroundStyle(palette.inkSecondary)
                    }
                }

                Spacer()

                Text(focus.formattedRemaining)
                    .font(CivicTypography.ledgerMeta)
                    .monospacedDigit()
                    .foregroundStyle(palette.amber)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(palette.amberSoft))

                Button {
                    focus.togglePause()
                } label: {
                    Image(systemName: focus.state == .running ? "pause.fill" : "play.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.inkPrimary)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(palette.surfaceSubtle))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(focus.state == .running ? "Pause focus timer" : "Resume focus timer")

                Button {
                    focus.stop()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.inkSecondary)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(palette.surfaceSubtle))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Stop focus timer")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(palette.amber.opacity(0.45), lineWidth: 1)
            )
        }
    }
}

public struct CalendarOverlayStrip: View {
    public let events: [CalendarOverlayEvent]
    public let palette: CivicPalette
    public let onRequestAccess: () -> Void
    public let onDismiss: (() -> Void)?
    public let isAuthorized: Bool

    public init(
        events: [CalendarOverlayEvent],
        palette: CivicPalette,
        isAuthorized: Bool,
        onDismiss: (() -> Void)? = nil,
        onRequestAccess: @escaping () -> Void
    ) {
        self.events = events
        self.palette = palette
        self.isAuthorized = isAuthorized
        self.onDismiss = onDismiss
        self.onRequestAccess = onRequestAccess
    }

    public var body: some View {
        if !isAuthorized {
            HStack(spacing: 10) {
                Image(systemName: "calendar")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.inkTertiary)
                Text("Show Apple Calendar in Today")
                    .font(.system(size: 12.5))
                    .foregroundStyle(palette.inkSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.9)
                Spacer()
                Button("Connect", action: onRequestAccess)
                    .font(CivicTypography.microBadge)
                    .foregroundStyle(palette.cobalt)
                    .buttonStyle(.plain)
                if let onDismiss {
                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(palette.inkTertiary)
                            .frame(width: 20, height: 20)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Hide Calendar banner (re-enable in Settings)")
                    .accessibilityLabel("Dismiss Calendar banner")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(palette.surfaceSubtle.opacity(0.6)))
        } else if !events.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label("APPLE CALENDAR TODAY", systemImage: "calendar")
                        .font(CivicTypography.sectionHeader)
                        .foregroundStyle(palette.inkSecondary)
                    Spacer()
                    Text("\(events.count) events")
                        .font(CivicTypography.microBadge)
                        .foregroundStyle(palette.inkTertiary)
                }
                VStack(spacing: 4) {
                    ForEach(events.prefix(4)) { ev in
                        HStack(spacing: 10) {
                            Text(ev.timeLabel)
                                .font(CivicTypography.ledgerMeta)
                                .foregroundStyle(palette.cobalt)
                                .frame(width: 52, alignment: .leading)
                            Text(ev.title)
                                .font(.system(size: 13))
                                .foregroundStyle(palette.inkPrimary)
                                .lineLimit(1)
                            Spacer()
                            Text(ev.calendarTitle)
                                .font(CivicTypography.microBadge)
                                .foregroundStyle(palette.inkTertiary)
                        }
                        .padding(.vertical, 3)
                    }
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(palette.surfaceSubtle.opacity(0.75))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(palette.hairline, lineWidth: 1)
            )
        }
    }
}
