import SwiftUI

struct Sample: View {
    @State private var text = ""
    var body: some View {
        TextField("a", text: $text).keyboardType(.numberPad)
    }
}
