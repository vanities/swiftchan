//
//  SettingsView.swift
//  swiftchan
//
//  Created on 11/7/21.
//

import SwiftUI

struct SettingsView: View {
    @AppStorage("chanTheme") private var theme = ChanTheme.system
    @AppStorage("compactPosts") private var compactPosts = false
    @AppStorage(SeasonalEffects.settingKey) private var seasonalEffects = SeasonalEffects.enabledByDefault
    @AppStorage("fullImageForThumbnails") var fullImageForThumbnails = true
    @AppStorage("showGifThumbnails") var showGifThumbnails = true
    @AppStorage("showGalleryPreview") var showGalleryPreview = false
    @AppStorage("autoRefreshEnabled") var autoRefreshEnabled = false
    @AppStorage("autoRefreshThreadTime") var autoRefreshThreadTime = 10
    @AppStorage("biometricsEnabled") var biometricsEnabled = false
    @AppStorage("showNSFWBoards") var showNSFWBoards = false
    @AppStorage("rememberThreadPositions") var rememberThreadPositions = true
    @AppStorage("hideTabOnBoards") var hideTabOnBoards = true

    @State private var showClearReadingConfirmation = false
    @State private var showCacheDeleteToast = false
    @State private var cacheResult: Result<Void, Error>?
    @State private var cacheSize: String = "Calculating..."

    var body: some View {
        NavigationStack {
            List {
                boardSection
                Section("Appearance") {
                    Picker("Theme", selection: $theme) { ForEach(ChanTheme.allCases) { Text($0.rawValue).tag($0) } }
                    Toggle("Compact Posts", isOn: $compactPosts)
                    Toggle(isOn: $seasonalEffects) {
                        Text("Seasonal Effects")
                        Text("Snow and Santa hats at Christmas, party hats on 4chan's birthday")
                    }
                    .accessibilityIdentifier("Seasonal Effects")
                    NavigationLink("Filters & Highlights") { PostFiltersView() }
                }
                Section {
                    NavigationLink {
                        HiddenPostsView()
                    } label: {
                        Label("Hidden Posts & Threads", systemImage: "eye.slash")
                    }
                    .accessibilityIdentifier("Manage Hidden Posts")
                    NavigationLink {
                        FavoritesBackupView()
                    } label: {
                        Label("Favorites Backup", systemImage: "square.and.arrow.up.on.square")
                    }
                    .accessibilityIdentifier("Manage Favorites Backup")
                }
                mediaSection
                threadSection
                biometricsSection
                cacheSection
                #if DEBUG
                debugSection
                #endif
                versionSection
            }
            .navigationTitle("Settings")
            #if DEBUG
            .navigationDestination(for: ThreadDestination.self) { destination in
                ThreadView(boardName: destination.board, postNumber: destination.id, postID: destination.postID)
            }
            #endif
            .toast(isPresented: $showCacheDeleteToast, dismissAfter: 1.5) {
                Toast(presentingToastResult: cacheResult)
            }
        }
    }

    var cacheSection: some View {
        Section(header: Text("Cache").font(.title)) {
            HStack {
                Text("Cache Size")
                Spacer()
                Text(cacheSize)
                    .foregroundColor(.secondary)
            }
            .onAppear {
                updateCacheSize()
            }

            Button(role: .destructive, action: {
                CacheManager.shared.deleteAll { result in
                    cacheResult = result
                    showCacheDeleteToast = true
                    updateCacheSize()
                }
            }) {
                Label("Delete Cache", systemImage: "trash").bold()
            }
        }
    }

    private func updateCacheSize() {
        let sizeInBytes = CacheManager.shared.getCurrentCacheSize()
        let sizeInMB = Double(sizeInBytes) / 1_048_576
        let maxSizeInMB = 1024.0 // 1 GB

        if sizeInMB < 1 {
            cacheSize = String(format: "%.2f MB / %.0f MB", sizeInMB, maxSizeInMB)
        } else {
            let sizeInGB = sizeInMB / 1024
            cacheSize = String(format: "%.2f GB / 1 GB", sizeInGB)
        }
    }

    var boardSection: some View {
        Section(header: Text("Board").font(.title)) {
            Toggle("Hide Tab Bar on Boards", isOn: $hideTabOnBoards)
            Toggle("Show NSFW Boards", isOn: $showNSFWBoards)
        }
    }

    var mediaSection: some View {
        Section(header: Text("Media").font(.title)) {
            Toggle("High Res Thumbnails", isOn: $fullImageForThumbnails)
            Toggle("Show Gifs Thumbnails", isOn: $showGifThumbnails)
            Toggle("Tap Gallery to Show Gallery Preview", isOn: $showGalleryPreview)
        }
    }

    var threadSection: some View {
        Section(header: Text("Thread").font(.title)) {
            Toggle("Remember Reading Progress", isOn: $rememberThreadPositions)
            Button("Clear Reading Progress", role: .destructive) { showClearReadingConfirmation = true }
                .confirmationDialog("Clear recent threads, saved positions, and unread progress?", isPresented: $showClearReadingConfirmation, titleVisibility: .visible) {
                    Button("Clear Reading Progress", role: .destructive) { ThreadReadingStore.shared.clear() }
                }
            Toggle("Auto Refresh Enabled", isOn: $autoRefreshEnabled)
            HStack {
                Text("Auto Refresh Time (seconds)")
                Spacer()
                TextField("Auto Refresh Time", value: $autoRefreshThreadTime, formatter: {
                    let formatter = NumberFormatter()
                    formatter.minimum = 5
                    formatter.maximum = 300
                    return formatter
                }())
                    .frame(width: 50)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                    .keyboardType(.decimalPad)
                    .toolbar {
                        ToolbarItemGroup(placement: .keyboard) {
                            Spacer()
                            Button("Done") {
                                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                            }
                        }
                    }
                    .onChange(of: autoRefreshThreadTime) { _, newValue in
                        // Ensure minimum of 5 seconds
                        if newValue < 5 {
                            autoRefreshThreadTime = 5
                        } else if newValue > 300 {
                            autoRefreshThreadTime = 300
                        }
                    }
            }
            if autoRefreshThreadTime < 10 {
                Text("Minimum recommended: 10 seconds")
                    .font(.caption)
                    .foregroundColor(.orange)
            }
        }
    }

    var biometricsSection: some View {
        Section(header: Text("Biometrics").font(.title)) {
            Toggle("Enabled", isOn: $biometricsEnabled)
        }
    }

    #if DEBUG
    var debugSection: some View {
        Section(header: Text("Debug").font(.title)) {
            // Test archived thread - will show "Tap to view on 4plebs" option
            NavigationLink(value: ThreadDestination(board: "pol", id: 521138219, postID: nil)) {
                Label("Test 4plebs Archive (dead thread)", systemImage: "archivebox")
            }
        }
    }
    #endif

    var versionSection: some View {
        Section {
            HStack {
                Spacer()
                Text("swiftchan \(appVersion) (\(buildNumber))")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                Spacer()
            }
        }
        .listRowBackground(Color.clear)
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown"
    }

    private var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "Unknown"
    }
}

#if DEBUG
#Preview {
    SettingsView()
}
#endif
