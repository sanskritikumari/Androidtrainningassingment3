import UIKit

// MARK: - Screen A: root screen with the live lifecycle log

final class ScreenAViewController: LoggingViewController, UITableViewDataSource {

    private let table = UITableView(frame: .zero, style: .plain)
    private let buttons = UIStackView()
    private let jobLog = LifecycleLog.shared

    init() { super.init(baseName: "ScreenA") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Lifecycle Log"
        view.backgroundColor = .systemBackground

        // JOB (viewDidLoad): build the UI ONCE: views, constraints, observers.
        for (title, action) in [("Push Screen B", #selector(pushB)),
                                ("Present Sheet", #selector(presentSheet)),
                                ("Present Full Screen", #selector(presentFullScreen)),
                                ("Clear", #selector(clearLog))] {
            buttons.addArrangedSubview(makeButton(title, action))
        }
        buttons.axis = .vertical
        buttons.spacing = 8
        buttons.distribution = .fillEqually

        table.dataSource = self
        table.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        table.rowHeight = 44

        let stack = UIStackView(arrangedSubviews: [buttons, table])
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            stack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        NotificationCenter.default.addObserver(self, selector: #selector(refresh),
                                               name: LifecycleLog.didChange, object: nil)
        jobLog.log(.job, logName, "Build UI once", "4 buttons, table, log observer (viewDidLoad never runs again)")
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // JOB (viewWillAppear): refresh what is shown EVERY time the screen comes back.
        table.reloadData()
        jobLog.log(.job, logName, "Refresh visible data", "reload table (\(LifecycleLog.shared.entries.count) rows)")
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        // JOB (viewWillTransition): adapt the layout to the new size, alongside the rotation animation.
        let landscape = size.width > size.height
        coordinator.animate(alongsideTransition: { _ in
            self.buttons.axis = landscape ? .horizontal : .vertical
        })
        jobLog.log(.job, logName, "Adapt layout to new size",
                   "buttons stack → \(landscape ? "horizontal (landscape)" : "vertical (portrait)")")
    }

    private func makeButton(_ title: String, _ action: Selector) -> UIButton {
        var config = UIButton.Configuration.filled()
        config.title = title
        config.titleLineBreakMode = .byTruncatingTail
        let button = UIButton(configuration: config)
        button.addTarget(self, action: action, for: .touchUpInside)
        return button
    }

    @objc private func pushB() {
        navigationController?.pushViewController(ScreenBViewController(), animated: true)
    }

    @objc private func presentSheet() { present(ModalViewController(style: .pageSheet), animated: true) }
    @objc private func presentFullScreen() { present(ModalViewController(style: .fullScreen), animated: true) }
    @objc private func clearLog() { LifecycleLog.shared.clearScreen() }

    @objc private func refresh() {
        table.reloadData()
        let rows = table.numberOfRows(inSection: 0)
        if rows > 0 { table.scrollToRow(at: IndexPath(row: rows - 1, section: 0), at: .bottom, animated: false) }
    }

    // MARK: UITableViewDataSource

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        LifecycleLog.shared.entries.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        let e = LifecycleLog.shared.entries[indexPath.row]
        var content = UIListContentConfiguration.subtitleCell()
        content.text = e.layer == .job ? "\(e.seq).   ↳ JOB in \(e.source)" : "\(e.seq). [\(e.layer.rawValue)] \(e.source)"
        content.secondaryText = e.detail.isEmpty ? e.event : "\(e.event): \(e.detail)"
        content.textProperties.font = .preferredFont(forTextStyle: .caption1)
        content.textProperties.color = e.layer.color
        content.secondaryTextProperties.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        cell.contentConfiguration = content
        return cell
    }
}

private extension Layer {
    var color: UIColor {
        switch self {
        case .app: return .systemRed
        case .scene: return .systemOrange
        case .vc: return .systemBlue
        case .view: return .systemGreen
        case .job: return .systemPurple
        }
    }
}

// MARK: - Screen B: each lifecycle method does its real job

/// viewDidLoad        → build UI once + RESTORE the saved draft
/// viewWillAppear     → REFRESH data every visit (visit counter)
/// viewDidLayoutSubviews → SIZE-BASED layout (pill-shaped stopwatch)
/// viewDidAppear      → START the stopwatch timer (only while really on screen)
/// viewWillDisappear  → STOP the timer + SAVE the draft
/// viewDidDisappear   → RELEASE resources
/// deinit             → FINAL cleanup
final class ScreenBViewController: LoggingViewController, UITextFieldDelegate {

    private let visitLabel = UILabel()
    private let stopwatchLabel = UILabel()
    private let draftField = UITextField()
    private let box = LifecycleView(frame: .zero)
    private let content = UIStackView()
    private var timer: Timer?
    private var seconds = 0
    private let jobLog = LifecycleLog.shared

    init() { super.init(baseName: "ScreenB") }

    deinit {
        timer?.invalidate()
        LifecycleLog.shared.log(.job, logName, "Final cleanup", "deinit: timer invalidated, nothing left retained")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Screen B"
        view.backgroundColor = .secondarySystemBackground

        visitLabel.textAlignment = .center
        visitLabel.accessibilityIdentifier = "visitLabel"
        stopwatchLabel.textAlignment = .center
        stopwatchLabel.font = .monospacedDigitSystemFont(ofSize: 22, weight: .semibold)
        stopwatchLabel.backgroundColor = .systemPurple
        stopwatchLabel.textColor = .white
        stopwatchLabel.clipsToBounds = true
        stopwatchLabel.text = "00:00"
        draftField.borderStyle = .roundedRect
        draftField.placeholder = "Type a draft: saved in viewWillDisappear"
        draftField.accessibilityIdentifier = "draftField"
        draftField.returnKeyType = .done
        draftField.delegate = self

        let stack = content
        [visitLabel, stopwatchLabel, draftField, box].forEach(stack.addArrangedSubview)
        stack.axis = .vertical
        stack.spacing = 16
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)     // LifecycleView joins its superview here, not yet a window
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
            stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            stopwatchLabel.widthAnchor.constraint(equalToConstant: 140),
            stopwatchLabel.heightAnchor.constraint(equalToConstant: 44),
            draftField.widthAnchor.constraint(equalTo: stack.widthAnchor),
            box.widthAnchor.constraint(equalToConstant: 220),
            box.heightAnchor.constraint(equalToConstant: 120)
        ])

        // JOB: restore saved data once, when the view is created.
        draftField.text = AppData.shared.draft
        jobLog.log(.job, logName, "Build UI once + restore draft",
                   "draft restored = \"\(AppData.shared.draft)\"")
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        AppData.shared.screenBVisits += 1
        visitLabel.text = "Visit #\(AppData.shared.screenBVisits) (refreshed in viewWillAppear)"
        jobLog.log(.job, logName, "Refresh data on every appearance", "visit #\(AppData.shared.screenBVisits)")
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // viewDidLayoutSubviews guarantees frames for the ROOT view's direct subviews only.
        // The label lives inside a stack view, which lays out its own children in ITS
        // layoutSubviews (later). Lay the container out first, then read the size.
        content.layoutIfNeeded()
        stopwatchLabel.layer.cornerRadius = stopwatchLabel.bounds.height / 2
        jobLog.logOnce(.job, logName, "Size-based layout",
                       "stopwatch corner radius = height/2 = \(Int(stopwatchLabel.bounds.height / 2))")
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.seconds += 1
            self.stopwatchLabel.text = String(format: "%02d:%02d", self.seconds / 60, self.seconds % 60)
        }
        jobLog.log(.job, logName, "Start stopwatch timer", "only now is the screen fully visible")
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        timer?.invalidate()
        timer = nil
        AppData.shared.draft = draftField.text ?? ""
        jobLog.log(.job, logName, "Stop timer + save draft",
                   "stopped at \(seconds)s, draft saved = \"\(AppData.shared.draft)\"")
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        view.endEditing(true)
        jobLog.log(.job, logName, "Release resources", "keyboard dismissed; would stop camera/location here")
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }
}

// MARK: - Modal screen: page sheet vs full screen

final class ModalViewController: LoggingViewController {

    init(style: UIModalPresentationStyle) {
        super.init(baseName: style == .fullScreen ? "Modal(fullScreen)" : "Modal(sheet)")
        modalPresentationStyle = style
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = modalPresentationStyle == .fullScreen ? .systemIndigo : .systemYellow

        let label = UILabel()
        label.text = modalPresentationStyle == .fullScreen
            ? "Full-screen modal:\nScreenA DISAPPEARS (viewWillDisappear is called)"
            : "Page sheet:\nScreenA stays visible behind (no viewWillDisappear)"
        label.numberOfLines = 0
        label.textAlignment = .center
        label.textColor = modalPresentationStyle == .fullScreen ? .white : .black

        var config = UIButton.Configuration.filled()
        config.title = "Close"
        let close = UIButton(configuration: config)
        close.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [label, close])
        stack.axis = .vertical
        stack.spacing = 24
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor)
        ])
    }

    @objc private func closeTapped() { dismiss(animated: true) }
}
