import MacToolsCore
import Observation

@MainActor
final class PreferencesWatcher {
    private let read: @MainActor () -> EditorPreferences
    private let save: @MainActor (EditorPreferences) -> Void
    private var last = EditorPreferences.defaults
    private var stopped = false

    init(read: @escaping @MainActor () -> EditorPreferences, save: @escaping @MainActor (EditorPreferences) -> Void) {
        self.read = read
        self.save = save
        last = arm()
    }

    func stop() {
        stopped = true
    }

    private func arm() -> EditorPreferences {
        withObservationTracking {
            read()
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.changed()
            }
        }
    }

    private func changed() {
        guard !stopped else { return }
        let current = arm()
        guard current != last else { return }
        last = current
        save(current)
    }
}
