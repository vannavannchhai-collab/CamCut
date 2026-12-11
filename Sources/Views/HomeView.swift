import SwiftUI
import PhotosUI

struct HomeView: View {
    @State private var selectedVideoItem: PhotosPickerItem?
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var activeVideoClips: [VideoClipItem] = []
    @State private var activePhoto: UIImage?
    @State private var showVideoEditor = false
    @State private var showPhotoEditor = false
    @State private var isLoadingMedia = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.05, green: 0.05, blue: 0.07).ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {
                        headerBar
                        heroNewProjectCard
                        quickToolsGrid
                        unlockedFeaturesCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 32)
                }

                if isLoadingMedia {
                    Color.black.opacity(0.6).ignoresSafeArea()
                    ProgressView("Loading media...")
                        .padding(24)
                        .background(Color(white: 0.14))
                        .cornerRadius(16)
                }
            }
            .navigationDestination(isPresented: $showVideoEditor) {
                VideoEditorView(clips: activeVideoClips)
            }
            .navigationDestination(isPresented: $showPhotoEditor) {
                if let activePhoto {
                    PhotoEditorView(originalImage: activePhoto)
                }
            }
            .onChange(of: selectedVideoItem) { newItem in
                guard let newItem else { return }
                loadVideo(item: newItem)
            }
            .onChange(of: selectedPhotoItem) { newItem in
                guard let newItem else { return }
                loadPhoto(item: newItem)
            }
            .alert("Notice", isPresented: .constant(errorMessage != nil)) {
                Button("OK") { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private var headerBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("CamCut")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.white)
                Text("Video & Photo Studio")
                    .font(.caption)
                    .foregroundColor(.gray)
            }
            Spacer()
            Text("100% FREE • NO WATERMARK")
                .font(.system(size: 10, weight: .bold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    LinearGradient(
                        colors: [Color(red: 0.0, green: 0.85, blue: 0.78), Color(red: 0.25, green: 0.55, blue: 1.0)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .foregroundColor(.black)
                .clipShape(Capsule())
        }
        .padding(.top, 8)
    }

    private var heroNewProjectCard: some View {
        VStack(spacing: 14) {
            PhotosPicker(selection: $selectedVideoItem, matching: .videos) {
                HStack(spacing: 14) {
                    Image(systemName: "plus.square.fill")
                        .font(.system(size: 32))
                        .foregroundColor(.black)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("New Video Project")
                            .font(.headline)
                            .foregroundColor(.black)
                        Text("Multi-clip timeline, speed, filters, text & 4K export")
                            .font(.caption)
                            .foregroundColor(.black.opacity(0.75))
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundColor(.black.opacity(0.7))
                }
                .padding(18)
                .background(
                    LinearGradient(
                        colors: [Color(red: 0.0, green: 0.90, blue: 0.82), Color(red: 0.30, green: 0.65, blue: 1.0)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .cornerRadius(18)
            }

            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                HStack(spacing: 14) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 26))
                        .foregroundColor(.white)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Photo Editor")
                            .font(.headline)
                            .foregroundColor(.white)
                        Text("Retouch, color grade, studio filters & stickers")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundColor(.gray)
                }
                .padding(16)
                .background(Color(white: 0.12))
                .cornerRadius(16)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
            }
        }
    }

    private var quickToolsGrid: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Studio Tools")
                .font(.subheadline.bold())
                .foregroundColor(.white)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                toolTile(icon: "scissors", title: "Split & Trim", color: .cyan)
                toolTile(icon: "gauge.with.dots.needle.67percent", title: "Speed 0.25-4x", color: .mint)
                toolTile(icon: "camera.filters", title: "Pro Filters", color: .purple)
                toolTile(icon: "textformat", title: "Text & Font", color: .orange)
                toolTile(icon: "face.smiling", title: "Stickers", color: .pink)
                toolTile(icon: "aspectratio", title: "9:16 / 16:9", color: .blue)
            }
        }
    }

    private func toolTile(icon: String, title: String, color: Color) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(color)
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Color(white: 0.11))
        .cornerRadius(14)
    }

    private var unlockedFeaturesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("All Pro Tools Unlocked Free", systemImage: "checkmark.seal.fill")
                .font(.subheadline.bold())
                .foregroundColor(Color(red: 0.0, green: 0.90, blue: 0.82))

            Text("• No ads, no subscriptions, and zero export watermarks.\n• Export in 720p, 1080p, or 4K directly to your iPhone Photos.\n• Built natively with AVFoundation & CoreImage for fast rendering.")
                .font(.caption)
                .foregroundColor(.gray)
                .lineSpacing(4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(white: 0.10))
        .cornerRadius(16)
    }

    private func loadVideo(item: PhotosPickerItem) {
        isLoadingMedia = true
        Task {
            do {
                if let movie = try await item.loadTransferable(type: MovieTransferable.self) {
                    let asset = AVURLAsset(url: movie.url)
                    let duration = try await asset.load(.duration).seconds
                    let clip = VideoClipItem(
                        url: movie.url,
                        title: "Clip 1",
                        totalDuration: max(0.5, duration),
                        trimStart: 0,
                        trimEnd: max(0.5, duration)
                    )
                    await MainActor.run {
                        activeVideoClips = [clip]
                        isLoadingMedia = false
                        selectedVideoItem = nil
                        showVideoEditor = true
                    }
                } else {
                    await MainActor.run {
                        isLoadingMedia = false
                        selectedVideoItem = nil
                    }
                }
            } catch {
                await MainActor.run {
                    isLoadingMedia = false
                    selectedVideoItem = nil
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    private func loadPhoto(item: PhotosPickerItem) {
        isLoadingMedia = true
        Task {
            do {
                if let data = try await item.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    await MainActor.run {
                        activePhoto = img
                        isLoadingMedia = false
                        selectedPhotoItem = nil
                        showPhotoEditor = true
                    }
                } else {
                    await MainActor.run {
                        isLoadingMedia = false
                        selectedPhotoItem = nil
                    }
                }
            } catch {
                await MainActor.run {
                    isLoadingMedia = false
                    selectedPhotoItem = nil
                    errorMessage = error.localizedDescription
                }
            }
        }
    }
}
