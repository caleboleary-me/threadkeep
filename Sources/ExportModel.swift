import SwiftUI
import AppKit
import Contacts
import UniformTypeIdentifiers

@MainActor final class ExportModel: ObservableObject {
    enum Screen: Equatable { case welcome, permissions, loading, contacts, options, exporting, complete, cancelled, failed, settings, unavailable }
    @Published var screen: Screen = .welcome
    @Published var access = false
    @Published var contactAccess = false
    @Published var requestingContacts = false
    @Published var people: [Conversation] = []
    @Published var selection: String?
    @Published var search = ""
    @Published var options = ExportOptions()
    @Published var progressCount = 0
    @Published var progressTotal = 0
    @Published var result: ExportResult?
    @Published var error = ""
    @Published var confirmCancel = false
    @Published var contactsWarning = false
    @Published var defaultFormat = ArchiveFormat.csv { didSet { UserDefaults.standard.set(defaultFormat.rawValue,forKey:"defaultFormat") } }
    @Published var defaultRange = DateRange.all { didSet { UserDefaults.standard.set(defaultRange.rawValue,forKey:"defaultRange") } }
    @Published var defaultAttachments = true { didSet { UserDefaults.standard.set(defaultAttachments,forKey:"defaultAttachments") } }
    private var loadTask: Task<Void,Never>?
    private var exportTask: Task<ExportResult,Error>?
    private var returnScreen: Screen = .contacts
    private var generation = UUID()
    var selected: Conversation? { people.first{$0.id == selection} }
    var filtered: [Conversation] { let q=search.trimmingCharacters(in:.whitespacesAndNewlines);return q.isEmpty ? people : people.filter{p in p.name.localizedCaseInsensitiveContains(q) || p.addresses.contains{$0.localizedCaseInsensitiveContains(q) || (!q.isEmpty && q.allSatisfy{ $0.isNumber || "+ -()".contains($0) } && MessageStore.canonical($0).contains(MessageStore.canonical(q)))}} }
    var title: String { screen == .permissions ? "Set Up Threadkeep" : screen == .settings ? "Settings" : "Threadkeep" }
    init(preview: Bool = false) {
        if preview { return }
        let d=UserDefaults.standard
        defaultFormat=ArchiveFormat(rawValue:d.string(forKey:"defaultFormat") ?? "") ?? .csv
        defaultRange=DateRange(rawValue:d.string(forKey:"defaultRange") ?? "") ?? .all
        defaultAttachments=d.object(forKey:"defaultAttachments") as? Bool ?? true
        contactAccess = CNContactStore.authorizationStatus(for:.contacts) == .authorized
        options=ExportOptions(format:defaultFormat,range:defaultRange,attachments:defaultAttachments)
        if d.bool(forKey:"didOnboard") {screen = .permissions;Task{await refreshPermissions(autoContinue:true)}}
    }
    func begin() {screen = .permissions;Task{await refreshPermissions()}}
    func refreshPermissions(autoContinue:Bool=false) async {
        contactAccess=CNContactStore.authorizationStatus(for:.contacts) == .authorized
        let ok=await Task.detached { MessageStore.checkAccess() }.value
        access=ok
        if autoContinue && ok && screen == .permissions { load() }
    }
    func openDiskSettings() { if let url=URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {NSWorkspace.shared.open(url)} }
    func requestContacts() {
        let status=CNContactStore.authorizationStatus(for:.contacts)
        if status == .denied || status == .restricted { if let url=URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Contacts") {NSWorkspace.shared.open(url)};return }
        requestingContacts=true
        CNContactStore().requestAccess(for:.contacts) { [weak self] granted,_ in Task{@MainActor in self?.requestingContacts=false;self?.contactAccess=granted} }
    }
    func finishPermissions() { guard access else {return};if !contactAccess {contactsWarning=true}else{load()} }
    func load() {
        UserDefaults.standard.set(true,forKey:"didOnboard")
        loadTask?.cancel();let token=UUID();generation=token;screen = .loading;selection=nil;search="";error=""
        let allowed=contactAccess
        loadTask=Task { [weak self] in
            let worker=Task.detached(priority:.userInitiated) { () throws -> ([Conversation], Bool) in
                var contacts=[ContactEntry](), failed=false
                if allowed { do {contacts=try MessageStore.contacts()} catch {failed=true} }
                return (try MessageStore.conversations(contacts:contacts),failed)
            }
            do { let (rows,failed)=try await worker.value;guard let self,self.generation==token else{return};self.people=rows;self.contactAccess=allowed && !failed;self.screen = .contacts }
            catch {guard let self,self.generation==token else{return};self.error=error.localizedDescription;self.screen = .unavailable;self.access=false}
        }
    }
    func choose(_ person:Conversation) {selection=person.id}
    func configure() {guard let person=selected else{return};options=ExportOptions(format:defaultFormat,range:defaultRange,start:person.first ?? Date(),end:person.last ?? Date(),attachments:defaultAttachments);screen = .options}
    func openSettings() {guard screen != .exporting else{return};returnScreen=screen;screen = .settings}
    func closeSettings() {screen=returnScreen}
    func newExport() {guard screen != .exporting else{return};result=nil;load()}
    func chooseDestination() {
        guard let person=selected,options.valid else{return}
        let panel=NSSavePanel();panel.title="Save Export";panel.prompt="Save";panel.nameFieldStringValue=MessageStore.fileName(person,format:options.format);panel.canCreateDirectories=true;panel.isExtensionHidden=false
        panel.allowedContentTypes=[options.format == .csv ? .commaSeparatedText : options.format == .html ? .html : .plainText]
        panel.allowsOtherFileTypes=false
        panel.directoryURL=FileManager.default.urls(for:.downloadsDirectory,in:.userDomainMask).first
        let config=options
        let completion: (NSApplication.ModalResponse)->Void = { [weak self] response in guard response == .OK,let target=panel.url,let self else{return};self.startExport(person:person,config:config,target:target) }
        if let window=NSApp.keyWindow {panel.beginSheetModal(for:window,completionHandler:completion)}else{panel.begin(completionHandler:completion)}
    }
    private func startExport(person:Conversation,config:ExportOptions,target:URL) {
        // Prevent ever placing output inside the Messages database or its attachment store.
        let protected=MessageStore.url.deletingLastPathComponent().resolvingSymlinksInPath().path
        let directory=target.deletingLastPathComponent().resolvingSymlinksInPath().path
        guard directory != protected && !directory.hasPrefix(protected+"/") else {error="Choose a location outside the Messages library.";screen = .failed;return}
        progressCount=0;progressTotal=0;screen = .exporting;result=nil;error=""
        let runID=UUID();generation=runID
        let task=Task.detached(priority:.userInitiated) { try MessageStore.export(person,options:config,destination:target) { [weak self] count,total in
            Task{@MainActor in guard let self,self.generation==runID,self.screen == .exporting else{return};self.progressCount=count;self.progressTotal=total}
        }}
        exportTask=task
        Task { [weak self] in
            do {let output=try await task.value;guard let self,self.generation==runID else{return};self.result=output;self.progressCount=output.count;self.progressTotal=output.count;self.screen = .complete}
            catch is CancellationError {guard let self,self.generation==runID else{return};self.screen = .cancelled}
            catch {guard let self,self.generation==runID else{return};self.error=error.localizedDescription;self.screen = .failed}
            self?.exportTask=nil
        }
    }
    func cancelExport() {exportTask?.cancel()}
    func openFile() {if let result {NSWorkspace.shared.open(result.url)}}
    func revealFile() {if let result {NSWorkspace.shared.activateFileViewerSelecting([result.url])}}
}
