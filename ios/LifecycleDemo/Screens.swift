import UIKit

// MARK: - Screen A: root screen with the live lifecycle log

final class ScreenAViewController: LoggingViewController, UITableViewDataSource {

    private let table = UITableView(frame: .zero, style: .plain)

    init() { super.init(baseName: "ScreenA") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Lifecycle Log"
        view.backgroundColor = .systemBackground

        let buttons = UIStackView(arrangedSubviews: [
            makeButton("Push Screen B", #selector(pushB)),
            makeButton("Present Sheet", #selector(presentSheet)),
            makeButton("Present Full Screen", #selector(presentFullScreen)),
            makeButton("Clear", #selector(clearLog))
        ])
        buttons.axis = .vertical
        buttons.spacing = 8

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
    }

    private func makeButton(_ title: String, _ action: Selector) -> UIButton {
        var config = UIButton.Configuration.filled()
        config.title = title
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
        content.text = "\(e.seq). [\(e.layer.rawValue)] \(e.source)"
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
        }
    }
}

// MARK: - Screen B: pushed screen that contains a custom UIView

final class ScreenBViewController: LoggingViewController {

    init() { super.init(baseName: "ScreenB") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Screen B"
        view.backgroundColor = .secondarySystemBackground

        let info = UILabel()
        info.text = "Pushed with UINavigationController.\nTap Back to pop it: watch the VC and VIEW teardown in the log."
        info.numberOfLines = 0
        info.textAlignment = .center

        let box = LifecycleView(frame: .zero)
        box.translatesAutoresizingMaskIntoConstraints = false
        info.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(info)
        view.addSubview(box)    // triggers willMove(toSuperview:) / didMoveToSuperview
        NSLayoutConstraint.activate([
            info.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
            info.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            info.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            box.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            box.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            box.widthAnchor.constraint(equalToConstant: 220),
            box.heightAnchor.constraint(equalToConstant: 140)
        ])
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
