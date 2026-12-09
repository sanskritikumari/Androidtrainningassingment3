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
        window.makeKeyAndVisible()   // triggers ScreenA's loadView / viewDidLoad / viewWillAppear
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
        log.log(.scene, "SceneDelegate", "sceneWillEnterForeground(_:)", "activationState=\(scene.activationState.name)")
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        log.log(.scene, "SceneDelegate", "sceneDidBecomeActive(_:)", "activationState=\(scene.activationState.name)")
    }

    func sceneWillResignActive(_ scene: UIScene) {
        log.log(.scene, "SceneDelegate", "sceneWillResignActive(_:)", "activationState=\(scene.activationState.name)")
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        log.log(.scene, "SceneDelegate", "sceneDidEnterBackground(_:)", "activationState=\(scene.activationState.name)")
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
