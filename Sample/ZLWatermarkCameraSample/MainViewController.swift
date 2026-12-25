import SwiftUI
import UIKit

/// 竖屏容器，内部托管示例根界面。
final class MainViewController: UIViewController {
    /// 嵌入 SwiftUI 示例。
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        let host = UIHostingController(rootView: SampleRootView())
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        host.view.backgroundColor = .black
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        host.didMove(toParent: self)
    }

    /// 只允许竖屏。
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }

    /// 呈现时使用竖屏。
    override var preferredInterfaceOrientationForPresentation: UIInterfaceOrientation { .portrait }
}
