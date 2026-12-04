import SwiftUI
import Shared

// AsyncImage cannot send the site's token, and a private file answers 403 without it.
struct SiteImage<Placeholder: View>: View {
    let url: String
    @ViewBuilder let placeholder: Placeholder
    @State private var image: UIImage?

    var body: some View {
        if let image {
            Image(uiImage: image).resizable().scaledToFit()
        } else {
            placeholder.task(id: url) { image = await load() }
        }
    }

    private func load() async -> UIImage? {
        guard let location = URL(string: url) else { return nil }
        var request = URLRequest(url: location)
        if let authorization = Repositories.shared.imageAuthorization(url: url) {
            request.setValue(authorization, forHTTPHeaderField: "Authorization")
        }
        guard let (data, _) = try? await URLSession.shared.data(for: request) else { return nil }
        return UIImage(data: data)
    }
}
