import UIKit

/// SCENE LIFECYCLE (one window of the app's UI).
/// States: Unattached → Foreground Inactive → Foreground Active ⇄ Foreground Inactive
///         → Background → Suspended / Unattached.
final class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?
    private let log = LifecycleLog.shared

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        log.log(.scene, "SceneDelegate", "scene(_:willConnectTo:options:)",
                "activationState=\(scene.activationState.name)")
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = UINavigationController(rootViewController: ScreenAViewController())
        self.window = window
        log.log(.job, "SceneDelegate", "Create the window and root screen",
                "UIWindow + UINavigationController(ScreenA)")
        window.makeKeyAndVisible()   // triggers ScreenA's loadView / viewDidLoad / viewWillAppear
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
        log.log(.scene, "SceneDelegate", "sceneWillEnterForeground(_:)", "activationState=\(scene.activationState.name)")
        log.log(.job, "SceneDelegate", "Refresh data that may be stale",
                "e.g. re-check login, reload feed (launch #\(AppData.shared.launchCount))")
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        log.log(.scene, "SceneDelegate", "sceneDidBecomeActive(_:)", "activationState=\(scene.activationState.name)")
        AppData.shared.activeSince = Date()
        log.log(.job, "SceneDelegate", "Resume app-wide work", "session clock started; restart paused tasks")
    }

    func sceneWillResignActive(_ scene: UIScene) {
        log.log(.scene, "SceneDelegate", "sceneWillResignActive(_:)", "activationState=\(scene.activationState.name)")
        let seconds = AppData.shared.activeSince.map { Int(Date().timeIntervalSince($0)) } ?? 0
        log.log(.job, "SceneDelegate", "Pause app-wide work", "session clock stopped after \(seconds)s; pause games/media")
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        log.log(.scene, "SceneDelegate", "sceneDidEnterBackground(_:)", "activationState=\(scene.activationState.name)")
        // JOB: last guaranteed moment to persist data. The app may be killed without further callbacks.
        let data = AppData.shared
        UserDefaults.standard.set(data.draft, forKey: "draft")
        log.log(.job, "SceneDelegate", "Save user data (app may be killed next)",
                "draft=\"\(data.draft)\", screenBVisits=\(data.screenBVisits)")
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        log.log(.scene, "SceneDelegate", "sceneDidDisconnect(_:)")
    }

    func windowScene(_ windowScene: UIWindowScene,
                     didUpdate previousCoordinateSpace: UICoordinateSpace,
                     interfaceOrientation previousInterfaceOrientation: UIInterfaceOrientation,
                     traitCollection previousTraitCollection: UITraitCollection) {
        log.log(.scene, "SceneDelegate", "windowScene(_:didUpdate:interfaceOrientation:traitCollection:)",
                "orientation \(previousInterfaceOrientation.name) → \(windowScene.interfaceOrientation.name)")
    }
}

extension UIScene.ActivationState {
    var name: String {
        switch self {
        case .unattached: return "unattached"
        case .foregroundActive: return "foregroundActive"
        case .foregroundInactive: return "foregroundInactive"
        case .background: return "background"
        @unknown default: return "unknown"
        }
    }
}

extension UIInterfaceOrientation {
    var name: String {
        switch self {
        case .portrait: return "portrait"
        case .portraitUpsideDown: return "portraitUpsideDown"
        case .landscapeLeft: return "landscapeLeft"
        case .landscapeRight: return "landscapeRight"
        default: return "unknown"
        }
    }
}
