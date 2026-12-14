//
//  ThemeMediaImporter.swift
//  TisaDynamicIsland
//
//  Brings a picture, a video or a Live Photo into a picture theme, from files or from the
//  Photos library. Videos and Live Photo clips are prepared first (ThemeVideoTranscoder),
//  which takes a few seconds, so the work runs in the background while Settings shows it.
//  The theme only changes once everything is in place; a failure leaves it as it was.
//

import AppKit
import Photos
import ImageIO
import UniformTypeIdentifiers

@MainActor
final class ThemeMediaImporter: ObservableObject {
    static let shared = ThemeMediaImporter()

    /// The theme whose picture is being prepared, if any. One at a time.
    @Published private(set) var busyTheme: NotchTheme?

    private enum Source {
        case still(URL)
        case video(URL)
        case livePhoto(still: URL, clip: URL)
    }

    private enum Failure: LocalizedError {
        case invalidPicture
        case unsupportedSelection
        case photosAccessDenied
        case photoNotFound
        case photoUnreadable

        var errorDescription: String? {
            switch self {
            case .invalidPicture:
                return "This picture could not be decoded. Your previous theme has been kept."
            case .unsupportedSelection:
                return "Choose one picture or one video, or a Live Photo's photo and video together."
            case .photosAccessDenied:
                return "Tisa Dynamic Island isn't allowed to read your Photos library. Allow it in System Settings › Privacy & Security › Photos."
            case .photoNotFound:
                return "That item is no longer in your Photos library."
            case .photoUnreadable:
                return "Photos couldn't hand over that item."
            }
        }
    }

    private init() {}

    func importFiles(_ urls: [URL], for theme: NotchTheme) {
        run(for: theme) { try (Self.source(fromFiles: urls), nil) }
    }

    /// `identifier` is the Photos library's identifier for the item picked in the Photos picker.
    func importFromPhotos(identifier: String, for theme: NotchTheme) {
        run(for: theme) { try await Self.source(fromPhotos: identifier) }
    }

    // MARK: - Running

    /// `load` returns the source and a temporary folder to delete afterwards, if it made one.
    private func run(for theme: NotchTheme, _ load: @escaping () async throws -> (Source, URL?)) {
        guard busyTheme == nil else { NSSound.beep(); return }
        busyTheme = theme
        Task {
            var temporaryFolder: URL?
            do {
                let (source, temporary) = try await load()
                temporaryFolder = temporary
                let (still, motion) = try await Self.store(source)
                ThemePicture.install(still: still, motion: motion, for: theme)
            } catch {
                Self.show(error)
            }
            if let temporaryFolder { try? FileManager.default.removeItem(at: temporaryFolder) }
            busyTheme = nil
        }
    }

