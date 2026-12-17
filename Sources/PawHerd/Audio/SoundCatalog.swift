import Foundation

/// 声明式音效清单：集中管理所有音效的资源名、响度平衡、防连点冷却与合成乐谱。
/// 后续只需往 `Resources/Sounds/<resourceName>.wav` 放入定制音频文件即可无痛覆盖对应合成音。
enum SoundCatalog {
    static func spec(for effect: SoundEffect) -> SoundCueSpec {
        switch effect {
        // MARK: - Settings
        case .toggleOn:
            return SoundCueSpec(
                resourceName: "ui_toggle_on",
                category: .sfx,
                volume: 0.75,
                minInterval: 0.10,
                synthNotes: [
                    SynthNote(start: 0.00, duration: 0.08, freq: Pitch.e5, gain: 0.18, wave: .triangle),
                    SynthNote(start: 0.06, duration: 0.14, freq: Pitch.a5, gain: 0.20, wave: .bell),
                ]
            )

        // MARK: - Achievements
        case .achievementClaimBronze:
            return SoundCueSpec(
                resourceName: "achievement_claim_bronze",
                category: .sfx,
                volume: 0.85,
                minInterval: 0.15,
                synthNotes: [
                    SynthNote(start: 0.00, duration: 0.08, freq: Pitch.c5, gain: 0.20, wave: .woodblock),
                    SynthNote(start: 0.075, duration: 0.09, freq: Pitch.e5, gain: 0.21, wave: .triangle),
                    SynthNote(start: 0.15, duration: 0.22, freq: Pitch.g5, gain: 0.23, wave: .bell),
                ]
            )

        case .achievementClaimSilver:
            return SoundCueSpec(
                resourceName: "achievement_claim_silver",
                category: .sfx,
                volume: 0.88,
                minInterval: 0.15,
                synthNotes: [
                    SynthNote(start: 0.00, duration: 0.08, freq: Pitch.d5, gain: 0.20, wave: .triangle),
                    SynthNote(start: 0.07, duration: 0.08, freq: Pitch.fs5, gain: 0.21, wave: .triangle),
                    SynthNote(start: 0.14, duration: 0.09, freq: Pitch.a5, gain: 0.22, wave: .bell),
                    SynthNote(start: 0.22, duration: 0.28, freq: Pitch.d6, gain: 0.23, wave: .bell),
                    SynthNote(start: 0.22, duration: 0.26, freq: Pitch.a5, gain: 0.11, wave: .triangle),
                ]
            )

        case .achievementClaimGold:
            return SoundCueSpec(
                resourceName: "achievement_claim_gold",
                category: .sfx,
                volume: 0.92,
                minInterval: 0.15,
                synthNotes: [
                    SynthNote(start: 0.00, duration: 0.08, freq: Pitch.c5, gain: 0.20, wave: .warmPulse),
                    SynthNote(start: 0.07, duration: 0.08, freq: Pitch.e5, gain: 0.21, wave: .warmPulse),
                    SynthNote(start: 0.14, duration: 0.09, freq: Pitch.g5, gain: 0.22, wave: .bell),
                    SynthNote(start: 0.22, duration: 0.10, freq: Pitch.b5, gain: 0.22, wave: .bell),
                    SynthNote(start: 0.30, duration: 0.36, freq: Pitch.c6, gain: 0.25, wave: .bell),
                    SynthNote(start: 0.30, duration: 0.34, freq: Pitch.g5, gain: 0.13, wave: .triangle),
                    SynthNote(start: 0.30, duration: 0.34, freq: Pitch.c5, gain: 0.10, wave: .triangle),
                ]
            )

        case .achievementClaimPrismatic:
            return SoundCueSpec(
                resourceName: "achievement_claim_prismatic",
                category: .sfx,
                volume: 0.95,
                minInterval: 0.15,
                synthNotes: [
                    SynthNote(start: 0.00, duration: 0.07, freq: Pitch.c5, gain: 0.19, wave: .bell),
                    SynthNote(start: 0.06, duration: 0.07, freq: Pitch.e5, gain: 0.20, wave: .bell),
                    SynthNote(start: 0.12, duration: 0.07, freq: Pitch.g5, gain: 0.21, wave: .bell),
                    SynthNote(start: 0.18, duration: 0.08, freq: Pitch.b5, gain: 0.21, wave: .bell),
                    SynthNote(start: 0.24, duration: 0.09, freq: Pitch.d6, gain: 0.22, wave: .bell),
                    SynthNote(start: 0.31, duration: 0.42, freq: Pitch.g6, gain: 0.24, wave: .bell),
                    SynthNote(start: 0.31, duration: 0.40, freq: Pitch.c6, gain: 0.14, wave: .triangle),
                    SynthNote(start: 0.31, duration: 0.40, freq: Pitch.g5, gain: 0.11, wave: .triangle),
                ]
            )

        // MARK: - Hide & Seek Mini-Game
        case .hideSeekStart:
            // 轻快三连木琴起跑提示音
            return SoundCueSpec(
                resourceName: "hide_seek_start",
                category: .sfx,
                volume: 0.80,
                minInterval: 0.25,
                synthNotes: [
                    SynthNote(start: 0.00, duration: 0.07, freq: Pitch.e5, gain: 0.18, wave: .woodblock),
                    SynthNote(start: 0.08, duration: 0.07, freq: Pitch.c5, gain: 0.18, wave: .woodblock),
                    SynthNote(start: 0.16, duration: 0.14, freq: Pitch.g5, gain: 0.21, wave: .triangle),
                ]
            )

        case .hideSeekWindowFlush:
            // 掀开窗口惊出宠物时的俏皮惊叹滑音
            return SoundCueSpec(
                resourceName: "hide_seek_window_flush",
                category: .sfx,
                volume: 0.80,
                minInterval: 0.18,
                synthNotes: [
                    SynthNote(start: 0.00, duration: 0.08, freq: Pitch.e5, freqEnd: Pitch.b5, gain: 0.19, wave: .triangle, attack: 0.004),
                    SynthNote(start: 0.07, duration: 0.07, freq: Pitch.b5, freqEnd: Pitch.d6, gain: 0.17, wave: .bell, attack: 0.003),
                ]
            )

        case .hideSeekCatch:
            // 抓到隐藏宠物时的清脆弹跳叮咚音
            return SoundCueSpec(
                resourceName: "hide_seek_catch",
                category: .sfx,
                volume: 0.85,
                minInterval: 0.08,
                synthNotes: [
                    SynthNote(start: 0.00, duration: 0.06, freq: Pitch.g5, freqEnd: Pitch.c6, gain: 0.20, wave: .triangle, attack: 0.003),
                    SynthNote(start: 0.055, duration: 0.13, freq: Pitch.c6, gain: 0.22, wave: .bell),
                ]
            )

        case .hideSeekMiss:
            // 点空草丛/掩体时的柔和木头轻咚（不刺耳）
            return SoundCueSpec(
                resourceName: "hide_seek_miss",
                category: .sfx,
                volume: 0.72,
                minInterval: 0.08,
                synthNotes: [
                    SynthNote(start: 0.00, duration: 0.09, freq: Pitch.b3, freqEnd: Pitch.f3, gain: 0.18, wave: .woodblock, attack: 0.004),
                ]
            )

        case .hideSeekWin:
            // 全清获胜庆祝旋律
            return SoundCueSpec(
                resourceName: "hide_seek_win",
                category: .sfx,
                volume: 0.90,
                minInterval: 0.30,
                synthNotes: [
                    SynthNote(start: 0.00, duration: 0.08, freq: Pitch.c5, gain: 0.20, wave: .warmPulse),
                    SynthNote(start: 0.08, duration: 0.08, freq: Pitch.e5, gain: 0.21, wave: .warmPulse),
                    SynthNote(start: 0.16, duration: 0.08, freq: Pitch.g5, gain: 0.22, wave: .warmPulse),
                    SynthNote(start: 0.24, duration: 0.32, freq: Pitch.c6, gain: 0.24, wave: .bell),
                    SynthNote(start: 0.24, duration: 0.30, freq: Pitch.g5, gain: 0.12, wave: .triangle),
                ]
            )

        case .hideSeekTimeout:
            // 倒计时结束未全清时的俏皮下行小叹气
            return SoundCueSpec(
                resourceName: "hide_seek_timeout",
                category: .sfx,
                volume: 0.78,
                minInterval: 0.30,
                synthNotes: [
                    SynthNote(start: 0.00, duration: 0.11, freq: Pitch.a4, gain: 0.18, wave: .triangle),
                    SynthNote(start: 0.10, duration: 0.11, freq: Pitch.g4, gain: 0.17, wave: .triangle),
                    SynthNote(start: 0.20, duration: 0.22, freq: Pitch.e4, gain: 0.16, wave: .triangle),
                ]
            )

        // MARK: - Pet Pinball Mini-Game
        case .pinballStart:
            return SoundCueSpec(
                resourceName: "pinball_start",
                category: .sfx,
                volume: 0.84,
                minInterval: 0.25,
                synthNotes: [
                    SynthNote(start: 0.00, duration: 0.06, freq: Pitch.c5, gain: 0.18, wave: .warmPulse),
                    SynthNote(start: 0.06, duration: 0.06, freq: Pitch.e5, gain: 0.19, wave: .warmPulse),
                    SynthNote(start: 0.12, duration: 0.07, freq: Pitch.g5, gain: 0.20, wave: .triangle),
                    SynthNote(start: 0.19, duration: 0.18, freq: Pitch.c6, freqEnd: Pitch.e6, gain: 0.22, wave: .bell, attack: 0.003),
                ]
            )

        case .pinballWaveIn:
            return SoundCueSpec(
                resourceName: "pinball_wave_in",
                category: .sfx,
                volume: 0.78,
                minInterval: 0.20,
                synthNotes: [
                    SynthNote(start: 0.00, duration: 0.07, freq: Pitch.g4, freqEnd: Pitch.d5, gain: 0.18, wave: .triangle, attack: 0.004),
                    SynthNote(start: 0.07, duration: 0.12, freq: Pitch.g5, gain: 0.20, wave: .bell),
                ]
            )

        case .pinballPaddleCatch:
            return SoundCueSpec(
                resourceName: "pinball_paddle_catch",
                category: .sfx,
                volume: 0.82,
                minInterval: 0.07,
                synthNotes: [
                    SynthNote(start: 0.00, duration: 0.08, freq: Pitch.c4, freqEnd: Pitch.e5, gain: 0.22, wave: .triangle, attack: 0.003),
                    SynthNote(start: 0.045, duration: 0.07, freq: Pitch.g5, gain: 0.16, wave: .bell),
                ]
            )

        case .pinballClutchSave:
            return SoundCueSpec(
                resourceName: "pinball_clutch_save",
                category: .sfx,
                volume: 0.90,
                minInterval: 0.12,
                synthNotes: [
                    SynthNote(start: 0.00, duration: 0.06, freq: Pitch.e5, freqEnd: Pitch.b5, gain: 0.21, wave: .warmPulse, attack: 0.003),
                    SynthNote(start: 0.05, duration: 0.07, freq: Pitch.b5, gain: 0.22, wave: .bell),
                    SynthNote(start: 0.11, duration: 0.16, freq: Pitch.e6, gain: 0.23, wave: .bell),
                ]
            )

        case .pinballPetBonk:
            return SoundCueSpec(
                resourceName: "pinball_pet_bonk",
                category: .sfx,
                volume: 0.82,
                minInterval: 0.08,
                synthNotes: [
                    SynthNote(start: 0.00, duration: 0.05, freq: Pitch.d5, freqEnd: Pitch.a4, gain: 0.20, wave: .woodblock, attack: 0.002),
                    SynthNote(start: 0.04, duration: 0.08, freq: Pitch.g5, freqEnd: Pitch.c6, gain: 0.18, wave: .triangle, attack: 0.002),
                ]
            )

        case .pinballCornerCrit:
            return SoundCueSpec(
                resourceName: "pinball_corner_crit",
                category: .sfx,
                volume: 0.88,
                minInterval: 0.10,
                synthNotes: [
                    SynthNote(start: 0.00, duration: 0.05, freq: Pitch.g5, gain: 0.20, wave: .warmPulse),
                    SynthNote(start: 0.045, duration: 0.06, freq: Pitch.b5, gain: 0.21, wave: .bell),
                    SynthNote(start: 0.095, duration: 0.14, freq: Pitch.d6, gain: 0.23, wave: .bell),
                ]
            )

        case .pinballStarBoost:
            return SoundCueSpec(
                resourceName: "pinball_star_boost",
                category: .sfx,
                volume: 0.88,
                minInterval: 0.10,
                synthNotes: [
                    SynthNote(start: 0.00, duration: 0.05, freq: Pitch.e5, freqEnd: Pitch.a5, gain: 0.20, wave: .bell, attack: 0.002),
                    SynthNote(start: 0.045, duration: 0.06, freq: Pitch.a5, freqEnd: Pitch.c6, gain: 0.21, wave: .bell, attack: 0.002),
                    SynthNote(start: 0.095, duration: 0.13, freq: Pitch.e6, gain: 0.22, wave: .bell),
                ]
            )

        case .pinballCloudSlow:
            return SoundCueSpec(
                resourceName: "pinball_cloud_slow",
                category: .sfx,
                volume: 0.74,
                minInterval: 0.12,
                synthNotes: [
                    SynthNote(start: 0.00, duration: 0.09, freq: Pitch.a5, freqEnd: Pitch.e5, gain: 0.16, wave: .triangle, attack: 0.008),
                    SynthNote(start: 0.075, duration: 0.14, freq: Pitch.e5, freqEnd: Pitch.c5, gain: 0.15, wave: .triangle, attack: 0.008),
                ]
            )

        case .pinballGameOver:
            return SoundCueSpec(
                resourceName: "pinball_game_over",
                category: .sfx,
                volume: 0.82,
                minInterval: 0.30,
                synthNotes: [
                    SynthNote(start: 0.00, duration: 0.10, freq: Pitch.e5, gain: 0.19, wave: .triangle),
                    SynthNote(start: 0.09, duration: 0.10, freq: Pitch.c5, gain: 0.18, wave: .triangle),
                    SynthNote(start: 0.18, duration: 0.12, freq: Pitch.a4, gain: 0.17, wave: .triangle),
                    SynthNote(start: 0.29, duration: 0.26, freq: Pitch.e4, freqEnd: Pitch.c4, gain: 0.17, wave: .triangle),
                ]
            )

        case .pinballBounce1:
            return Self.pinballBounceSpec(step: 1, freq: Pitch.c5)
        case .pinballBounce2:
            return Self.pinballBounceSpec(step: 2, freq: Pitch.d5)
        case .pinballBounce3:
            return Self.pinballBounceSpec(step: 3, freq: Pitch.e5)
        case .pinballBounce4:
            return Self.pinballBounceSpec(step: 4, freq: Pitch.g5)
        case .pinballBounce5:
            return Self.pinballBounceSpec(step: 5, freq: Pitch.a5)
        case .pinballBounce6:
            return Self.pinballBounceSpec(step: 6, freq: Pitch.c6)
        }
    }

    private static func pinballBounceSpec(step: Int, freq: Double) -> SoundCueSpec {
        SoundCueSpec(
            resourceName: "pinball_bounce_\(step)",
            category: .sfx,
            volume: 0.74,
            minInterval: 0.06,
            synthNotes: [
                SynthNote(start: 0.00, duration: 0.07, freq: freq, gain: 0.18, wave: .bell, attack: 0.002),
            ]
        )
    }
}
