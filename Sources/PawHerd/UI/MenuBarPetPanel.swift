import AppKit

enum MenuBarPetAction {
    case showPetDex
    case letAllOut
    case sleepAllInNest
    case resetAllAuto
    case respawnAll
    #if DEBUG
    case debugTriggerRandomEncounter
    case debugTriggerAllEncounters
    case debugGrantActiveDayAll
    case debugResetRoster
    #endif
}

/// Pixel themed quick actions shown by a left click on the menu bar icon.
final class MenuBarPetPanelViewController: NSViewController {
    private let hasResetAutoAction: Bool
    private let onAction: (MenuBarPetAction) -> Void
    private var actions: [MenuBarPetAction] = []

    init(hasResetAutoAction: Bool, onAction: @escaping (MenuBarPetAction) -> Void) {
        self.hasResetAutoAction = hasResetAutoAction
        self.onAction = onAction
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func loadView() {
        let root = NSView()
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.distribution = .fill
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false

        let heading = NSTextField(labelWithString: "伙伴互动")
        heading.font = .systemFont(ofSize: 16, weight: .bold)
        heading.textColor = AppearanceManager.shared.palette.textPrimary
        stack.addArrangedSubview(heading)

        let subtitle = NSTextField(labelWithString: "安排桌面伙伴的出行与休息")
        subtitle.font = .systemFont(ofSize: 11.5)
        subtitle.textColor = AppearanceManager.shared.palette.textSecondary
        stack.addArrangedSubview(subtitle)

        addAction("宠物图鉴…", action: .showPetDex, style: .mint, to: stack)
        addSeparator(to: stack)
        addAction("全员出来溜达", action: .letAllOut, style: .primary, to: stack)
        addAction("全员回屋睡觉", action: .sleepAllInNest, style: .secondary, to: stack)
        if hasResetAutoAction {
            addAction("全员恢复自动跟随", action: .resetAllAuto, style: .mint, to: stack)
        }
        addSeparator(to: stack)
        addAction("桌面宠物重新集合", action: .respawnAll, style: .secondary, to: stack)

        #if DEBUG
        addSeparator(to: stack)
        addAction("一键触发随机偶遇", action: .debugTriggerRandomEncounter, style: .secondary, to: stack)
        addAction("一键偶遇全部预置宠物", action: .debugTriggerAllEncounters, style: .secondary, to: stack)
        addAction("全员 +1 活跃日（+100 XP）", action: .debugGrantActiveDayAll, style: .secondary, to: stack)
        addAction("重置图鉴", action: .debugResetRoster, style: .secondary, to: stack)
        #endif

        root.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -16),
            stack.topAnchor.constraint(equalTo: root.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -16),
            root.widthAnchor.constraint(equalToConstant: 286),
        ])

        view = root
        preferredContentSize = NSSize(width: 286, height: stack.fittingSize.height + 32)
    }

    private func addAction(_ title: String, action: MenuBarPetAction,
                           style: PixelActionButton.Style, to stack: NSStackView) {
        let button = PixelActionButton(title: title, style: style, target: self,
                                       action: #selector(performAction(_:)))
        button.fontSize = 12
        button.minWidth = 252
        button.buttonHeight = 34
        button.tag = actions.count
        button.widthAnchor.constraint(equalToConstant: 254).isActive = true
        actions.append(action)
        stack.addArrangedSubview(button)
    }

    private func addSeparator(to stack: NSStackView) {
        let separator = NSBox()
        separator.boxType = .separator
        separator.widthAnchor.constraint(equalToConstant: 254).isActive = true
        separator.heightAnchor.constraint(equalToConstant: 1).isActive = true
        stack.addArrangedSubview(separator)
    }

    @objc private func performAction(_ sender: NSControl) {
        guard actions.indices.contains(sender.tag) else { return }
        onAction(actions[sender.tag])
    }
}
