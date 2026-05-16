//
//  laramgr.swift
//  lara
//
//  Created by ruter on 23.03.26.
//

import Combine
import Foundation
import Darwin
import notify
import UIKit
import WebKit

final class laramgr: ObservableObject {
    @Published var log: String = ""
    @Published var hasOffsets: Bool = false
    @Published var dsrunning: Bool = false
    @Published var dsready: Bool = false
    @Published var dsattempted: Bool = false
    @Published var dsfailed: Bool = false
    @Published var dsprogress: Double = 0.0
    @Published var kernbase: UInt64 = 0
    @Published var kernslide: UInt64 = 0
    
    @Published var kaccessready: Bool = false
    @Published var kaccesserror: String?
    @Published var fileopinprogress: Bool = false
    @Published var testresult: String?
    #if !DISABLE_REMOTECALL
    @Published var rcrunning: Bool = false
    @Published var eligibilitystate: Bool?
    @Published var eu1progress: Double = 0.0
    @Published var eu1running: Bool = false
    @Published var eu2progress: Double = 0.0
    @Published var eu2running: Bool = false
    @Published var rcLastError: String?
    #endif
    
    @Published var vfsready: Bool = false
    @Published var vfsinitlog: String = ""
    @Published var vfsattempted: Bool = false
    @Published var vfsfailed: Bool = false
    @Published var vfsrunning: Bool = false
    @Published var vfsprogress: Double = 0.0
    @Published var sbxready: Bool = false
    @Published var sbxattempted: Bool = false
    @Published var sbxfailed: Bool = false
    @Published var sbxrunning: Bool = false
    @Published var rcready: Bool = false
    @Published var rcfailed: Bool = false
    @Published var showrespring: Bool = false
    
    @Published var showLogs: Bool = false
    
    var sbProc: RemoteCall?
    var ytProc = RemoteCall(process: "youtube", useMigFilterBypass: false)
    
    static let shared = laramgr()
    static let fontpath = "/System/Library/Fonts/Core/SFUI.ttf"
    static let italicfontpath = "/System/Library/Fonts/Core/SFUIItalic.ttf"
    static let monofontpath = "/System/Library/Fonts/Core/SFUIMono.ttf"
    init() {}

    struct AppInfo {
        let executable: String
        let displayName: String
        let bundleName: String
        let dataFolder: String
        let bundleFolder: String
    }
    
