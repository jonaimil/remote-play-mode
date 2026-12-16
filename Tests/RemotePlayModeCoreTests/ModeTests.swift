import Testing
@testable import RemotePlayModeCore

@Suite struct ModeTests {
    @Test func startsOffAndRestoresWhenRemotePlayNotRunning() {
        var m = Mode()
        #expect(m.handle(.appStarted(remotePlayRunning: false)) == .turnOff)
        #expect(!m.isOn)
    }

    @Test func startsOnIfRemotePlayAlreadyRunning() {
        var m = Mode()
        #expect(m.handle(.appStarted(remotePlayRunning: true)) == .turnOn)
        #expect(m.isOn)
    }

    @Test func autoFollowsRemotePlay() {
        var m = Mode()
        _ = m.handle(.appStarted(remotePlayRunning: false))
        #expect(m.handle(.remotePlayLaunched) == .turnOn)
        #expect(m.handle(.remotePlayQuit) == .turnOff)
        #expect(m.handle(.remotePlayQuit) == .none)
    }

    @Test func manualOffDuringSessionSticks() {
        var m = Mode()
        _ = m.handle(.appStarted(remotePlayRunning: true))
        #expect(m.handle(.userToggled) == .turnOff)
        #expect(!m.isOn)
        #expect(m.handle(.remotePlayQuit) == .none)
        #expect(m.handle(.remotePlayLaunched) == .turnOn) // next session turns it on again
    }

    @Test func manualToggleWithoutRemotePlay() {
        var m = Mode()
        _ = m.handle(.appStarted(remotePlayRunning: false))
        #expect(m.handle(.userToggled) == .turnOn)
        #expect(m.handle(.userToggled) == .turnOff)
    }

    @Test func autoDisabledIgnoresRemotePlay() {
        var m = Mode(autoEnabled: false)
        _ = m.handle(.appStarted(remotePlayRunning: true))
        #expect(!m.isOn)
        #expect(m.handle(.remotePlayLaunched) == .none)
        _ = m.handle(.userToggled)
        #expect(m.handle(.remotePlayQuit) == .none)
        #expect(m.isOn)
    }

    @Test func quitAlwaysRestores() {
        var m = Mode()
        _ = m.handle(.appStarted(remotePlayRunning: true))
        #expect(m.handle(.quitting) == .turnOff)
        var idle = Mode()
        #expect(idle.handle(.quitting) == .turnOff)
    }

    @Test func sudoersRuleIsNarrow() {
        #expect(AWDL.sudoersRule(user: "me") ==
            "me ALL=(root) NOPASSWD: /sbin/ifconfig awdl0 down, /sbin/ifconfig awdl0 up\n")
    }

    @Test func readsAwdlState() {
        #expect(AWDL.isUp() != nil)
    }
}
