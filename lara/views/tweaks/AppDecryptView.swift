//
//  AppDecryptView.swift
//  lara
//
//  Created by copilot on 2026-05-16.
//

import SwiftUI

struct AppDecryptView: View {
    @ObservedObject var mgr: laramgr
    @State private var apps: [String] = []
    @State private var selectedBundle: String? = nil
    @State private var status: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("App Decrypt (Experimental)")
                .font(.title2)
            Text("This feature is a lightweight scaffold. Provide a compatible decryption helper in Files (see README) for lara to detect. lara does not ship or implement decryption binaries.")
                .font(.footnote)
                .foregroundColor(.secondary)

            List(apps, id: \ .self) { bundle in
                HStack {
                    Text(bundle)
                        .lineLimit(1)
                    Spacer()
                    Button("Decrypt") {
                        selectedBundle = bundle
                        status = "Starting decrypt for \(bundle)..."
                        mgr.appDecrypt(bundleID: bundle) { ok in
                            DispatchQueue.main.async {
                                status = ok ? "Decrypt requested (helper detected)." : "Decrypt helper missing or failed."
                            }
                        }
                    }
                    .disabled(!mgr.dsready)
                }
            }

            HStack {
                Button("Refresh App List") {
                    if let list = mgr.getAppList() {
                        apps = Array(list.keys).sorted()
                    } else {
                        status = "Failed to fetch app list. Ensure sandbox/vfs ready."
                    }
                }
                Spacer()
                Text(status)
                    .foregroundColor(.secondary)
            }
            .padding(.top)

            Spacer()
        }
        .padding()
        .onAppear {
            if let list = mgr.getAppList() {
                apps = Array(list.keys).sorted()
            }
        }
        .navigationTitle("App Decrypt")
    }
}

struct AppDecryptView_Previews: PreviewProvider {
    static var previews: some View {
        AppDecryptView(mgr: laramgr.shared)
    }
}