    func run(completion: ((Bool) -> Void)? = nil) {
        guard !dsrunning else { return }
        dsrunning = true
        dsready = false
        dsfailed = false
        dsattempted = true
        dsprogress = 0.0
        log = ""
        
        ds_set_log_callback { messageCStr in
            guard let messageCStr else { return }
            let message = String(cString: messageCStr)
            DispatchQueue.main.async {
                laramgr.shared.logmsg("(ds) \(message)")
            }
        }
        ds_set_progress_callback { progress in
            DispatchQueue.main.async {
                laramgr.shared.dsprogress = progress
            }
        }
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = ds_run()
            
            DispatchQueue.main.async {
                guard let self else { return }
                self.dsrunning = false
                let success = result == 0 && ds_is_ready()
                if success {
                    self.dsready = true
                    self.dsfailed = false
                    self.kernbase = ds_get_kernel_base()
                    self.kernslide = ds_get_kernel_slide()
                    self.logmsg("\n(ds) exploit success!")
                    self.logmsg(String(format: "(ds) kernel_base:  0x%llx", self.kernbase))
                    self.logmsg(String(format: "(ds) kernel_slide: 0x%llx\n", self.kernslide))
                    globallogger.log("(ds) exploit success!")
                    globallogger.log(String(format: "(ds) kernel_base:  0x%llx", self.kernbase))
                    globallogger.log(String(format: "(ds) kernel_slide: 0x%llx", self.kernslide))
                    globallogger.divider()
                    // Auto-start supported helpers after the exploit completes
                    DispatchQueue.global(qos: .background).async {
                        self.refreshFridaSupport()
                        self.refreshSSHSupport()
                        if self.fridaReady && !self.fridaRunning {
                            self.launchFridaServer { _, message in
                                self.logmsg("(auto) " + message)
                            }
                        }
                        if self.sshReady && !self.sshRunning {
                            self.launchSSHServer { _, message in
                                self.logmsg("(auto) " + message)
                            }
                        }
                    }
                } else {
                    self.dsfailed = true
                    self.logmsg("\nexploit failed.\n")
                    globallogger.log("exploit failed.")
                    globallogger.divider()
                }
                self.dsprogress = 1.0
                completion?(success)
            }
        }
    }
    
    func logmsg(_ message: String) {
        DispatchQueue.main.async {
            self.log += message + "\n"
            globallogger.log(message)
        }
    }
    
    func kread64(address: UInt64) -> UInt64 {
        guard dsready else { return 0 }
        return ds_kread64(address)
    }
    
    func kwrite64(address: UInt64, value: UInt64) {
        guard dsready else { return }
        ds_kwrite64(address, value)
    }
    
    func kread32(address: UInt64) -> UInt32 {
        guard dsready else { return 0 }
        return ds_kread32(address)
    }
    
    func kwrite32(address: UInt64, value: UInt32) {
        guard dsready else { return }
        ds_kwrite32(address, value)
    }
    
    func panic() {
        guard dsready else { return }
        
        globallogger.log("triggering panic")
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
            let kernbase = ds_get_kernel_base()
            globallogger.log("writing to read-only memory at kernel base")
            ds_kwrite64(kernbase, 0xDEADBEEF)
        }
    }
    
    func respring() {
        showrespring = true
    }
    
    func vfsinit(completion: ((Bool) -> Void)? = nil) {
        guard dsready, hasOffsets, !vfsrunning else { return }
        vfs_setlogcallback(laramgr.vfslogcallback)
        vfs_setprogresscallback { progress in
            DispatchQueue.main.async {
                laramgr.shared.vfsprogress = progress
            }
        }
        vfsattempted = true
        vfsfailed = false
        vfsrunning = true
        vfsprogress = 0.0
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let r = vfs_init()
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.vfsready = (r == 0 && vfs_isready())
                if self.vfsready {
                    self.vfsfailed = false
                    self.logmsg("\nvfs ready!\n")
                } else {
                    self.vfsfailed = true
                    self.logmsg("\nvfs init failed.\n")
                }
                self.vfsrunning = false
                self.vfsprogress = 1.0
                completion?(self.vfsready)
            }
        }
    }
    
    func sbxescape(completion: ((Bool) -> Void)? = nil) {
        guard dsready, hasOffsets, !sbxrunning else { return }
        sbxattempted = true
        sbxfailed = false
        sbxrunning = true
        
        sbx_setlogcallback(laramgr.sbxlogcallback)
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let r = sbx_escape(ds_get_our_proc())
            DispatchQueue.main.async {
                guard let self else { return }
                self.sbxready = (r == 0)
                if self.sbxready {
                    self.sbxfailed = false
                    self.logmsg("\nsandbox escape ready!\n")
                } else {
                    self.sbxfailed = true
                    self.logmsg("\nsandbox escape failed.\n")
                }
                self.sbxrunning = false
                completion?(self.sbxready)
            }
        }
    }
    
    private static let sbxlogcallback: @convention(c) (UnsafePointer<CChar>?) -> Void = { msg in
        guard let msg = msg else { return }
        let s = String(cString: msg)
        DispatchQueue.main.async {
            laramgr.shared.logmsg("(sbx) " + s)
        }
    }
    
    private static let vfslogcallback: @convention(c) (UnsafePointer<CChar>?) -> Void = { msg in
        guard let msg = msg else { return }
        let s = String(cString: msg)
        DispatchQueue.main.async {
            laramgr.shared.vfsinitlog += "(vfs) " + s + "\n"
            laramgr.shared.logmsg("(vfs) " + s)
        }
    }
    
    func vfslistdir(path: String) -> [(name: String, isDir: Bool)]? {
        guard vfsready else {
            logmsg(" listdir: not ready (\(path))")
            return nil
        }
        var ptr: UnsafeMutablePointer<vfs_entry_t>?
        var count: Int32 = 0
        let r = vfs_listdir(path, &ptr, &count)
        guard r == 0, let entries = ptr else {
            logmsg(" listdir failed (\(path)) r=\(r)")
            return nil
        }
        defer { vfs_freelisting(entries) }
        
        var items: [(String, Bool)] = []
        for i in 0..<Int(count) {
            let e = entries[i]
            let name = withUnsafePointer(to: e.name) { p in
                p.withMemoryRebound(to: CChar.self, capacity: 256) { String(cString: $0) }
            }
            items.append((name, e.d_type == 4))
        }
        logmsg(" listdir \(path) -> \(items.count)")
        return items.sorted { $0.0.lowercased() < $1.0.lowercased() }
    }
    
    func vfsread(path: String, maxSize: Int = 512 * 1024) -> Data? {
        guard vfsready else { return nil }
        let fsz = vfs_filesize(path)
        if fsz <= 0 { return nil }
        let toRead = min(Int(fsz), maxSize)
        var buf = [UInt8](repeating: 0, count: toRead)
        let n = vfs_read(path, &buf, toRead, 0)
        if n <= 0 { return nil }
        return Data(buf.prefix(Int(n)))
    }
    
    func vfswrite(path: String, data: Data) -> Bool {
        guard vfsready else { return false }
        return data.withUnsafeBytes { ptr in
            let n = vfs_write(path, ptr.baseAddress, data.count, 0)
            return n > 0
        }
    }
    
    func vfssize(path: String) -> Int64 {
        guard vfsready else { return -1 }
        return vfs_filesize(path)
    }
    
    func vfsoverwritefromlocalpath(target: String, source: String) -> Bool {
        print("(vfs) target \(source) -> \(target)")
        
        guard vfsready else {
            print("(vfs) not ready")
            return false
        }
        
        guard FileManager.default.fileExists(atPath: source) else {
            print("(vfs) source file not found: \(source)")
            return false
        }
        
        let r = vfs_overwritefile(target, source)
        
        print("(vfs) vfs_overwritefile returned: \(r)")
        
        if r == 0 {
            print("(vfs) file overwritten")
        } else {
            print("(vfs) failed to overwrite file")
        }
        
        return r == 0
    }
    
    func vfsoverwritewithdata(target: String, data: Data) -> Bool {
        guard vfsready else { return false }
        let tmp = NSTemporaryDirectory() + "vfs_src_\(arc4random()).bin"
        do { try data.write(to: URL(fileURLWithPath: tmp)) } catch { return false }
        let ok = vfsoverwritefromlocalpath(target: target, source: tmp)
        try? FileManager.default.removeItem(atPath: tmp)
        return ok
    }
    
    private func sbxoverwrite(path: String, data: Data) -> (ok: Bool, message: String) {
        let fd = open(path, O_WRONLY | O_CREAT | O_TRUNC, 0o644)
        if fd == -1 {
            return (false, "sbx open failed: errno=\(errno) \(String(cString: strerror(errno)))")
        }
        defer { close(fd) }
        
        var total = 0
        let wroteAll = data.withUnsafeBytes { ptr -> Bool in
            guard let base = ptr.baseAddress else { return ptr.count == 0 }
            while total < ptr.count {
                let n = write(fd, base.advanced(by: total), ptr.count - total)
                if n <= 0 { return false }
                total += n
            }
            return true
        }
        
        if !wroteAll {
            return (false, "sbx write failed: errno=\(errno) \(String(cString: strerror(errno)))")
        }
        
        return (true, "ok (\(total) bytes)")
    }
    
    @discardableResult
    func lara_overwritefile(target: String, source: String) -> (ok: Bool, message: String) {
        guard FileManager.default.fileExists(atPath: source) else {
            return (false, "source file not found: \(source)")
        }
        
        let result: (ok: Bool, message: String)
        if sbxready {
            do {
                let data = try Data(contentsOf: URL(fileURLWithPath: source))
                result = sbxoverwrite(path: target, data: data)
            } catch {
                result = (false, "sbx read source failed: \(error.localizedDescription)")
            }
        } else {
            result = (false, "sbx not ready")
        }
        
        if result.ok {
            return result
        }
        
        guard vfsready else {
            return (false, result.message + " | vfs not ready")
        }
        
        let ok = vfsoverwritefromlocalpath(target: target, source: source)
        return ok ? (true, "ok (vfs overwrite)") : (false, result.message + " | vfs overwrite failed")
    }
    
    @discardableResult
    func lara_overwritefile(target: String, data: Data) -> (ok: Bool, message: String) {
        let result = sbxready ? sbxoverwrite(path: target, data: data) : (false, "sbx not ready")
        if result.0 {
            return result
        }
        
        guard vfsready else {
            return (false, result.1 + ", vfs not ready")
        }
        
        let ok = vfsoverwritewithdata(target: target, data: data)
        return ok ? (true, "vfs overwrite ok") : (false, result.1 + ", vfs overwrite failed")
    }
    
    func vfszeropage(at path: String, dumb: Bool) -> Bool {
        if dumb {
            guard vfsready else {
                self.logmsg("(vfs) zerofile failed (vfs not ready)")
                return false
            }
    
            let ok = path.withCString { vfs_zerofile($0) } == 0

            if !ok {
                self.logmsg("(vfs) zerofile failed")
                return false
            }
            
            self.logmsg("(vfs) zeroed \(path)")
            return true
        } else {
            let result = path.withCString { cpath in
                vfs_zeropage(cpath, 0)
            }

            if result != 0 {
                self.logmsg("(vfs) zeropage failed")
                return false
            }
    
            self.logmsg("(vfs) zeroed first page of \(path)")
            return true
        }
    }
    
    func sbxgettoken(pid: Int32) -> UInt64? {
        let addr = sbx_gettoken(pid)

        guard addr != 0 else {
            return nil
        }

        return addr
    }

    func sbxgettokenstring(pid: Int32) -> String? {
        guard let cstr = sbx_copytoken(pid) else {
            return nil
        }
        defer { sbx_freestr(cstr) }
        return String(cString: cstr)
    }

    func sbxissuetoken(extClass: String, path: String) -> String? {
        guard let cstr = sbx_issue_token(extClass, path) else {
            return nil
        }
        defer { sbx_freestr(cstr) }
        return String(cString: cstr)
    }
    
    func sbxelevate() {
        DispatchQueue.main.async {
            sbx_elevate();
        }
    }
    
    func isapfs(_ path: String) -> Bool {
        var s = statfs()
        guard path.withCString({ statfs($0, &s) }) == 0 else {
            return false
        }
        
        let fstypename = s.f_fstypename
        return withUnsafePointer(to: fstypename) { ptr in
            ptr.withMemoryRebound(to: CChar.self, capacity: MemoryLayout.size(ofValue: fstypename)) {
                String(cString: $0) == "apfs"
            }
        }
    }

    // inspired by nugget from leminlimez
    func PPHelper() -> Bool {
        do {
            let fm = FileManager.default
            let dataFolder = "/private/var/mobile/Containers/Data/Application"
            let bundleFolder = "/private/var/containers/Bundle/Application"
            var bundleIDs = ["com.apple.PosterBoard"]
            if UIDevice.current.userInterfaceIdiom == .phone {
                bundleIDs.append("com.apple.CarPlayWallpaper")
            }
            guard let appList = getAppList() else { return false}
            var hashes: [String:String] = [:]
            for bundleID in bundleIDs {
                if let appInfo = appList[bundleID] {
                    hashes[bundleID] = appInfo.dataFolder
                } else {
                    // this shouldn't happen
                    logmsg("Could not find app with bundle ID \(bundleID).")
                    return false
                }
            }
            var PPbundleID = "com.leemin.Pocket-Poster"
            for (bundleID, info) in appList {
                if info.executable == "Pocket Poster" {
                    PPbundleID = bundleID
                    break
                } else if info.executable == "LiveContainer" {
                    PPbundleID = bundleID
                }
            }
            if let PPHash = appList[PPbundleID]?.dataFolder {
                for bundleID in hashes.keys {
                    let fileName = "Nugget" + bundleID.replacingOccurrences(of: "com.apple.", with: "") + "Hash"
                    let content = hashes[bundleID]!
                    let filePath = dataFolder + "/" + PPHash + "/Documents/" + fileName
                    try content.write(to: URL(fileURLWithPath: filePath), atomically: true, encoding: .utf8)
                    logmsg("Wrote hash \(content) to \(filePath)")
                }
                return true
            } else {
                logmsg("Please install Pocket Poster before using Pocket Poster Helper. If you do have Pocket Poster installed, make sure you did not modify the bundle ID. If you installed Pocket Poster inside of LiveContainer, make sure you also did not modify the bundle ID of LiveContainer.")
                return false
            }
        } catch {
            logmsg("Error with Pocket Poster Helper: \(error.localizedDescription)")
            return false
        }
    }

    func getAppList() -> [String:AppInfo]? {
        let fm = FileManager.default
        let dataFolder = "/private/var/mobile/Containers/Data/Application"
        let bundleFolder = "/private/var/containers/Bundle/Application"
        var appList: [String:AppInfo] = [:]
        do {
            let appData = try fm.contentsOfDirectory(atPath: dataFolder)
            for app in appData {
                if let plist = NSDictionary(contentsOf: URL(fileURLWithPath: dataFolder + "/" + app + "/.com.apple.mobile_container_manager.metadata.plist")),
                    let bundleID = plist["MCMMetadataIdentifier"] as? String {
                    appList[bundleID] = AppInfo(executable: "", displayName: "", bundleName: "", dataFolder: app, bundleFolder: "")
                }
            }

            let appBundles = try fm.contentsOfDirectory(atPath: bundleFolder)
            for app in appBundles {
                let appPath = bundleFolder + "/" + app
                let contents = try fm.contentsOfDirectory(atPath: appPath)
                for item in contents {
                    if item.hasSuffix(".app") {
                        if let plist = NSDictionary(contentsOf: URL(fileURLWithPath: appPath + "/" + item + "/Info.plist")),
                            let bundleID = plist["CFBundleIdentifier"] as? String {
                            let executable = plist["CFBundleExecutable"] as? String ?? ""
                            let displayName = plist["CFBundleDisplayName"] as? String ?? ""
                            let bundleName = plist["CFBundleName"] as? String ?? ""
                            let dataFolderID = appList[bundleID]?.dataFolder ?? ""
                            let appInfo = AppInfo(executable: executable, displayName: displayName, bundleName: bundleName, dataFolder: dataFolderID, bundleFolder: app)
                            appList[bundleID] = appInfo
                        }
                        break
                    }
                }

            }
        } catch {
            logmsg("Error getting app list: \(error.localizedDescription)")
            return nil
        }
        return appList
    }

    @Published var fridaReady: Bool = false
    @Published var fridaHelperPath: String? = nil
    @Published var fridaProcessID: pid_t = 0
    @Published var fridaRunning: Bool = false
    @Published var sshReady: Bool = false
    @Published var sshHelperPath: String? = nil
    @Published var sshProcessID: pid_t = 0
    @Published var sshRunning: Bool = false
    @Published var networkAddress: String = "Unknown"
    @Published var bootstrap1800Ready: Bool = false
    @Published var bootstrap1900Ready: Bool = false

    private let fridaHelperNames = ["frida-server"]
    private let sshHelperNames = ["sshd", "dropbear"]
    private let bootstrapNames = ["bootstrap_1800.tar.zst", "bootstrap_1900.tar.zst"]
    private let helperSearchFolders = [
        "/var/mobile/Media/lara_tools",
        "/var/mobile/Media/lara_tools/bin",
        "/var/mobile/Media/lara_tools/sbin",
        "/var",
        "/usr/local/bin",
        "/usr/bin",
        "/usr/sbin"
    ]

    private var bundleResourcesURL: URL? {
        Bundle.main.resourceURL ?? Bundle.main.bundleURL
    }

    private func builtinHelperPath(named helperName: String) -> String? {
        guard let root = bundleResourcesURL else { return nil }
        let candidate = root.appendingPathComponent("var/jb/usr/sbin/")
            .appendingPathComponent(helperName)
            .path
        return FileManager.default.isExecutableFile(atPath: candidate) ? candidate : nil
    }

    private func findHelper(named names: [String]) -> String? {
        // Prioritize built-in bundled helpers.
        for helper in names {
            if let builtin = builtinHelperPath(named: helper) {
                return builtin
            }
        }

        let fm = FileManager.default
        for candidate in names {
            for path in helperSearchFolders {
                let fullPath = path + "/" + candidate
                if fm.isExecutableFile(atPath: fullPath) {
                    return fullPath
                }
            }
        }

        // As a fallback, search /var/mobile/Media/lara_tools and /var for matching names.
        for base in ["/var/mobile/Media/lara_tools", "/var"] {
            if let entries = try? fm.contentsOfDirectory(atPath: base) {
                for entry in entries {
                    let lower = entry.lowercased()
                    if names.contains(lower) || names.contains(where: lower.hasPrefix) {
                        let fullPath = base + "/" + entry
                        if fm.isExecutableFile(atPath: fullPath) {
                            return fullPath
                        }
                    }
                }
            }
        }

        return nil
    }

    private func isProcessRunning(pid: pid_t) -> Bool {
        guard pid > 0 else { return false }
        if kill(pid, 0) == 0 {
            return true
        }
        return errno == EPERM
    }

    private func terminateProcess(pid: pid_t) -> Bool {
        guard pid > 0 else { return false }
        if kill(pid, SIGTERM) == 0 {
            return true
        }
        return errno != ESRCH
    }

    func refreshFridaSupport() {
        fridaHelperPath = findHelper(named: fridaHelperNames)
        fridaReady = fridaHelperPath != nil
        fridaRunning = isProcessRunning(pid: fridaProcessID)
    }

    func refreshSSHSupport() {
        sshHelperPath = findHelper(named: sshHelperNames)
        sshReady = sshHelperPath != nil
        sshRunning = isProcessRunning(pid: sshProcessID)
    }

    func refreshNetworkAddress() {
        var ip = "Unknown"
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        if getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr {
            var ptr = firstAddr
            while true {
                let flags = Int32(ptr.pointee.ifa_flags)
                let addr = ptr.pointee.ifa_addr.pointee
                if addr.sa_family == UInt8(AF_INET) {
                    let name = String(cString: ptr.pointee.ifa_name)
                    if name != "lo0" && (flags & (IFF_UP|IFF_RUNNING) == (IFF_UP|IFF_RUNNING)) {
                        var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                        let result = getnameinfo(ptr.pointee.ifa_addr, socklen_t(addr.sa_len), &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST)
                        if result == 0 {
                            ip = String(cString: hostname)
                            break
                        }
                    }
                }
                if let next = ptr.pointee.ifa_next {
                    ptr = next
                } else {
                    break
                }
            }
            freeifaddrs(ifaddr)
        }
        DispatchQueue.main.async {
            self.networkAddress = ip
        }
    }

    var sshConnectionURL: String {
        "ssh://\(networkAddress):22"
    }

    var fridaConnectionURL: String {
        "\(networkAddress):27042"
    }

    /// Attempt to install an IPA using a helper binary if available.
    func installIPA(atPath ipaPath: String, completion: ((Bool, String) -> Void)? = nil) {
        // Prefer any installer helper bundled or on-disk
        let installerNames = ["installipa", "appinst", "appinstalld", "installer"]
        if let installer = findHelper(named: installerNames) {
            var pid: pid_t = 0
            let args = [installer, ipaPath]
            var cArgs = args.map { strdup($0) }
            cArgs.append(nil)
            defer { cArgs.forEach { if let ptr = $0 { free(ptr) } } }

            let result = cArgs.withUnsafeMutableBufferPointer { argv in
                posix_spawn(&pid, installer, nil, nil, argv.baseAddress, environ)
            }
            if result == 0 {
                let msg = "Launched installer \(installer) for \(ipaPath) (pid \(pid))."
                logmsg(msg)
                completion?(true, msg)
            } else {
                let msg = String(format: "Installer launch failed: posix_spawn returned %d.", result)
                logmsg(msg)
                completion?(false, msg)
            }
            return
        }

        // Fallback: copy ipa to Files area for manual install via other tools
        let destDir = "/var/mobile/Media/lara_tools"
        do {
            try FileManager.default.createDirectory(atPath: destDir, withIntermediateDirectories: true)
            let dest = (destDir as NSString).appendingPathComponent((ipaPath as NSString).lastPathComponent)
            if FileManager.default.fileExists(atPath: dest) {
                try FileManager.default.removeItem(atPath: dest)
            }
            try FileManager.default.copyItem(atPath: ipaPath, toPath: dest)
            let msg = "IPA copied to \(dest). Install it with your preferred tool on-device."
            logmsg(msg)
            completion?(true, msg)
        } catch {
            let msg = "Failed to copy IPA: \(error.localizedDescription)"
            logmsg(msg)
            completion?(false, msg)
        }
    }

    private func jbctlPath() -> String? {
        let candidates = ["/var/jb/basebin/jbctl", "/usr/local/bin/jbctl", "/usr/bin/jbctl"]
        for c in candidates {
            if FileManager.default.isExecutableFile(atPath: c) {
                return c
            }
        }
        return nil
    }

    /// Install bootstrap assets from bundled Dopamine resources.
    /// Supported resources in Dopamine/Application/Dopamine/Resources:
    /// - Dopamine.tipa
    /// - basebin.tar
    /// - sileo.deb
    func refreshBootstrapDetection() {
        guard let root = bundleResourcesURL else {
            bootstrap1800Ready = false
            bootstrap1900Ready = false
            return
        }
        let basePath = root.appendingPathComponent("Dopamine/Application/Dopamine/Resources/").path
        bootstrap1800Ready = FileManager.default.fileExists(atPath: basePath + "bootstrap_1800.tar.zst")
        bootstrap1900Ready = FileManager.default.fileExists(atPath: basePath + "bootstrap_1900.tar.zst")
    }

    func installBootstrapFromDopamine(resourceName: String, completion: ((Bool, String) -> Void)? = nil) {
        guard dsready else {
            let msg = "Install failed: exploit not ready. Run exploit first."
            logmsg(msg)
            completion?(false, msg)
            return
        }

        guard let root = bundleResourcesURL else {
            let msg = "Install failed: unable to resolve bundle resources URL."
            logmsg(msg)
            completion?(false, msg)
            return
        }

        // Dopamine resources are expected under Dopamine/Application/Dopamine/Resources
        let candidate = root.appendingPathComponent("Dopamine/Application/Dopamine/Resources/").appendingPathComponent(resourceName).path
        guard FileManager.default.fileExists(atPath: candidate) else {
            let msg = "Resource not found in bundle: \(resourceName)"
            logmsg(msg)
            completion?(false, msg)
            return
        }

        let dest = "/var/mobile/Documents/" + (resourceName as NSString).lastPathComponent
        do {
            if FileManager.default.fileExists(atPath: dest) {
                try FileManager.default.removeItem(atPath: dest)
            }
            try FileManager.default.copyItem(atPath: candidate, toPath: dest)
        } catch {
            let msg = "Failed to copy resource to \(dest): \(error.localizedDescription)"
            logmsg(msg)
            completion?(false, msg)
            return
        }

        // If jbctl exists, use it for tipa/basebin installs (it will use TrollStore internally).
        if let jbctl = jbctlPath() {
            var pid: pid_t = 0
            let lower = resourceName.lowercased()
            let args: [String]
            if lower.hasSuffix(".tipa") || lower.hasSuffix(".ipa") {
                args = [jbctl, "update", "tipa", dest]
            } else if lower == "basebin.tar" || lower.hasSuffix(".tar") {
                args = [jbctl, "update", "basebin", dest]
            } else if lower.hasSuffix(".deb") {
                // fallback to dpkg for debs
                args = ["/usr/bin/dpkg", "-i", dest]
            } else {
                let msg = "Unknown resource type: \(resourceName)"
                logmsg(msg)
                completion?(false, msg)
                return
            }

            var cArgs = args.map { strdup($0) }
            cArgs.append(nil)
            defer { cArgs.forEach { if let ptr = $0 { free(ptr) } } }

            let result = cArgs.withUnsafeMutableBufferPointer { argv in
                posix_spawn(&pid, args[0], nil, nil, argv.baseAddress, environ)
            }

            if result == 0 {
                let msg = "Launched installer \(args.joined(separator: " ")) (pid \(pid))."
                logmsg(msg)
                completion?(true, msg)
            } else {
                let msg = String(format: "Installer launch failed: posix_spawn returned %d.", result)
                logmsg(msg)
                completion?(false, msg)
            }
            return
        }

        // No jbctl: if resource is .deb try dpkg, otherwise instruct user
        if resourceName.lowercased().hasSuffix(".deb") {
            var pid: pid_t = 0
            let args = ["/usr/bin/dpkg", "-i", dest]
            var cArgs = args.map { strdup($0) }
            cArgs.append(nil)
            defer { cArgs.forEach { if let ptr = $0 { free(ptr) } } }

            let result = cArgs.withUnsafeMutableBufferPointer { argv in
                posix_spawn(&pid, args[0], nil, nil, argv.baseAddress, environ)
            }
            if result == 0 {
                let msg = "Launched dpkg install for \(dest) (pid \(pid))."
                logmsg(msg)
                completion?(true, msg)
            } else {
                let msg = String(format: "dpkg launch failed: posix_spawn returned %d.", result)
                logmsg(msg)
                completion?(false, msg)
            }
            return
        }

        let msg = "No suitable installer found on device. Copied resource to \(dest) — install it manually or ensure jbctl/TrollStore exists."
        logmsg(msg)
        completion?(false, msg)
    }

    func launchFridaServer(completion: ((Bool, String) -> Void)? = nil) {
        if !dsready {
            let message = "Frida launch failed: kernel exploit is not ready. Run the exploit first."
            logmsg(message)
            completion?(false, message)
            return
        }

        refreshFridaSupport()
        guard let path = fridaHelperPath else {
            let message = "Frida helper not found. Place frida-server in one of the supported paths."
            logmsg(message)
            completion?(false, message)
            return
        }

        var pid: pid_t = 0
        let args = [path, "--no-pause"]
        var cArgs = args.map { strdup($0) }
        cArgs.append(nil)
        defer { cArgs.forEach { if let ptr = $0 { free(ptr) } } }

        let result = cArgs.withUnsafeMutableBufferPointer { argv in
            posix_spawn(&pid, path, nil, nil, argv.baseAddress, environ)
        }

        if result == 0 {
            fridaProcessID = pid
            fridaRunning = true
            let message = "Launched Frida server at \(path) (pid \(pid))."
            logmsg(message)
            completion?(true, message)
        } else {
            let message = String(format: "Frida launch failed: posix_spawn returned %d.", result)
            logmsg(message)
            completion?(false, message)
        }
    }

    func stopFridaServer(completion: ((Bool, String) -> Void)? = nil) {
        guard fridaProcessID > 0 else {
            let message = "Frida stop failed: no tracked frida process."
            logmsg(message)
            completion?(false, message)
            return
        }

        if terminateProcess(pid: fridaProcessID) {
            let message = "Stopped Frida server (pid \(fridaProcessID))."
            fridaProcessID = 0
            fridaRunning = false
            logmsg(message)
            completion?(true, message)
        } else {
            let message = "Failed to stop Frida server (pid \(fridaProcessID))."
            fridaProcessID = 0
            fridaRunning = false
            logmsg(message)
            completion?(false, message)
        }
    }

    func launchSSHServer(completion: ((Bool, String) -> Void)? = nil) {
        if !dsready {
            let message = "SSH launch failed: kernel exploit is not ready. Run the exploit first."
            logmsg(message)
            completion?(false, message)
            return
        }

        refreshSSHSupport()
        guard let path = sshHelperPath else {
            let message = "SSH helper not found. Place sshd or dropbear in one of the supported paths."
            logmsg(message)
            completion?(false, message)
            return
        }

        var pid: pid_t = 0
        let name = (path as NSString).lastPathComponent.lowercased()
        let args: [String]
        if name.contains("dropbear") {
            args = [path, "-F", "-R"]
        } else if name.contains("sshd") {
            var sshArgs = [path, "-D"]
            let configPath = "/var/mobile/Media/lara_tools/sshd_config"
            if FileManager.default.isExecutableFile(atPath: path) && FileManager.default.fileExists(atPath: configPath) {
                sshArgs.append(contentsOf: ["-f", configPath])
            }
            args = sshArgs
        } else {
            args = [path]
        }

        var cArgs = args.map { strdup($0) }
        cArgs.append(nil)
        defer { cArgs.forEach { if let ptr = $0 { free(ptr) } } }

        let result = cArgs.withUnsafeMutableBufferPointer { argv in
            posix_spawn(&pid, path, nil, nil, argv.baseAddress, environ)
        }

        if result == 0 {
            sshProcessID = pid
            sshRunning = true
            let message = "Launched SSH server at \(path) (pid \(pid))."
            logmsg(message)
            completion?(true, message)
        } else {
            let message = String(format: "SSH launch failed: posix_spawn returned %d.", result)
            logmsg(message)
            completion?(false, message)
        }
    }

    func stopSSHServer(completion: ((Bool, String) -> Void)? = nil) {
        guard sshProcessID > 0 else {
            let message = "SSH stop failed: no tracked ssh process."
            logmsg(message)
            completion?(false, message)
            return
        }

        if terminateProcess(pid: sshProcessID) {
            let message = "Stopped SSH server (pid \(sshProcessID))."
            sshProcessID = 0
            sshRunning = false
            logmsg(message)
            completion?(true, message)
        } else {
            let message = "Failed to stop SSH server (pid \(sshProcessID))."
            sshProcessID = 0
            sshRunning = false
            logmsg(message)
            completion?(false, message)
        }
    }

    /// Lightweight stub for app decryption workflow.
    /// This function intentionally does not perform any decryption.
    /// It checks for a user-provided helper binary and logs guidance.
    func appDecrypt(bundleID: String, completion: ((Bool) -> Void)? = nil) {
        guard dsready else {
            logmsg("appDecrypt: exploit not ready. Run exploit first.")
            completion?(false)
            return
        }

        let helperPath = "/var/mobile/Media/lara_tools/app_decrypt"
        if FileManager.default.fileExists(atPath: helperPath) {
            logmsg("appDecrypt: found helper at \(helperPath). Place a compatible decrypt tool there. lara will not execute arbitrary binaries automatically.")
            completion?(true)
        } else {
            logmsg("appDecrypt: helper not found at \(helperPath). Place your tool in Files -> On My iPhone -> lara_tools -> app_decrypt")
            completion?(false)
        }
    }

    @discardableResult
    func apfsown(path: String, uid: UInt32, gid: UInt32) -> Bool {
        if !isapfs(path) {
            print("\(path) is apfs!")
        }
        
        let result = path.withCString { cPath in
            apfs_own(cPath, uid_t(uid), gid_t(gid))
        }
        
        if result != 0 {
            print("failed to chown \(path)")
            return false
        }
        
        print("changed owner of \(path) to \(uid):\(gid)!")
        return true
    }
    
    #if !DISABLE_REMOTECALL
    func rcinit(process: String, migbypass: Bool = false, completion: ((Bool) -> Void)? = nil) {
        guard dsready, !rcready else {
            completion?(false)
            return
        }
        
        rcrunning = true
        rcLastError = nil
        logmsg("initializing remote call on \(process)...")
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.sbProc = RemoteCall(process: process, useMigFilterBypass: migbypass)
            
            DispatchQueue.main.async {
                guard let self = self else { return }
                let success = self.sbProc != nil
                if success {
                    self.logmsg("remote call initialized on \(process)")
                    self.rcLastError = nil
                    self.rcrunning = false
                    self.rcready = true
                } else {
                    self.logmsg("remote call init failed on \(process)")
                    let error = RemoteCall.lastInitError()
                    self.rcLastError = error
                    if let error, !error.isEmpty {
                        self.logmsg("remote call init failed on \(process): \(error)")
                    } else {
                        self.logmsg("remote call init failed on \(process)")
                    }
                    self.rcrunning = false
                }
                completion?(success)
            }
        }
    }
    
    func rcinitDaemon(serviceName: String, framework: String? = nil, process: String, migbypass: Bool = false, completion: ((RemoteCall?) -> Void)? = nil) {
        guard dsready, let sbProc else {
            completion?(nil)
            return
        }
        
        rcrunning = true
        logmsg("initializing remote call on \(process)...")
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            if process.withCString({ proc_find_by_name($0) == 0 }) {
                wake_up_daemon(sbProc, serviceName, framework)
                sleep(1) // give the daemon some time to start up
            }
            
            let proc = RemoteCall(process: process, useMigFilterBypass: migbypass)
            completion?(proc)
            
            DispatchQueue.main.async {
                guard let self = self else { return }
                let success = proc != nil
                if success {
                    self.logmsg("remote call initialized on \(process)")
                    self.rcrunning = false
                } else {
                    let error = RemoteCall.lastInitError()
                    if let error, !error.isEmpty {
                        self.logmsg("remote call init failed on \(process): \(error)")
                    } else {
                        self.logmsg("remote call init failed on \(process)")
                    }
                    self.rcrunning = false
                }
            }
        }
    }
    
    func rcdestroy(completion: (() -> Void)? = nil) {
        guard rcready else { return }
        
        logmsg("destroying remote call session...")
        rcready = false
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.sbProc?.destroy()
            
            DispatchQueue.main.async {
                self?.logmsg("remote call session destroyed")
                completion?()
            }
        }
    }
    
    //  params:
    //  - name: function to call
    //  - args: up to 8 args in registers (x0-x7) and extra args passed to stack pointer
    //  - timeout: timeout in ms
    //  ret: return value from rc
    func rccall(name: String, args: [UInt64] = [], timeout: Int32 = 100) -> UInt64 {
        guard rcready else { return 0 }
        let RTLD_DEFAULT = UnsafeMutableRawPointer(bitPattern: -2)
        let ptr = dlsym(RTLD_DEFAULT, name)
        var argsCopy = args
        return name.withCString { (cName: UnsafePointer<CChar>) -> UInt64 in
            UInt64(argsCopy.withUnsafeMutableBufferPointer { buffer in
                sbProc?.doStable(
                    withTimeout: timeout,
                    functionName: UnsafeMutablePointer(mutating: cName),
                    functionPointer: ptr,
                    args: buffer.baseAddress,
                    argCount: UInt(args.count)
                ) ?? 0
            })
        }
    }
    #endif
    
    
}
