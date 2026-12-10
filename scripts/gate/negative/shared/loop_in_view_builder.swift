import SwiftUI

struct Sample: View {
    var body: some View {
        VStack {
            for index in 0..<3 {
                Text("\(index)")
            }
        }
    }
}
