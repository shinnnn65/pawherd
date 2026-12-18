import AppKit

enum MenuBarPetAction: Equatable {
    case showPetDex
    case letAllOut
    case sleepAllInNest
    case resetAllAuto
    case respawnAll
    case toggleLaserPointer
    case toggleHideAndSeek
    case togglePetPinball
    case toggleSlingshotDefense
    case startPetPinballMode(PetPinballMode)
    case showGames
}

/// Pixel themed quick actions shown by a left click on the menu bar icon.
final class MenuBarPetPanelViewController: NSViewController {
    enum Page {
        case main
        case toyBox
        case pinballModes
    }

    private let hasResetAutoAction: Bool
    private let isLaserActive: Bool
    private let isHideAndSeekActive: Bool
    private let isPetPinballActive: Bool
    private let isSlingshotDefenseActive: Bool
    private var currentPage: Page
    private let onAction: (MenuBarPetAction) -> Void
    var onSizeChanged: ((NSSize) -> Void)?

    private var actions: [MenuBarPetAction] = []
    private let stack = NSStackView()

    init(
        hasResetAutoAction: Bool,
        isLaserActive: Bool = false,
        isHideAndSeekActive: Bool = false,
        isPetPinballActive: Bool = false,
        isSlingshotDefenseActive: Bool = false,
        initialPage: Page = .main,
        onAction: @escaping (MenuBarPetAction) -> Void
    ) {
        self.hasResetAutoAction = hasResetAutoAction
        self.isLaserActive = isLaserActive
        self.isHideAndSeekActive = isHideAndSeekActive
        self.isPetPinballActive = isPetPinballActive
        self.isSlingshotDefenseActive = isSlingshotDefenseActive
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
            let heading = NSTextField(labelWithString: L10n.tr("伙伴互动", en: "Companions", ja: "パートナー操作"))
            heading.font = .systemFont(ofSize: 16, weight: .bold)
            heading.textColor = AppearanceManager.shared.palette.textPrimary
            stack.addArrangedSubview(heading)

            let subtitle = NSTextField(wrappingLabelWithString: L10n.tr(
                "安排桌面伙伴的出行与休息",
                en: "Manage who roams on your desktop or rests inside",
                ja: "お出かけとお休みの管理"
            ))
            subtitle.font = .systemFont(ofSize: 11.5)
            subtitle.textColor = AppearanceManager.shared.palette.textSecondary
            subtitle.maximumNumberOfLines = 2
            subtitle.widthAnchor.constraint(lessThanOrEqualToConstant: 254).isActive = true
            stack.addArrangedSubview(subtitle)

            if isLaserActive {
                addAction(L10n.radialExitLaser, action: .toggleLaserPointer, style: .primary, to: stack)
            }
            if isHideAndSeekActive {
                addAction(L10n.tr("退出窗口捉迷藏", en: "Exit Hide & Seek", ja: "かくれんぼ終了"), action: .toggleHideAndSeek, style: .primary, to: stack)
            }
            if isPetPinballActive {
                addAction(L10n.radialExitPetPinball, action: .togglePetPinball, style: .primary, to: stack)
            }
            if isSlingshotDefenseActive {
                addAction(L10n.radialExitSlingshotDefense, action: .toggleSlingshotDefense, style: .primary, to: stack)
            }
            addAction(L10n.tr("宠物图鉴…", en: "Pet Dex…", ja: "ペット図鑑…"), action: .showPetDex, style: .mint, to: stack)
            addNavigationButton(L10n.tr("玩具箱…", en: "Toybox…", ja: "おもちゃ箱…"), style: .primary, selector: #selector(openToyBoxPage), to: stack)
            addAction(L10n.tr("游戏战绩…", en: "Game Stats…", ja: "ゲーム戦績…"), action: .showGames, style: .secondary, to: stack)
            addSeparator(to: stack)
            addAction(L10n.radialLetAllOut, action: .letAllOut, style: .primary, to: stack)
            addAction(L10n.radialSleepAll, action: .sleepAllInNest, style: .secondary, to: stack)
            if hasResetAutoAction {
                addAction(L10n.radialResetAllAuto, action: .resetAllAuto, style: .mint, to: stack)
            }
            addSeparator(to: stack)
            addAction(L10n.tr("桌面宠物重新集合", en: "Gather Desktop Pets", ja: "デスクトップに再集合"), action: .respawnAll, style: .secondary, to: stack)

        case .toyBox:
            let heading = NSTextField(labelWithString: L10n.tr("互动游戏", en: "Desktop Toys", ja: "デスクトップトイ"))
            heading.font = .systemFont(ofSize: 16, weight: .bold)
            heading.textColor = AppearanceManager.shared.palette.textPrimary
            stack.addArrangedSubview(heading)

            let subtitle = NSTextField(wrappingLabelWithString: L10n.tr(
                "选择桌面互动玩具（小木屋上方可一键退出）",
                en: "Pick a toy (use the button above the cabin to exit anytime)",
                ja: "おもちゃを選択（小屋の上のボタンでいつでも終了できます）"
            ))
            subtitle.font = .systemFont(ofSize: 11.5)
            subtitle.textColor = AppearanceManager.shared.palette.textSecondary
            subtitle.maximumNumberOfLines = 2
            subtitle.widthAnchor.constraint(lessThanOrEqualToConstant: 254).isActive = true
            stack.addArrangedSubview(subtitle)

            addNavigationButton(L10n.tr("← 返回伙伴互动", en: "← Back to Companions", ja: "← 戻る"), style: .secondary, selector: #selector(openMainPage), to: stack)
            addSeparator(to: stack)
            addAction(isLaserActive ? L10n.radialExitLaser : L10n.radialLaserPointer,
                      action: .toggleLaserPointer, style: .primary, to: stack)
            addAction(isHideAndSeekActive ? L10n.tr("退出窗口捉迷藏", en: "Exit Hide & Seek", ja: "かくれんぼ終了") : L10n.radialHideAndSeek,
                      action: .toggleHideAndSeek, style: .mint, to: stack)
            if isPetPinballActive {
                addAction(L10n.radialExitPetPinball, action: .togglePetPinball, style: .primary, to: stack)
            } else {
                addNavigationButton(L10n.radialPetPinball + "…", style: .mint, selector: #selector(openPinballModesPage), to: stack)
            }
            addAction(isSlingshotDefenseActive ? L10n.radialExitSlingshotDefense : L10n.radialSlingshotDefense,
                      action: .toggleSlingshotDefense, style: isSlingshotDefenseActive ? .primary : .mint, to: stack)
            addSeparator(to: stack)
            addAction(L10n.tr("游戏战绩与排行…", en: "Stats & Leaderboards…", ja: "戦績とランキング…"), action: .showGames, style: .secondary, to: stack)

        case .pinballModes:
            let heading = NSTextField(labelWithString: L10n.radialPinballModes)
            heading.font = .systemFont(ofSize: 16, weight: .bold)
            heading.textColor = AppearanceManager.shared.palette.textPrimary
            stack.addArrangedSubview(heading)

            let subtitle = NSTextField(wrappingLabelWithString: L10n.tr(
                "选择团子弹珠台游玩模式",
                en: "Choose a Pet Pinball rule mode",
                ja: "ペットピンボールのモードを選択"
            ))
            subtitle.font = .systemFont(ofSize: 11.5)
            subtitle.textColor = AppearanceManager.shared.palette.textSecondary
            subtitle.maximumNumberOfLines = 2
            subtitle.widthAnchor.constraint(lessThanOrEqualToConstant: 254).isActive = true
            stack.addArrangedSubview(subtitle)

            addNavigationButton(L10n.tr("← 返回玩具箱", en: "← Back to Toybox", ja: "← おもちゃ箱へ戻る"), style: .secondary, selector: #selector(openToyBoxPage), to: stack)
            addSeparator(to: stack)
            addAction("🎈 " + PetPinballMode.allHands.label, action: .startPetPinballMode(.allHands), style: .primary, to: stack)
            let allHandsDesc = NSTextField(wrappingLabelWithString: PetPinballMode.allHands.descriptionText)
            allHandsDesc.font = .systemFont(ofSize: 11)
            allHandsDesc.textColor = AppearanceManager.shared.palette.textSecondary
            allHandsDesc.widthAnchor.constraint(lessThanOrEqualToConstant: 254).isActive = true
            stack.addArrangedSubview(allHandsDesc)
            addAction("🏆 " + PetPinballMode.lastPaw.label, action: .startPetPinballMode(.lastPaw), style: .mint, to: stack)
            let lastPawDesc = NSTextField(wrappingLabelWithString: PetPinballMode.lastPaw.descriptionText)
            lastPawDesc.font = .systemFont(ofSize: 11)
            lastPawDesc.textColor = AppearanceManager.shared.palette.textSecondary
            lastPawDesc.widthAnchor.constraint(lessThanOrEqualToConstant: 254).isActive = true
            stack.addArrangedSubview(lastPawDesc)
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

    @objc private func openPinballModesPage() {
        currentPage = .pinballModes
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
