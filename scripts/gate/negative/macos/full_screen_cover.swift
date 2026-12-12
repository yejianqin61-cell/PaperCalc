import SwiftUI

struct Sample: View {
    @State private var shown = false
    var body: some View {
        Text("a").fullScreenCover(isPresented: $shown) { Text("b") }
    }
}