    /// Copies or prepares the source into the Themes folder. Returns the still's file name and
    /// the motion; on failure the files made so far are removed.
    private static func store(_ source: Source) async throws -> (String, ThemeMotion?) {
        let folder = ThemePicture.folder
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let id = UUID().uuidString
        var made: [URL] = []
        func place(_ name: String) -> URL {
            let url = folder.appendingPathComponent(name)
            made.append(url)
            return url
        }

        // Validate the staged copy, including the poster of a video or Live Photo,
        // before install can change preferences or delete the previous assets.
        func validate(_ name: String) async throws {
            let url = folder.appendingPathComponent(name)
            let readable = await Task.detached(priority: .userInitiated) {
                guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                      CGImageSourceGetCount(source) > 0,
                      CGImageSourceCreateImageAtIndex(source, 0,
                          [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) != nil,
                      CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete else { return false }
                return true
            }.value
            guard readable else { throw Failure.invalidPicture }
            try Task.checkCancellation()
        }

        do {
            switch source {
            case .still(let url):
                let still = "picture-\(id).\(fileExtension(of: url, otherwise: "png"))"
                try FileManager.default.copyItem(at: url, to: place(still))
                try await validate(still)
                return (still, nil)

            case .video(let url):
                let clip = "video-\(id).mov"
                let clipURL = place(clip)
                try await ThemeVideoTranscoder.prepare(url, to: clipURL)
                let still = "picture-\(id).jpg"
                try await ThemeVideoTranscoder.firstFrameJPEG(of: clipURL).write(to: place(still))
                try await validate(still)
                return (still, ThemeMotion(file: clip, loops: true))

            case .livePhoto(let stillURL, let clipURL):
                let clip = "live-\(id).mov"
                try await ThemeVideoTranscoder.prepare(clipURL, to: place(clip))
                let still = "picture-\(id).\(fileExtension(of: stillURL, otherwise: "heic"))"
                try FileManager.default.copyItem(at: stillURL, to: place(still))
                try await validate(still)
                return (still, ThemeMotion(file: clip, loops: false))
            }
        } catch {
            for url in made { try? FileManager.default.removeItem(at: url) }
            throw error
        }
    }

    // MARK: - Files

    private static func source(fromFiles urls: [URL]) throws -> Source {
        let images = urls.filter { conforms($0, to: .image) }
        let movies = urls.filter { conforms($0, to: .movie) }
        guard images.count + movies.count == urls.count else { throw Failure.unsupportedSelection }
        switch (images.count, movies.count) {
        case (1, 0):
            // Photos exports a Live Photo as a photo and a movie with the same name.
            if let clip = companionMovie(of: images[0]) { return .livePhoto(still: images[0], clip: clip) }
            return .still(images[0])
        case (0, 1):
            return .video(movies[0])
        case (1, 1):
            return .livePhoto(still: images[0], clip: movies[0])
        default:
            throw Failure.unsupportedSelection
        }
    }

    private static func conforms(_ url: URL, to type: UTType) -> Bool {
        let contentType = (try? url.resourceValues(forKeys: [.contentTypeKey]).contentType)
            ?? UTType(filenameExtension: url.pathExtension)
        return contentType?.conforms(to: type) ?? false
    }

    private static func companionMovie(of image: URL) -> URL? {
        let base = image.deletingPathExtension()
        return ["mov", "MOV"].lazy
            .map { base.appendingPathExtension($0) }
            .first { FileManager.default.fileExists(atPath: $0.path) }
    }

    private static func fileExtension(of url: URL, otherwise fallback: String) -> String {
        url.pathExtension.isEmpty ? fallback : url.pathExtension.lowercased()
    }

    // MARK: - Photos library

    private static func source(fromPhotos identifier: String) async throws -> (Source, URL?) {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        guard status == .authorized || status == .limited else { throw Failure.photosAccessDenied }
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [identifier], options: nil).firstObject else {
            throw Failure.photoNotFound
        }

        // The edited versions, when there are any, are what Photos shows.
        let resources = PHAssetResource.assetResources(for: asset)
        func resource(_ types: [PHAssetResourceType]) -> PHAssetResource? {
            types.lazy.compactMap { type in resources.first { $0.type == type } }.first
        }

        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("TisaThemeImport-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        do {
            switch asset.playbackStyle {
            case .video, .videoLooping:
                guard let video = resource([.fullSizeVideo, .video]) else { throw Failure.photoUnreadable }
                return (.video(try await write(video, into: folder)), folder)
            case .livePhoto:
                guard let photo = resource([.fullSizePhoto, .photo]) else { throw Failure.photoUnreadable }
                let still = try await write(photo, into: folder)
                guard let pairedVideo = resource([.fullSizePairedVideo, .pairedVideo]) else { return (.still(still), folder) }
                return (.livePhoto(still: still, clip: try await write(pairedVideo, into: folder)), folder)
            default:
                guard let photo = resource([.fullSizePhoto, .photo]) else { throw Failure.photoUnreadable }
                return (.still(try await write(photo, into: folder)), folder)
            }
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
    }

    private static func write(_ resource: PHAssetResource, into folder: URL) async throws -> URL {
        let fileExtension = UTType(resource.uniformTypeIdentifier)?.preferredFilenameExtension
            ?? (resource.originalFilename as NSString).pathExtension
        let url = folder.appendingPathComponent(UUID().uuidString).appendingPathExtension(fileExtension)
        let options = PHAssetResourceRequestOptions()
        // With iCloud Photos the original may only be in iCloud.
        options.isNetworkAccessAllowed = true
        try await PHAssetResourceManager.default().writeData(for: resource, toFile: url, options: options)
        return url
    }

    // MARK: - Errors

    private static func show(_ error: Error) {
        let alert = NSAlert()
        alert.messageText = "Couldn't use that for the background"
        alert.informativeText = error.localizedDescription
        if case Failure.photosAccessDenied = error {
            alert.addButton(withTitle: "Open Privacy Settings")
            alert.addButton(withTitle: "Cancel")
            NSApp.activate(ignoringOtherApps: true)
            if alert.runModal() == .alertFirstButtonReturn,
               let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Photos") {
                NSWorkspace.shared.open(url)
            }
            return
        }
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}
