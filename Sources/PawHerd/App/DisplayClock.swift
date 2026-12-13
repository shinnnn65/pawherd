import CoreVideo
import Foundation
import os

/// VSync-synchronized display clock with adaptive low-power and paused modes.
final class DisplayClock {
    enum Pace: Equatable {
        case vsync
        case lowPower(hz: Double)
        case paused
    }

    private let onTick: () -> Void
    private var displayLink: CVDisplayLink?
    private var fallbackTimer: Timer?
    private var pace: Pace = .paused
    private var lock = os_unfair_lock_s()
    private var pendingMainDispatch = false
    private var stopped = false

    init(onTick: @escaping () -> Void) {
        self.onTick = onTick
        setupDisplayLink()
    }

    deinit {
        stop()
    }

    func setPace(_ newPace: Pace) {
        guard newPace != pace else { return }
        pace = newPace
        applyPace()
    }

    func stop() {
        os_unfair_lock_lock(&lock)
        stopped = true
        pendingMainDispatch = false
        os_unfair_lock_unlock(&lock)

        fallbackTimer?.invalidate()
        fallbackTimer = nil
        if let displayLink {
            CVDisplayLinkStop(displayLink)
            self.displayLink = nil
        }
    }

    private func setupDisplayLink() {
        var link: CVDisplayLink?
        guard CVDisplayLinkCreateWithActiveCGDisplays(&link) == kCVReturnSuccess, let link else {
            return
        }
        let status = CVDisplayLinkSetOutputCallback(
            link,
            { _, _, _, _, _, userInfo -> CVReturn in
                guard let userInfo else { return kCVReturnSuccess }
                let clock = Unmanaged<DisplayClock>.fromOpaque(userInfo).takeUnretainedValue()
                clock.enqueueMainTickIfNeeded()
                return kCVReturnSuccess
            },
            Unmanaged.passUnretained(self).toOpaque()
        )
        if status == kCVReturnSuccess {
            displayLink = link
        }
    }

    private func applyPace() {
        fallbackTimer?.invalidate()
        fallbackTimer = nil

        switch pace {
        case .paused:
            if let displayLink {
                CVDisplayLinkStop(displayLink)
            }

        case .lowPower(let hz):
            if let displayLink {
                CVDisplayLinkStop(displayLink)
            }
            let interval = 1.0 / max(1.0, hz)
            let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
                self?.onTick()
            }
            timer.tolerance = min(0.25, interval * 0.4)
            RunLoop.main.add(timer, forMode: .common)
            fallbackTimer = timer

        case .vsync:
            if let displayLink {
                CVDisplayLinkStart(displayLink)
            } else {
                let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
                    self?.onTick()
                }
                RunLoop.main.add(timer, forMode: .common)
                fallbackTimer = timer
            }
        }
    }

    private func enqueueMainTickIfNeeded() {
        os_unfair_lock_lock(&lock)
        let shouldSchedule = !stopped && !pendingMainDispatch
        if shouldSchedule { pendingMainDispatch = true }
        os_unfair_lock_unlock(&lock)

        guard shouldSchedule else { return }
        DispatchQueue.main.async { [weak self] in
            self?.deliverDisplayLinkTick()
        }
    }

    private func deliverDisplayLinkTick() {
        os_unfair_lock_lock(&lock)
        let active = !stopped && pace == .vsync
        pendingMainDispatch = false
        os_unfair_lock_unlock(&lock)

        if active {
            onTick()
        }
    }
}
