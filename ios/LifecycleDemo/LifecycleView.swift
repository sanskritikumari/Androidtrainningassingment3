import UIKit

/// VIEW LIFECYCLE (UIView).
///   init(frame:) → willMove(toSuperview:) → didMoveToSuperview
///   → willMove(toWindow:) → didMoveToWindow → layoutSubviews → draw(_:)
///   … and the reverse (window = nil, superview = nil) → deinit
final class LifecycleView: UIView {

    private let name = "LifecycleView"
    private let log = LifecycleLog.shared

    override init(frame: CGRect) {
        super.init(frame: frame)
        log.log(.view, name, "init(frame:)")
        backgroundColor = .systemTeal
        layer.cornerRadius = 16
        contentMode = .redraw
        isAccessibilityElement = true
        accessibilityLabel = "LifecycleView"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Not used") }

    deinit {
        LifecycleLog.shared.log(.view, "LifecycleView", "deinit")
    }

    override func willMove(toSuperview newSuperview: UIView?) {
        log.log(.view, name, "willMove(toSuperview:)", newSuperview == nil ? "nil (being removed)" : "\(type(of: newSuperview!))")
        super.willMove(toSuperview: newSuperview)
    }

    override func didMoveToSuperview() {
        log.log(.view, name, "didMoveToSuperview", superview == nil ? "removed" : "added")
        super.didMoveToSuperview()
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        if newWindow != nil { log.resetCycle(for: name) }
        log.log(.view, name, "willMove(toWindow:)", newWindow == nil ? "nil (leaving the screen)" : "UIWindow (going on screen)")
        super.willMove(toWindow: newWindow)
    }

    override func didMoveToWindow() {
        log.log(.view, name, "didMoveToWindow", window == nil ? "off screen" : "on screen")
        super.didMoveToWindow()
    }

    override func layoutSubviews() {
        log.logOnce(.view, name, "layoutSubviews", "bounds=\(Int(bounds.width))x\(Int(bounds.height))")
        super.layoutSubviews()
    }

    override func draw(_ rect: CGRect) {
        log.logOnce(.view, name, "draw(_:)", "rect=\(Int(rect.width))x\(Int(rect.height))")
        let text = "LifecycleView" as NSString
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.boldSystemFont(ofSize: 20), .foregroundColor: UIColor.white
        ]
        let size = text.size(withAttributes: attrs)
        text.draw(at: CGPoint(x: (rect.width - size.width) / 2, y: (rect.height - size.height) / 2),
                  withAttributes: attrs)
    }
}
