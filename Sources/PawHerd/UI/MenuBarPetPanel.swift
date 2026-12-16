import AppKit

enum MenuBarPetAction {
    case showPetDex
    case letAllOut
    case sleepAllInNest
    case resetAllAuto
    case respawnAll
    case toggleLaserPointer
    case toggleHideAndSeek
    case showGames
}

/// Pixel themed quick actions shown by a left click on the menu bar icon.
final class MenuBarPetPanelViewController: NSViewController {
    enum Page {
        case main
        case toyBox
    }

    private let hasResetAutoAction: Bool
    private let isLaserActive: Bool
    private let isHideAndSeekActive: Bool
    private var currentPage: Page
    private let onAction: (MenuBarPetAction) -> Void
    var onSizeChanged: ((NSSize) -> Void)?

    private var actions: [MenuBarPetAction] = []
    private let stack = NSStackView()

    init(
        hasResetAutoAction: Bool,
        isLaserActive: Bool = false,
        isHideAndSeekActive: Bool = false,
        initialPage: Page = .main,
        onAction: @escaping (MenuBarPetAction) -> Void
    ) {
        self.hasResetAutoAction = hasResetAutoAction
        self.isLaserActive = isLaserActive
        self.isHideAndSeekActive = isHideAndSeekActive
        self.currentPage = initialPage
        self.onAction = onAction
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func loadView() {
        let root = NSView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.distribution = .fill
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false

        root.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -16),
            stack.topAnchor.constraint(equalTo: root.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -16),
            root.widthAnchor.constraint(equalToConstant: 286),
        ])

        view = root
        rebuildContent()
    }

    private func rebuildContent() {
        for sub in stack.arrangedSubviews {
            stack.removeArrangedSubview(sub)
            sub.removeFromSuperview()
        }
        actions.removeAll()

        switch currentPage {
        case .main:
            let heading = NSTextField(labelWithString: "伙伴互动")
            heading.font = .systemFont(ofSize: 16, weight: .bold)
            heading.textColor = AppearanceManager.shared.palette.textPrimary
            stack.addArrangedSubview(heading)

            let subtitle = NSTextField(labelWithString: "安排桌面伙伴的出行与休息")
            subtitle.font = .systemFont(ofSize: 11.5)
            subtitle.textColor = AppearanceManager.shared.palette.textSecondary
            stack.addArrangedSubview(subtitle)

            if isLaserActive {
                addAction("退出红点激光笔", action: .toggleLaserPointer, style: .primary, to: stack)
            }
            if isHideAndSeekActive {
                addAction("退出窗口捉迷藏", action: .toggleHideAndSeek, style: .primary, to: stack)
            }
            addAction("宠物图鉴…", action: .showPetDex, style: .mint, to: stack)
            addNavigationButton("玩具箱…", style: .primary, selector: #selector(openToyBoxPage), to: stack)
            addAction("游戏战绩…", action: .showGames, style: .secondary, to: stack)
            addSeparator(to: stack)
            addAction("全员出来溜达", action: .letAllOut, style: .primary, to: stack)
            addAction("全员回屋睡觉", action: .sleepAllInNest, style: .secondary, to: stack)
            if hasResetAutoAction {
                addAction("全员恢复自动跟随", action: .resetAllAuto, style: .mint, to: stack)
            }
            addSeparator(to: stack)
            addAction("桌面宠物重新集合", action: .respawnAll, style: .secondary, to: stack)

        case .toyBox:
            let heading = NSTextField(labelWithString: "互动游戏")
            heading.font = .systemFont(ofSize: 16, weight: .bold)
            heading.textColor = AppearanceManager.shared.palette.textPrimary
            stack.addArrangedSubview(heading)

            let subtitle = NSTextField(labelWithString: "选择桌面互动玩具（小木屋上方可一键退出）")
            subtitle.font = .systemFont(ofSize: 11.5)
            subtitle.textColor = AppearanceManager.shared.palette.textSecondary
            stack.addArrangedSubview(subtitle)

            addNavigationButton("← 返回伙伴互动", style: .secondary, selector: #selector(openMainPage), to: stack)
            addSeparator(to: stack)
            addAction(isLaserActive ? "退出红点激光笔" : "红点激光笔",
                      action: .toggleLaserPointer, style: .primary, to: stack)
            addAction(isHideAndSeekActive ? "退出窗口捉迷藏" : "窗口捉迷藏",
                      action: .toggleHideAndSeek, style: .mint, to: stack)
            addSeparator(to: stack)
            addAction("游戏战绩与排行…", action: .showGames, style: .secondary, to: stack)
        }

        view.layoutSubtreeIfNeeded()
        let size = NSSize(width: 286, height: stack.fittingSize.height + 32)
        preferredContentSize = size
        onSizeChanged?(size)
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

    private func addNavigationButton(_ title: String, style: PixelActionButton.Style,
                                     selector: Selector, to stack: NSStackView) {
        let button = PixelActionButton(title: title, style: style, target: self, action: selector)
        button.fontSize = 12
        button.minWidth = 252
        button.buttonHeight = 34
        button.widthAnchor.constraint(equalToConstant: 254).isActive = true
        stack.addArrangedSubview(button)
    }

    private func addSeparator(to stack: NSStackView) {
        let separator = NSBox()
        separator.boxType = .separator
        separator.widthAnchor.constraint(equalToConstant: 254).isActive = true
        separator.heightAnchor.constraint(equalToConstant: 1).isActive = true
        stack.addArrangedSubview(separator)
    }

    @objc private func openToyBoxPage() {
        currentPage = .toyBox
        rebuildContent()
    }

    @objc private func openMainPage() {
        currentPage = .main
        rebuildContent()
    }

    @objc private func performAction(_ sender: NSControl) {
        guard actions.indices.contains(sender.tag) else { return }
        onAction(actions[sender.tag])
    }
}
