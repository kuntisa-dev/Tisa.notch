//
//  RenameMigration.swift
//  TisaDynamicIsland
//
//  The app used to be called Tisa Dynamic Island, and its folders carried that name.
//  On the first launch as Super Notch each old folder is moved to its new name, so
//  notes, themes, fan profiles, AI Usage caches, logs and Photo Booth pictures carry
//  over. A folder
//  that already exists under the new name is left alone.
//

import Foundation

enum RenameMigration {
    private static let oldName = "Tisa Dynamic Island"
    private static let newName = "Super Notch"

    static func run() {
        let fileManager = FileManager.default
        let library = fileManager.urls(for: .libraryDirectory, in: .userDomainMask).first
        let pictures = fileManager.urls(for: .picturesDirectory, in: .userDomainMask).first
        let moves: [(URL?, String, String)] = [
            (library?.appendingPathComponent("Application Support"), oldName, newName),
            (library?.appendingPathComponent("Logs"), oldName, newName),
            (pictures, "\(oldName) Photos", "\(newName) Photos"),
            (library?.appendingPathComponent("Application Support"), "Tisa Fan Studio", "\(newName) Fan Studio"),
        ]
        for case let (base?, old, new) in moves {
            let source = base.appendingPathComponent(old, isDirectory: true)
            let destination = base.appendingPathComponent(new, isDirectory: true)
            guard fileManager.fileExists(atPath: source.path),
                  !fileManager.fileExists(atPath: destination.path) else { continue }
            try? fileManager.moveItem(at: source, to: destination)
        }
    }
}
