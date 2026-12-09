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
        contentMode = .redraw
        clipsToBounds = true   // needed so the corner radius also clips what draw(_:) paints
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
        // JOB: start work that needs the view to be on screen; stop it when it leaves.
        if window != nil {
            let pulse = CABasicAnimation(keyPath: "opacity")
            pulse.fromValue = 1.0
            pulse.toValue = 0.6
            pulse.duration = 0.8
            pulse.autoreverses = true
            pulse.repeatCount = .infinity
            layer.add(pulse, forKey: "pulse")
            log.log(.job, name, "Start pulse animation", "view is now in a window")
        } else {
            layer.removeAnimation(forKey: "pulse")
            log.log(.job, name, "Stop pulse animation", "view left the window")
        }
    }

    override func layoutSubviews() {
        log.logOnce(.view, name, "layoutSubviews", "bounds=\(Int(bounds.width))x\(Int(bounds.height))")
        super.layoutSubviews()
        // JOB: size-dependent geometry, because the final size is known only here.
        layer.cornerRadius = bounds.height * 0.2
        log.logOnce(.job, name, "Size-based geometry", "cornerRadius = 20% of height = \(Int(bounds.height * 0.2))")
    }

    override func draw(_ rect: CGRect) {
        log.logOnce(.view, name, "draw(_:)", "rect=\(Int(rect.width))x\(Int(rect.height))")
        log.logOnce(.job, name, "Custom drawing", "draw the title text with Core Graphics")
        let text = "LifecycleView" as NSString
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.boldSystemFont(ofSize: 20), .foregroundColor: UIColor.white
        ]
        let size = text.size(withAttributes: attrs)
        text.draw(at: CGPoint(x: (rect.width - size.width) / 2, y: (rect.height - size.height) / 2),
                  withAttributes: attrs)
    }
}
