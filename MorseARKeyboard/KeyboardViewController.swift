import SwiftUI
import UIKit

/// MORSE AR custom keyboard extension.
///
/// - Text is inserted only through `textDocumentProxy`; nothing typed is stored or sent.
/// - iOS replaces third-party keyboards with the system keyboard in secure (password)
///   fields and phone-pad fields automatically; no special handling is required.
/// - Full Access is requested only for haptics, Morse sound feedback and reading the
///   settings written by the app (App Group). Everything else works without it.
final class KeyboardViewController: UIInputViewController, KeyboardHost {

    private var model: KeyboardModel!
    private var hosting: UIHostingController<KeyboardRootView>?
    private var heightConstraint: NSLayoutConstraint?

    override func viewDidLoad() {
        super.viewDidLoad()
        let m = KeyboardModel(prefs: loadPreferences(), isPreview: false)
        model = m
        m.host = self
        m.applyFeedbackPrefs()

        let hc = UIHostingController(rootView: KeyboardRootView(model: m))
        hc.view.backgroundColor = .clear
        hc.view.translatesAutoresizingMaskIntoConstraints = false
        hc.safeAreaRegions = []
        addChild(hc)
        view.addSubview(hc.view)
        NSLayoutConstraint.activate([
            hc.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hc.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            hc.view.topAnchor.constraint(equalTo: view.topAnchor),
            hc.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        hc.didMove(toParent: self)
        hosting = hc
        updateMetrics()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        model.apply(prefs: loadPreferences(), resetMode: false)
        updateMetrics()
        model.textDidChange()
        model.feedback.prepare()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        updateMetrics()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateMetrics()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        model?.textDidChange()
    }

    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        model?.alternates = nil
    }

    private func updateMetrics() {
        guard let model else { return }
        let isPad = traitCollection.userInterfaceIdiom == .pad
        let compact = !isPad && traitCollection.verticalSizeClass == .compact
        if model.isPad != isPad { model.isPad = isPad }
        if model.compact != compact { model.compact = compact }
        let h = model.totalHeight
        if let c = heightConstraint {
            if c.constant != h { c.constant = h }
        } else {
            let c = view.heightAnchor.constraint(equalToConstant: h)
            c.priority = UILayoutPriority(999)
            c.isActive = true
            heightConstraint = c
        }
    }

    // MARK: Preferences

    private func loadPreferences() -> KeyboardPreferences {
        // With Full Access the App Group (written by the app) is readable.
        if hasFullAccess, let group = SharedSettings.groupDefaults,
           group.object(forKey: SharedSettings.Key.morseLanguage) != nil {
            return KeyboardPreferences.load(from: group)
        }
        return KeyboardPreferences.load(from: UserDefaults.standard)
    }

    func savePreferences(_ prefs: KeyboardPreferences) {
        prefs.save(to: UserDefaults.standard)
        if hasFullAccess {
            prefs.save(to: SharedSettings.groupDefaults)
        }
    }

    // MARK: KeyboardHost

    func insertText(_ text: String) {
        textDocumentProxy.insertText(text)
    }

    func deleteBackward(count: Int) {
        for _ in 0..<max(1, count) {
            textDocumentProxy.deleteBackward()
        }
    }

    func moveCursor(by offset: Int) {
        textDocumentProxy.adjustTextPosition(byCharacterOffset: offset)
    }

    var contextBeforeInput: String? {
        textDocumentProxy.documentContextBeforeInput
    }

    var returnKeyType: UIReturnKeyType {
        textDocumentProxy.returnKeyType ?? .default
    }

    var autocapitalization: UITextAutocapitalizationType {
        textDocumentProxy.autocapitalizationType ?? .sentences
    }

    var keyboardViewController: UIInputViewController? { self }
}
