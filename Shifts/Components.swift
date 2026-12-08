import SwiftUI

#if os(iOS)
import UIKit
#endif

#if os(iOS)
struct NoteEditor: UIViewRepresentable {
    @Binding var text: String
    @Binding var height: CGFloat
    var minHeight: CGFloat = 86
    var maxHeight: CGFloat = 240
    var onFocusChanged: (Bool) -> Void = { _ in }

    func makeUIView(context: Context) -> LayoutTextView {
        let view = LayoutTextView()
        view.font = UIFont.preferredFont(forTextStyle: .subheadline)
        view.textColor = .label
        view.backgroundColor = .clear
        view.isScrollEnabled = false
        view.keyboardDismissMode = .none
        view.clipsToBounds = true
        view.textContainer.widthTracksTextView = true
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        view.textContainerInset = UIEdgeInsets(top: 6, left: 0, bottom: 6, right: 0)
        view.textContainer.lineFragmentPadding = 0
        view.delegate = context.coordinator
        view.onLayout = { [weak view, weak coordinator = context.coordinator] in
            guard let view, let coordinator else { return }
            coordinator.recalculateHeight(view, force: false)
        }
        return view
    }

    func updateUIView(_ uiView: LayoutTextView, context: Context) {
        context.coordinator.parent = self

        var textChanged = false
        if uiView.text != text {
            let selected = uiView.selectedRange
            uiView.text = text
            let length = (text as NSString).length
            uiView.selectedRange = selected.location <= length
                ? selected
                : NSRange(location: length, length: 0)
            uiView.contentOffset = .zero
            textChanged = true
        }

        context.coordinator.recalculateHeight(uiView, force: textChanged)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: LayoutTextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0 else { return nil }
        let fitting = uiView.sizeThatFits(
            CGSize(width: width, height: .greatestFiniteMagnitude)
        ).height
        let height = min(max(fitting, minHeight), maxHeight)
        return CGSize(width: width, height: height)
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: NoteEditor
        private var lastHeight: CGFloat = 0
        private var lastWidth: CGFloat = 0

        init(_ parent: NoteEditor) {
            self.parent = parent
        }

        func textViewDidChange(_ textView: UITextView) {
            parent.text = textView.text
            recalculateHeight(textView, force: true)
        }

        func textViewDidBeginEditing(_ textView: UITextView) {
            parent.onFocusChanged(true)
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            parent.onFocusChanged(false)
        }

        func recalculateHeight(_ textView: UITextView, force: Bool) {
            let width = textView.bounds.width
            guard width > 0 else { return }

            let widthChanged = abs(width - lastWidth) > 0.5
            if !force && !widthChanged && lastHeight > 0 { return }
            lastWidth = width

            let fitting = textView.sizeThatFits(
                CGSize(width: width, height: .greatestFiniteMagnitude)
            ).height
            let clamped = min(max(fitting, parent.minHeight), parent.maxHeight)
            let scrollable = fitting > parent.maxHeight + 0.5

            if textView.isScrollEnabled != scrollable {
                textView.isScrollEnabled = scrollable
            }

            if !textView.isFirstResponder && textView.contentOffset != .zero {
                textView.contentOffset = .zero
            }

            if abs(clamped - lastHeight) > 0.5 {
                lastHeight = clamped
                DispatchQueue.main.async {
                    self.parent.height = clamped
                }
            }
        }
    }
}

final class LayoutTextView: UITextView {
    var onLayout: (() -> Void)?

    override func layoutSubviews() {
        super.layoutSubviews()
        onLayout?()
    }
}

struct NumericField: UIViewRepresentable {    @Binding var text: String
    var placeholder: String = "0"

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.keyboardType = .decimalPad
        field.font = UIFont.preferredFont(forTextStyle: .body)
        field.textColor = .label
        field.tintColor = .systemBlue
        field.placeholder = placeholder
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Coordinator.editingChanged(_:)), for: .editingChanged)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        context.coordinator.parent = self
        if uiView.text != text {
            uiView.text = text
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: NumericField

        init(_ parent: NumericField) {
            self.parent = parent
        }

        @objc func editingChanged(_ field: UITextField) {
            parent.text = field.text ?? ""
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            DispatchQueue.main.async {
                textField.selectAll(nil)
            }
        }
    }
}
#endif
