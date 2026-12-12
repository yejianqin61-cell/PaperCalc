import SwiftUI

struct Sample: View {
    let flag = true
    var body: some View {
        Text("a").foregroundStyle(flag ? Color.red : .thinMaterial)
    }
}
