import SwiftUI

@main
struct RunningPacerApp: App {
    @StateObject private var workout = WorkoutManager.shared
    @StateObject private var settings = AppSettings()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(workout)
                .environmentObject(settings)
                .task {
                    await workout.requestAuthorization()
                }
        }
    }
}
