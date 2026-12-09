import UIKit

/// VIEW CONTROLLER LIFECYCLE.
/// Base class that logs every UIViewController lifecycle callback on ENTRY,
/// so the trace shows the exact order UIKit calls them.
///
///   init → loadView → viewDidLoad → viewWillAppear → viewIsAppearing
///   → viewWillLayoutSubviews → viewDidLayoutSubviews → viewDidAppear
///   → viewWillDisappear → viewDidDisappear → deinit
class LoggingViewController: UIViewController {

    private static var instanceCounters: [String: Int] = [:]
    let logName: String
    private let log = LifecycleLog.shared

    init(baseName: String) {
        let n = (Self.instanceCounters[baseName] ?? 0) + 1
        Self.instanceCounters[baseName] = n
        logName = n == 1 ? baseName : "\(baseName)#\(n)"
        super.init(nibName: nil, bundle: nil)
        log.log(.vc, logName, "init(nibName:bundle:)")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Not used") }

    deinit {
        LifecycleLog.shared.log(.vc, logName, "deinit", "controller freed from memory")
    }

    // MARK: Creating the view

    override func loadView() {
        log.log(.vc, logName, "loadView", "creates the root view")
        super.loadView()
    }

    override func viewDidLoad() {
        log.log(.vc, logName, "viewDidLoad", "called ONCE per controller")
        super.viewDidLoad()
    }

    // MARK: Appearing

    override func viewWillAppear(_ animated: Bool) {
        LifecycleLog.shared.resetCycle(for: logName)
        log.log(.vc, logName, "viewWillAppear(_:)", "animated=\(animated)")
        super.viewWillAppear(animated)
    }

    override func viewIsAppearing(_ animated: Bool) {
        log.log(.vc, logName, "viewIsAppearing(_:)", "view is in the hierarchy with final size")
        super.viewIsAppearing(animated)
    }

    override func viewWillLayoutSubviews() {
        log.logOnce(.vc, logName, "viewWillLayoutSubviews", "first layout pass of this appearance")
        super.viewWillLayoutSubviews()
    }

    override func viewDidLayoutSubviews() {
        log.logOnce(.vc, logName, "viewDidLayoutSubviews", "bounds=\(Int(view.bounds.width))x\(Int(view.bounds.height))")
        super.viewDidLayoutSubviews()
    }

    override func viewDidAppear(_ animated: Bool) {
        log.log(.vc, logName, "viewDidAppear(_:)", "animated=\(animated)")
        super.viewDidAppear(animated)
    }

    // MARK: Disappearing

    override func viewWillDisappear(_ animated: Bool) {
        log.log(.vc, logName, "viewWillDisappear(_:)", "animated=\(animated)")
        super.viewWillDisappear(animated)
    }

    override func viewDidDisappear(_ animated: Bool) {
        log.log(.vc, logName, "viewDidDisappear(_:)", "animated=\(animated)")
        super.viewDidDisappear(animated)
    }

    // MARK: Containment (navigation push / pop)

    override func willMove(toParent parent: UIViewController?) {
        log.log(.vc, logName, "willMove(toParent:)", parent == nil ? "parent=nil (being removed)" : "parent=\(type(of: parent!))")
        super.willMove(toParent: parent)
    }

    override func didMove(toParent parent: UIViewController?) {
        log.log(.vc, logName, "didMove(toParent:)", parent == nil ? "parent=nil (removed)" : "parent=\(type(of: parent!))")
        super.didMove(toParent: parent)
    }

    // MARK: Size / memory

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        log.log(.vc, logName, "viewWillTransition(to:with:)", "new size=\(Int(size.width))x\(Int(size.height))")
        LifecycleLog.shared.resetCycle(for: logName)   // log the re-layout after rotation
        super.viewWillTransition(to: size, with: coordinator)
    }

    override func didReceiveMemoryWarning() {
        log.log(.vc, logName, "didReceiveMemoryWarning")
        super.didReceiveMemoryWarning()
    }
}
