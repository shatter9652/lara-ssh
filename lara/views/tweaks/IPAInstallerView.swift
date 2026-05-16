//
//  IPAInstallerView.swift
//  lara
//
//  Created by copilot on 2026-05-16.
//

import SwiftUI
import UniformTypeIdentifiers

struct IPAInstallerView: View {
    @ObservedObject var mgr: laramgr
    @State private var status: String?
    @State private var showingPicker = false

    var body: some View {
        VStack(spacing: 16) {
            Text("IPA Installer")
                .font(.title2)

            Button("Select IPA") {
                showingPicker = true
            }
            .disabled(!mgr.dsready)

            if let status = status {
                Text(status)
                    .font(.system(.body, design: .monospaced))
                    .foregroundColor(.secondary)
                    .padding()
            }

            Spacer()
        }
        .padding()
        .navigationTitle("IPA Installer")
        .fileImporter(isPresented: $showingPicker, allowedContentTypes: [UTType(filenameExtension: "ipa")!], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                // copy to a safe location and attempt install
                let dest = FileManager.default.temporaryDirectory.appendingPathComponent(url.lastPathComponent)
                do {
                    if FileManager.default.fileExists(atPath: dest.path) {
                        try FileManager.default.removeItem(at: dest)
                    }
                    try FileManager.default.copyItem(at: url, to: dest)
                    status = "Copied IPA to \(dest.path). Attempting install..."
                    mgr.installIPA(atPath: dest.path) { ok, message in
                        DispatchQueue.main.async {
                            status = message
                        }
                    }
                } catch {
                    status = "Failed to copy IPA: \(error.localizedDescription)"
                }
            case .failure(let err):
                status = "Picker failed: \(err.localizedDescription)"
            }
        }
    }
}

struct IPAInstallerView_Previews: PreviewProvider {
    static var previews: some View {
        IPAInstallerView(mgr: laramgr.shared)
    }
}
