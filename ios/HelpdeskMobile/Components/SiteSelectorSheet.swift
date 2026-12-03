import SwiftUI
@preconcurrency import Shared

struct SiteSelectorSheet: View {
    let activeSite: SiteProfile
    let otherSites: [SiteProfile]
    let onSiteSelected: (SiteProfile) -> Void
    let onAddSite: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.appColors) private var colors

    var body: some View {
        NavigationStack {
            List {
                Section("Current") {
                    SiteRow(site: activeSite, isSelected: true) { dismiss() }
                }
                if !otherSites.isEmpty {
                    Section("Other sites") {
                        ForEach(otherSites, id: \.id) { site in
                            SiteRow(site: site, isSelected: false) {
                                dismiss()
                                onSiteSelected(site)
                            }
                        }
                    }
                }
                Section {
                    Button {
                        dismiss()
                        onAddSite()
                    } label: {
                        Label("Add site", systemImage: "plus")
                    }
                }
            }
            .navigationTitle("Select site")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct SiteRow: View {
    let site: SiteProfile
    let isSelected: Bool
    let onTap: () -> Void
    @Environment(\.appColors) private var colors

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: Spacing.md) {
                InitialsAvatar(name: site.siteUrl, size: 40, isSelected: isSelected)
                VStack(alignment: .leading, spacing: 2) {
                    Text(site.siteUrl)
                        .foregroundStyle(colors.onSurface)
                        .lineLimit(1)
                    if let email = site.userEmail {
                        Text(email)
                            .font(.footnote)
                            .foregroundStyle(colors.onSurfaceVariant)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(colors.primary)
                        .accessibilityLabel("Selected")
                }
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
