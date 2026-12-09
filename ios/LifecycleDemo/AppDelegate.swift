import UIKit

/// APP LIFECYCLE (process level).
/// With scenes (iOS 13+), the AppDelegate handles process events (launch, terminate,
/// memory warnings, scene sessions). Foreground/background/active state moves to the
/// SceneDelegate. The four classic state callbacks below are implemented on purpose to
/// show that UIKit does NOT call them when a scene delegate exists. The app-wide
/// UIApplication notifications still fire and are logged too.
@main
final class AppDelegate: UIResponder, UIApplicationDelegate {

    private let log = LifecycleLog.shared

    override init() {
        super.init()
        log.log(.app, "AppDelegate", "init")
    }

    // MARK: Launch

    func application(_ application: UIApplication,
                     willFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        log.log(.app, "AppDelegate", "application(_:willFinishLaunchingWithOptions:)",
                "state=\(application.applicationState.name)")
        return true
    }

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        log.log(.app, "AppDelegate", "application(_:didFinishLaunchingWithOptions:)",
                "state=\(application.applicationState.name)")
        // JOB: one-time, app-wide setup belongs here (analytics, crash reporting, DI, defaults)
        observeApplicationNotifications()
        AppData.shared.launchCount += 1
        log.log(.job, "AppDelegate", "One-time app setup",
                "register notification observers, count launch #\(AppData.shared.launchCount)")
        return true
    }

    // MARK: Scene sessions

    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        log.log(.app, "AppDelegate", "application(_:configurationForConnecting:options:)",
                "role=\(connectingSceneSession.role.rawValue)")
        return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }

    func application(_ application: UIApplication, didDiscardSceneSessions sceneSessions: Set<UISceneSession>) {
        log.log(.app, "AppDelegate", "application(_:didDiscardSceneSessions:)", "count=\(sceneSessions.count)")
    }

    // MARK: Process events

    func applicationDidReceiveMemoryWarning(_ application: UIApplication) {
        log.log(.app, "AppDelegate", "applicationDidReceiveMemoryWarning(_:)")
    }

    func applicationWillTerminate(_ application: UIApplication) {
        log.log(.app, "AppDelegate", "applicationWillTerminate(_:)")
    }

    // MARK: Classic state callbacks: NOT called when the app uses a SceneDelegate

    func applicationDidBecomeActive(_ application: UIApplication) {
        log.log(.app, "AppDelegate", "applicationDidBecomeActive(_:)", "UNEXPECTED with scenes")
    }
    func applicationWillResignActive(_ application: UIApplication) {
        log.log(.app, "AppDelegate", "applicationWillResignActive(_:)", "UNEXPECTED with scenes")
    }
    func applicationDidEnterBackground(_ application: UIApplication) {
        log.log(.app, "AppDelegate", "applicationDidEnterBackground(_:)", "UNEXPECTED with scenes")
    }
    func applicationWillEnterForeground(_ application: UIApplication) {
        log.log(.app, "AppDelegate", "applicationWillEnterForeground(_:)", "UNEXPECTED with scenes")
    }

    // MARK: App-wide notifications (still posted with scenes)

    private func observeApplicationNotifications() {
        let names: [(Notification.Name, String)] = [
            (UIApplication.didBecomeActiveNotification, "didBecomeActiveNotification"),
            (UIApplication.willResignActiveNotification, "willResignActiveNotification"),
            (UIApplication.didEnterBackgroundNotification, "didEnterBackgroundNotification"),
            (UIApplication.willEnterForegroundNotification, "willEnterForegroundNotification"),
            (UIApplication.willTerminateNotification, "willTerminateNotification"),
            (UIApplication.didReceiveMemoryWarningNotification, "didReceiveMemoryWarningNotification")
        ]
        for (name, label) in names {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.log.log(.app, "UIApplication", label,
                              "state=\(UIApplication.shared.applicationState.name)")
            }
        }
    }
}
