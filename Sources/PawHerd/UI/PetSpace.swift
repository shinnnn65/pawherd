import AppKit

// MARK: - 宠物空间主控制器（满画幅 2.5D 等距像素小屋 + 底部选中宠物档案卡）

final class PetSpaceViewController: NSViewController {
    let world: PetWorld

    private let roomCanvas: PetRoomCanvasView
    private let windowPopup = WindowAppearancePopupView()
    private let roomDivider = NSView()
    private let detailCard = PetDetailCardView()

    private var orderedPets: [Pet] = []
    private var selectedPetID: String?

    init(world: PetWorld, useMetal: Bool = MetalEngine.isAvailable) {
        self.world = world
        self.roomCanvas = PetRoomCanvasView(world: world, useMetal: useMetal)
        self.roomCanvas.usesExternalClock = true
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func loadView() {
        view = NSView()

        roomCanvas.translatesAutoresizingMaskIntoConstraints = false
        roomCanvas.onSelectPet = { [weak self] pet in
            self?.setWindowPopupVisible(false)
            self?.selectPet(pet)
        }
        roomCanvas.onClickWindow = { [weak self] in
            guard let self else { return }
            self.setWindowPopupVisible(self.windowPopup.isHidden)
        }
        roomCanvas.onClickEmptyArea = { [weak self] in
            self?.setWindowPopupVisible(false)
        }

        windowPopup.translatesAutoresizingMaskIntoConstraints = false
        windowPopup.isHidden = true
        windowPopup.onClose = { [weak self] in
            self?.setWindowPopupVisible(false)
        }

        roomDivider.wantsLayer = true
        roomDivider.translatesAutoresizingMaskIntoConstraints = false

        detailCard.translatesAutoresizingMaskIntoConstraints = false
        detailCard.onTogglePresence = { [weak self] pet in
            guard let self else { return }
            if pet.inNest || pet.state == .returningToNest {
                self.world.letOutToPlay(pet, from: CGPoint(x: self.world.nestPos.x, y: self.world.nestPos.y + 30))
            } else {
                self.world.forceBackToNest(pet)
            }
            self.reloadPets()
        }
        detailCard.onLaunchApp = { [weak self] pet in
            self?.world.wakeAndLaunch(pet)
            self?.reloadPets()
        }
        detailCard.onRestoreAuto = { [weak self] pet in
            self?.world.restoreAutomaticPresence(pet)
            self?.reloadPets()
        }

        view.addSubview(roomCanvas)
        view.addSubview(windowPopup)
        view.addSubview(roomDivider)
        view.addSubview(detailCard)

        NSLayoutConstraint.activate([
            roomCanvas.topAnchor.constraint(equalTo: view.topAnchor),
            roomCanvas.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            roomCanvas.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            // 浮在房间右上区域，避免遮挡左侧窗户与投射到地毯上的光斑，方便拖动滑块实时预览
            windowPopup.topAnchor.constraint(equalTo: roomCanvas.topAnchor, constant: 12),
            windowPopup.trailingAnchor.constraint(equalTo: roomCanvas.trailingAnchor, constant: -14),
            windowPopup.widthAnchor.constraint(equalToConstant: 336),

            roomDivider.topAnchor.constraint(equalTo: roomCanvas.bottomAnchor),
            roomDivider.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            roomDivider.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            roomDivider.heightAnchor.constraint(equalToConstant: 2),

            detailCard.topAnchor.constraint(equalTo: roomDivider.bottomAnchor, constant: 10),
            detailCard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            detailCard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            detailCard.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -12),
            detailCard.heightAnchor.constraint(equalToConstant: 82),
        ])

        applyTheme()
    }

    var isVisiblyAnimatingRoom: Bool {
        roomCanvas.isVisiblyAnimating
    }

    func tickRoomIfVisible(now: CFTimeInterval) {
        roomCanvas.stepIfNeeded(now: now)
    }

    func setActive(_ active: Bool) {
        roomCanvas.setAnimating(active)
        if !active {
            setWindowPopupVisible(false)
        }
    }

    private func setWindowPopupVisible(_ visible: Bool) {
        windowPopup.isHidden = !visible
        if visible {
            windowPopup.reload()
            windowPopup.applyTheme()
        }
    }

    func applyTheme() {
        let p = AppearanceManager.shared.palette
        roomDivider.layer?.backgroundColor = p.divider.cgColor
        roomCanvas.invalidateBackdrop()
        windowPopup.reload()
        windowPopup.applyTheme()
        detailCard.applyTheme()
    }

    func reloadLanguage() {
        windowPopup.reloadLanguage()
        detailCard.reloadLanguage()
        reloadPets()
        roomCanvas.invalidateBackdrop()
        roomCanvas.needsDisplay = true
    }

    func reloadPets() {
        _ = view
        orderedPets = world.pets.sorted {
            if $0.level != $1.level { return $0.level > $1.level }
            return $0.def.localizedName.localizedStandardCompare($1.def.localizedName) == .orderedAscending
        }
        if let id = selectedPetID, !orderedPets.contains(where: { $0.def.id == id }) {
            selectedPetID = nil
        }
        if selectedPetID == nil {
            selectedPetID = orderedPets.first(where: { $0.inNest })?.def.id ?? orderedPets.first?.def.id
        }
        let selected = orderedPets.first(where: { $0.def.id == selectedPetID })
        roomCanvas.syncPets(orderedPets, selectedID: selectedPetID)
        detailCard.update(pet: selected)
    }

    private func selectPet(_ pet: Pet) {
        selectedPetID = pet.def.id
        roomCanvas.selectedPetID = pet.def.id
        detailCard.update(pet: pet)
    }
}
