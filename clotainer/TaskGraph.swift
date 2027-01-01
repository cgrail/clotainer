import SwiftUI
import WorkspaceCore

/// The branches of the tasks as a graph: each one leaves the main branch, with a point for each commit and the state at its end.
/// A click on a branch selects its task for a merge. Merged tasks are part of the main branch, so they do not show.
struct TaskGraph: View {
    @Environment(AppModel.self) private var model
    let tasks: [ProjectTask]
    /// The branch of the main checkout.
    let main: String

    private static let mainY: CGFloat = 14, laneHeight: CGFloat = 52, forkX: CGFloat = 116, laneX: CGFloat = 180, dotGap: CGFloat = 28

    var body: some View {
        let lanes = tasks.filter { model.taskTarget($0) != nil && !model.tasks.isMerged($0) }
        if !lanes.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text(main).font(.callout.monospaced()).lineLimit(1).truncationMode(.middle)
                    .frame(width: Self.forkX, alignment: .leading)
                    .padding(.top, Self.mainY + 8)
                    .frame(height: 2 * Self.mainY, alignment: .top)
                ForEach(lanes) { lane($0) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { lines(lanes).accessibilityHidden(true) }
            .padding(.bottom, 4)
            Divider()
        }
    }

    private func lane(_ task: ProjectTask) -> some View {
        let isSelected = model.tasks.selected.contains(task.id), canMerge = model.tasks.canMerge(task)
        let progress = model.tasks.progress(of: task), branch = model.tasks.branches[task.id]
        return Button {
            if isSelected { model.tasks.selected.remove(task.id) } else { model.tasks.selected.insert(task.id) }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(model.taskTarget(task)?.branch ?? "detached").font(.callout.monospaced())
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .lineLimit(1)
                HStack(spacing: 10) {
                    TaskStateIcon(state: progress.state)
                        .frame(width: 26, height: 26)
                        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: Metrics.controlRadius))
                        .overlay { RoundedRectangle(cornerRadius: Metrics.controlRadius).strokeBorder(isSelected ? Color.primary : Color(nsColor: .separatorColor),
                                                                                lineWidth: isSelected ? 2 : 1) }
                    if let branch { Text(branch.detail).font(.caption.monospacedDigit()).foregroundStyle(.secondary).lineLimit(1) }
                }
                .padding(.leading, CGFloat(points(task)) * Self.dotGap)
            }
            .frame(height: Self.laneHeight, alignment: .bottom)
            .padding(.leading, Self.laneX)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!canMerge)
        .help(Text(verbatim: task.text + "\n" + progress.detail))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// The commits, and one more point for the changes that are not committed.
    private func points(_ task: ProjectTask) -> Int {
        model.tasks.branches[task.id].map { $0.dots + ($0.changedFiles > 0 ? 1 : 0) } ?? 0
    }

    private func lines(_ lanes: [ProjectTask]) -> some View {
        // The selected branches last, so that their dark lines are on top.
        let order = lanes.enumerated().map { (index: $0.offset, task: $0.element, isSelected: model.tasks.selected.contains($0.element.id)) }
            .sorted { !$0.isSelected && $1.isSelected }
        return Canvas { context, size in
            let fork = CGPoint(x: Self.forkX, y: Self.mainY)
            let straight = { (from: CGPoint, x: CGFloat) in Path { $0.move(to: from); $0.addLine(to: CGPoint(x: x, y: from.y)) } }
            context.stroke(straight(fork, size.width), with: .color(.secondary.opacity(0.3)), lineWidth: 2)
            for lane in order {
                let color = lane.isSelected ? Color.primary : Color.secondary
                // The middle of the icon at the end of the lane.
                let y = 2 * Self.mainY + CGFloat(lane.index + 1) * Self.laneHeight - 13
                let count = points(lane.task)
                var path = Path()
                path.move(to: fork)
                path.addCurve(to: CGPoint(x: Self.laneX - 10, y: y), control1: CGPoint(x: fork.x + 36, y: fork.y),
                              control2: CGPoint(x: fork.x + 14, y: y))
                path.addLine(to: CGPoint(x: Self.laneX + CGFloat(count) * Self.dotGap, y: y))
                context.stroke(path, with: .color(color), lineWidth: 2)
                let hasChanges = (model.tasks.branches[lane.task.id]?.changedFiles ?? 0) > 0
                for index in 0..<count {
                    dot(at: CGPoint(x: Self.laneX + CGFloat(index) * Self.dotGap + 4, y: y), color, isOpen: hasChanges && index == count - 1, context)
                }
            }
            context.stroke(straight(CGPoint(x: 0, y: fork.y), fork.x), with: .color(.primary), lineWidth: 3)
            for index in 0..<4 { dot(at: CGPoint(x: fork.x - CGFloat(index) * Self.dotGap, y: fork.y), .primary, isOpen: false, context) }
        }
    }

    /// An open dot is for changes that are not committed.
    private func dot(at center: CGPoint, _ color: Color, isOpen: Bool, _ context: GraphicsContext) {
        let circle = Path(ellipseIn: CGRect(x: center.x - 4.5, y: center.y - 4.5, width: 9, height: 9))
        context.fill(circle, with: .color(isOpen ? Color(nsColor: .controlBackgroundColor) : color))
        if isOpen { context.stroke(circle, with: .color(color), style: StrokeStyle(lineWidth: 1.5, dash: [3, 2])) }
    }
}
