//
//  ToolsView.swift
//  lara
//
//  Created by ruter on 04.04.26.
//

import SwiftUI

struct procentry: Identifiable, Hashable {
    let id = UUID()
    let pid: Int32
    let name: String
}

struct ToolsView: View {
    @ObservedObject private var mgr = laramgr.shared
    @State private var isaslr: Bool = aslrstate
    @State var showtoken: Bool = false
    @AppStorage("lara.sbx.issuedToken") private var token: String = ""
    @State private var issueclass: tokenclass = .rw
    @State private var issuepath: String = "/"
    @State private var uid: uid_t = getuid()
    @State private var pid: pid_t = getpid()
    @State private var status: String?
    @State private var crashname: String = "SpringBoard"
    
    private enum tokenclass: String, CaseIterable, Identifiable {
        case read = "com.apple.app-sandbox.read"
        case write = "com.apple.app-sandbox.write"
        case rw = "com.apple.app-sandbox.read-write"

        var id: String { rawValue }

        var label: String {
            switch self {
            case .read: return "read"
            case .write: return "write"
            case .rw: return "read-write"
            }
        }
    }
    
    var body: some View {
        List {
            if !mgr.dsready {
                Section {
                    Text("Kernel R/W is not ready. Run the exploit first.")
                        .foregroundColor(.secondary)
                } header: {
                    Text("Status")
                }
            }

            Section {
                HStack {
                    Text("ASLR:")
                    
                    Spacer()
                    
                    Text(isaslr ? "enabled" : "disabled")
                        .foregroundColor(isaslr ? Color.red : Color.green)
                        .monospaced()
                    
                    Button {
                        isaslr = aslrstate
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                
                Button {
                    toggleaslr()
                    isaslr = aslrstate
                } label: {
                    Text("Toggle ASLR")
                }
            } header: {
                Text("ASLR")
            } footer: {
                Text("Address Space Layout Randomization. Probably not useful for you.")
            }
            
            Section {
                Button("Respring") {
                    mgr.respring()
                }
                
                HStack {
                    Text("ourproc: ")
                    Spacer()
                    Text(mgr.dsready ? String(format: "0x%llx", ds_get_our_proc()) : "N/A")
                        .foregroundColor(.secondary)
                        .monospaced()
                }
                
                HStack {
                    Text("ourtask: ")
                    Spacer()
                    Text(mgr.dsready ? String(format: "0x%llx", ds_get_our_task()) : "N/A")
                        .foregroundColor(.secondary)
                        .monospaced()
                }
                
                HStack {
                    Text("UID:")

                    Spacer()

                    Text("\(uid)")
                        .font(.system(.body, design: .monospaced))
                        .foregroundColor(.secondary)

                    Button {
                        uid = getuid()
                        print(uid)
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }

                HStack {
                    Text("PID:")
                    Spacer()

                    Text("\(pid)")
                        .font(.system(.body, design: .monospaced))
                        .foregroundColor(.secondary)

                    Button {
                        pid = getpid()
                        print(pid)
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            } header: {
                Text("Process")
            }

            Section {
                HStack {
                    Text("Process: ")
                    Spacer()
                    TextField("e.g. SpringBoard", text: $crashname)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .foregroundColor(.secondary)
                        .monospaced()
                        .fixedSize(horizontal: true, vertical: false)
                }

                Button("Crash") {
                    crashname.withCString { cstr in
                        _ = crashproc(cstr)
                    }
                }
                .disabled(crashname.isEmpty)
            } header: {
                Text("Crasher")
            } footer: {
                Text("Crashes the selected process")
            }

            Section {
                Button {
                    if mgr.PPHelper() {
                        status = "Succeeded. Open the Pocket Poster app, open settings and tap Detect."
                    } else {
                        status = "Failed. Check logs."
                    }
                } label: {
                    Text("Pocket Poster Helper")
                }
                .disabled(!mgr.sbxready)
            } header: {
                Text("Pocket Poster")
            } footer: {
                Text("Get the needed hashes for Pocket Poster without the need of a PC.")
            }

            Section {
                NavigationLink("IPA Installer", destination: IPAInstallerView(mgr: mgr))
                    .disabled(!mgr.dsready)
            }

            Section(header: Text("Bootstrap")) {
                Button("Install Dopamine basebin") {
                    status = "Starting basebin install..."
                    mgr.installBootstrapFromDopamine(resourceName: "basebin.tar") { ok, message in
                        status = message
                    }
                }
                .disabled(!mgr.dsready)

                Button("Install Dopamine TIPA via TrollStore") {
                    status = "Starting TIPA install via TrollStore..."
                    mgr.installBootstrapFromDopamine(resourceName: "Dopamine.tipa") { ok, message in
                        status = message
                    }
                }
                .disabled(!mgr.dsready)

                Button("Install Sileo (from Dopamine resources)") {
                    status = "Starting Sileo install..."
                    mgr.installBootstrapFromDopamine(resourceName: "sileo.deb") { ok, message in
                        status = message
                    }
                }
                .disabled(!mgr.dsready)

                Divider()

                if mgr.bootstrap1800Ready {
                    Button("Install Procursus Bootstrap 1800") {
                        status = "Starting bootstrap 1800 install..."
                        mgr.installBootstrapFromDopamine(resourceName: "bootstrap_1800.tar.zst") { ok, message in
                            status = message
                        }
                    }
                    .disabled(!mgr.dsready)
                } else {
                    Text("Bootstrap 1800 not available in bundle")
                        .foregroundColor(.secondary)
                }

                if mgr.bootstrap1900Ready {
                    Button("Install Procursus Bootstrap 1900") {
                        status = "Starting bootstrap 1900 install..."
                        mgr.installBootstrapFromDopamine(resourceName: "bootstrap_1900.tar.zst") { ok, message in
                            status = message
                        }
                    }
                    .disabled(!mgr.dsready)
                } else {
                    Text("Bootstrap 1900 not available in bundle")
                        .foregroundColor(.secondary)
                }
            }
            
            Section {
                HStack {
                    Text("Frida Helper:")
                    Spacer()
                    Text(mgr.fridaReady ? "Detected" : "Not found")
                        .foregroundColor(mgr.fridaReady ? .green : .secondary)
                        .monospaced()
                }

                if let helperPath = mgr.fridaHelperPath {
                    Text(helperPath)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                HStack {
                    Text("Frida PID:")
                    Spacer()
                    Text(mgr.fridaProcessID > 0 ? String(mgr.fridaProcessID) : "N/A")
                        .foregroundColor(.secondary)
                        .monospaced()
                }

                HStack {
                    Text("Frida IP:")
                    Spacer()
                    Text(mgr.networkAddress)
                        .foregroundColor(.secondary)
                        .monospaced()
                }

                Text("Connect at: \(mgr.fridaConnectionURL)")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                Button("Refresh Frida Detection") {
                    mgr.refreshFridaSupport()
                    mgr.refreshNetworkAddress()
                }
                .disabled(!mgr.dsready)

                Button(mgr.fridaRunning ? "Stop Frida Server" : "Launch Frida Server") {
                    if mgr.fridaRunning {
                        mgr.stopFridaServer { _, message in
                            status = message
                        }
                    } else {
                        mgr.launchFridaServer { _, message in
                            status = message
                        }
                    }
                }
                .disabled(!mgr.dsready || (!mgr.fridaReady && !mgr.fridaRunning))
            } header: {
                Text("Frida")
            } footer: {
                Text("Detects frida-server on device and attempts to launch it. Place frida-server in one of the supported paths.")
            }

            Section {
                HStack {
                    Text("SSH Helper:")
                    Spacer()
                    Text(mgr.sshReady ? "Detected" : "Not found")
                        .foregroundColor(mgr.sshReady ? .green : .secondary)
                        .monospaced()
                }

                if let helperPath = mgr.sshHelperPath {
                    Text(helperPath)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                HStack {
                    Text("SSH PID:")
                    Spacer()
                    Text(mgr.sshProcessID > 0 ? String(mgr.sshProcessID) : "N/A")
                        .foregroundColor(.secondary)
                        .monospaced()
                }

                HStack {
                    Text("SSH IP:")
                    Spacer()
                    Text(mgr.networkAddress)
                        .foregroundColor(.secondary)
                        .monospaced()
                }

                Text("Connect at: \(mgr.sshConnectionURL)")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                Button("Refresh SSH Detection") {
                    mgr.refreshSSHSupport()
                    mgr.refreshNetworkAddress()
                }
                .disabled(!mgr.dsready)

                Button(mgr.sshRunning ? "Stop SSH Server" : "Launch SSH Server") {
                    if mgr.sshRunning {
                        mgr.stopSSHServer { _, message in
                            status = message
                        }
                    } else {
                        mgr.launchSSHServer { _, message in
                            status = message
                        }
                    }
                }
                .disabled(!mgr.dsready || (!mgr.sshReady && !mgr.sshRunning))
            } header: {
                Text("SSH")
            } footer: {
                Text("Detects sshd or dropbear on device and attempts to launch it. Place the helper binary in one of the supported paths.")
            }

            Section {
                HStack {
                    if showtoken {
                        Text(mgr.sbxready ? "tkn" : "No Saved Token.")
                            .foregroundColor(.secondary)
                            .monospaced()
                    } else {
                        if !token.isEmpty {
                            Text(token)
                                .foregroundColor(.secondary)
                                .monospaced()
                                .lineLimit(1)
                                .truncationMode(.middle)
                        } else {
                            Text("No Saved Token.")
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    Spacer()
                    
                    Button {
                        UIPasteboard.general.string = token.isEmpty ? nil : token
                    } label: {
                        Image(systemName: "doc.on.doc")
                    }
                    .disabled(token.isEmpty)
                }
                .contextMenu {
                    if !token.isEmpty {
                        Button {
                            UIPasteboard.general.string = token
                        } label: {
                            Label("Copy", systemImage: "doc.on.doc")
                        }
                    }
                }

                HStack {
                    Text("Class:")
                    Spacer()

                    Picker(" ", selection: $issueclass) {
                        ForEach(tokenclass.allCases) { tokenClass in
                            Text(tokenClass.label).tag(tokenClass)
                        }
                    }
                    .pickerStyle(.menu)
                }

                HStack {
                    Text("Path:")
                    Spacer()
                    
                    TextField("/", text: $issuepath)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .foregroundColor(.secondary)
                        .monospaced()
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .fixedSize(horizontal: true, vertical: false)
                }

                Button {
                    token = mgr.sbxissuetoken(extClass: issueclass.rawValue, path: issuepath) ?? ""
                } label: {
                    Text("Issue Token")
                }
                .disabled(!mgr.sbxready)
            } header: {
                Text("Sandbox")
            }
        }
        .navigationTitle("Tools")
        .alert("Status", isPresented: Binding(get: { status != nil }, set: { if !$0 { status = nil } })) {
                Button("OK") { status = nil }
            } message: {
                Text(status ?? "")
            }
        .onAppear {
            mgr.refreshFridaSupport()
            mgr.refreshSSHSupport()
            mgr.refreshNetworkAddress()
            mgr.refreshBootstrapDetection()
            if mgr.dsready {
                getaslrstate()
                isaslr = aslrstate
            }
        }
    }
}
