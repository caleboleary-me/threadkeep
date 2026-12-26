import SwiftUI
import AppKit
import Contacts
import UniformTypeIdentifiers

struct ExportRoot: View {
    @ObservedObject var model: ExportModel
    @Environment(\.colorScheme) private var scheme
    @FocusState private var searchFocus: Bool
    @LocalState private var hovered: String? = nil
    private var dark: Bool { scheme == .dark }
    private var theme: BrandPalette { BrandPalette(dark: dark) }
    var body: some View {
        Group {
            switch model.screen {
            case .welcome: welcome
            case .permissions: split(art: .permissions, left: true, compact: true) { permissions }
            case .loading: plain { status("Reading conversations…", "Finding local conversations and matching contact names.") { ProgressView().controlSize(.large).padding(.top, 16) }; footer }
            case .contacts: plain { picker; footer }
            case .options: split(art: .options, compact: true) { options }
            case .exporting: split(art: .progress) { exporting }
            case .complete: split(art: .complete, left: true) { complete }
            case .cancelled: plain { status("Export cancelled", "No incomplete archive was saved.") { EmptyView() }; footer }
            case .failed: plain { status("Couldn’t save the export", model.error) { Text("Your original messages have not been changed.").font(.caption).foregroundStyle(.secondary) }; footer }
            case .settings: plain { settings; footer }
            case .unavailable: plain { status("Messages unavailable", model.error.isEmpty ? "Make sure Messages is set up on this Mac and your conversations have synced." : model.error) { secondary("Open Settings", action: model.openDiskSettings) }; footer }
            }
        }
        .frame(minWidth: 720, idealWidth: 720, minHeight: 400, idealHeight: 400)
        .background(theme.window)
        .tint(theme.accent)
        .navigationTitle(model.title)
        .onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)){_ in if model.screen == .permissions {Task{await model.refreshPermissions()}}}
        .onReceive(Timer.publish(every:1,on:.main,in:.common).autoconnect()){_ in if model.screen == .permissions && !model.access {Task{await model.refreshPermissions()}}}
        .alert("Cancel export?",isPresented:$model.confirmCancel){Button("Keep Exporting",role:.cancel){};Button("Cancel Export",role:.destructive){model.cancelExport()}} message:{Text("The incomplete file will be removed. Your original messages are unchanged.")}
        .alert("Continue without Contacts?",isPresented:$model.contactsWarning){Button("Go Back",role:.cancel){};Button("Continue"){model.load()}} message:{Text("You can still export conversations using phone numbers and email addresses instead of saved names.")}
    }
    private func plain<V: View>(@ViewBuilder _ content: () -> V) -> some View {
        VStack(spacing: 12, content: content).frame(maxWidth: 472, maxHeight: .infinity).padding(.vertical, 16).padding(.horizontal, 24).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    private func split<V: View>(art: IllustrationKind, left: Bool = false, compact: Bool = false, @ViewBuilder content: () -> V) -> some View {
        HStack(spacing: compact ? 24 : 28) {
            if left { illustration(art, compact: compact) }
            VStack(alignment: .leading, spacing: 12) { content(); footer }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if !left { illustration(art, compact: compact) }
        }.padding(.horizontal, 20).padding(.vertical, 12)
    }
    private func illustration(_ kind: IllustrationKind, compact: Bool = false) -> some View {
        EditorialIllustration(kind: kind, name: model.selected?.name ?? "Jamie Park", count: kind == .complete ? model.result?.count ?? 0 : model.selected?.count ?? 12_480, format: kind == .complete ? model.result?.format ?? .csv : model.options.format, messagesAccess: model.access, contactsAccess: model.contactAccess, progress: model.progressTotal == 0 ? nil : Double(model.progressCount)/Double(model.progressTotal), filename: model.result?.url.lastPathComponent, compact: compact)
            .frame(width: compact ? 188 : 326).frame(maxHeight: .infinity)
            .accessibilityHidden(true)
    }
    private func heading(_ title: String, _ subtitle: String, large: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: large ? 38 : 30, weight: .semibold)).tracking(large ? -1.3 : -0.8).fixedSize(horizontal: false, vertical: true)
            Text(subtitle).font(.system(size: large ? 15 : 14)).foregroundStyle(theme.muted).fixedSize(horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private func top<V: View>(_ title: String, _ subtitle: String, @ViewBuilder content: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 14) { heading(title, subtitle); content(); Spacer(minLength: 0) }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
    private func card<V: View>(@ViewBuilder _ content: () -> V) -> some View {
        content().padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.card, in: RoundedRectangle(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(theme.border) }
    }
    private func status<V: View>(_ title: String, _ subtitle: String, @ViewBuilder content: () -> V) -> some View {
        VStack(spacing: 12) {
            Spacer(minLength: 8)
            Text(title).font(.system(size: 34, weight: .semibold)).tracking(-1).multilineTextAlignment(.center)
            Text(subtitle).font(.system(size: 14)).foregroundStyle(theme.muted).multilineTextAlignment(.center)
            content()
            Spacer(minLength: 8)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    private var welcome: some View {
        HStack(spacing: 28) {
            VStack(alignment: .leading, spacing: 14) {
                heading("Keep your conversations.", "Export your iMessage and SMS history into a file you can keep, read or share.", large: true)
                Button("Get Started", action: model.begin).buttonStyle(BrandButton(primary: true, minWidth: 150)).keyboardShortcut(.defaultAction).padding(.top, 10)
                Text("Private, read-only and entirely on your Mac.").font(.system(size: 12)).foregroundStyle(theme.muted)
            }.frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 16)
            illustration(.welcome)
        }.padding(.horizontal, 20).padding(.vertical, 12)
    }
    private var permissions: some View {
        top(model.access ? "You’re ready to export" : "Allow access", model.access ? "Messages access is enabled. Contacts can be skipped." : "Threadkeep needs permission to read your message history.") {
            permissionCard("Full Disk Access", "Required to read the Messages database on this Mac.", granted: model.access, buttonLabel: "Open Settings", action: model.openDiskSettings)
            permissionCard("Contacts", "Optional. Match phone numbers and emails to names.", granted: model.contactAccess, buttonLabel: model.requestingContacts ? "Requesting…" : "Allow Access", action: model.requestContacts)
            HStack {
                Text("After enabling access, return here or reopen the app.").font(.caption).foregroundStyle(theme.muted)
                Spacer(); Button("Check Again"){ Task { await model.refreshPermissions() } }.buttonStyle(.plain).foregroundStyle(theme.accent)
            }
        }
    }
    private func permissionCard(_ name: String, _ description: String, granted: Bool, buttonLabel: String, action: @escaping () -> Void) -> some View {
        card { HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) { Text(name).font(.system(size: 14, weight: .semibold)); Text(description).font(.caption).foregroundStyle(theme.muted).fixedSize(horizontal: false, vertical: true) }
            Spacer(minLength: 0)
            if granted { Label("Granted", systemImage: "checkmark.circle.fill").font(.system(size: 12, weight: .medium)).foregroundStyle(theme.accent).padding(.vertical, 7) }
            else { secondary(buttonLabel, action: action).disabled(model.requestingContacts && name == "Contacts") }
        } }
    }
    private var picker: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading("Choose a conversation", "Select the contact whose messages you want to export.")
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(theme.muted)
                TextField("Search contacts", text: $model.search).textFieldStyle(.plain).focused($searchFocus)
                if !model.search.isEmpty { Button { model.search = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(theme.muted) }.buttonStyle(.plain).accessibilityLabel("Clear search") }
            }.padding(.horizontal, 10).frame(height: 32).background(theme.field, in: RoundedRectangle(cornerRadius: 8))
                .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(searchFocus ? theme.accent : theme.border, lineWidth: searchFocus ? 1.5 : 1) }
            if model.filtered.isEmpty {
                VStack(spacing: 6) { Spacer(); Text(model.people.isEmpty ? "No conversations yet" : "No matching contacts").font(.headline)
                    Text(model.people.isEmpty ? "When messages are stored locally they will appear here." : "Try a different name, number or email.").font(.caption).foregroundStyle(theme.muted)
                    if model.people.isEmpty { secondary("Refresh", action: model.load) }; Spacer()
                }.frame(maxWidth: .infinity)
            } else {
                ScrollView { LazyVStack(spacing: 3) { ForEach(model.filtered) { contactRow($0) } } }.scrollIndicators(.automatic)
            }
            if !model.contactAccess { Text("Contact names are unavailable. Showing saved message addresses.").font(.caption2).foregroundStyle(theme.muted) }
        }.frame(maxHeight: .infinity)
            .onChange(of: model.search){ if !model.filtered.contains(where:{$0.id==model.selection}){model.selection=nil} }
            .onMoveCommand { direction in
                let rows=model.filtered;guard !rows.isEmpty else{return};let old=rows.firstIndex{$0.id==model.selection} ?? -1
                if direction == .down{model.selection=rows[min(rows.count-1,old+1)].id}else if direction == .up{model.selection=rows[max(0,old-1)].id}
            }
    }
    private func contactRow(_ person: Conversation) -> some View {
        let selected = model.selection == person.id
        return Button { model.choose(person) } label: {
            HStack(spacing: 10) {
                ZStack { Circle().fill(theme.avatar); Text(person.initials).font(.system(size: 11,weight: .semibold)).foregroundStyle(theme.accentText) }.frame(width: 28,height: 28)
                VStack(alignment: .leading, spacing: 2) { Text(person.name).font(.system(size: 13,weight: .medium)).lineLimit(1);Text(person.subtitle).font(.system(size: 11)).foregroundStyle(theme.muted).lineLimit(1) }
                Spacer(minLength: 8)
                Text(person.count.formatted()).font(.system(size: 12,weight: .medium)).monospacedDigit().foregroundStyle(selected ? theme.accentText : theme.muted).frame(minWidth: 56,alignment: .trailing)
            }.foregroundStyle(theme.ink).padding(.horizontal, 9).frame(height: 43)
                .background(selected ? theme.selected : hovered == person.id ? theme.hover : theme.field, in: RoundedRectangle(cornerRadius: 9)).contentShape(Rectangle())
        }.buttonStyle(.plain).onHover { hovered = $0 ? person.id : nil }
            .onTapGesture(count: 2) { model.choose(person); model.configure() }.accessibilityAddTraits(selected ? .isSelected : [])
    }
    private func menu<T: Hashable>(title: String, selected: Binding<T>, choices: [T], label: @escaping (T) -> String) -> some View {
        Menu {
            ForEach(choices, id: \.self) { item in Button { selected.wrappedValue = item } label: {
                if selected.wrappedValue == item { Label(label(item), systemImage: "checkmark") } else { Text(label(item)) }
            } }
        } label: {
            HStack { Text(label(selected.wrappedValue)).lineLimit(1); Spacer(); Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .semibold)) }
                .font(.system(size: 13)).foregroundStyle(theme.ink).padding(.horizontal, 10).frame(width: 160,height: 30)
                .background(theme.card,in: RoundedRectangle(cornerRadius: 8))
        }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().accessibilityLabel(title).accessibilityValue(label(selected.wrappedValue))
    }
    private func formatPicker(_ selection: Binding<ArchiveFormat>) -> some View { menu(title: "Format", selected: selection, choices: ArchiveFormat.allCases) { $0.rawValue } }
    private func rangePicker(_ selection: Binding<DateRange>,includeCustom: Bool = true) -> some View { menu(title: "Date range", selected: selection, choices: DateRange.allCases.filter { includeCustom || $0 != .custom }) { $0.rawValue } }
    private func fieldRow<V: View>(_ title: String, @ViewBuilder _ content: () -> V) -> some View { HStack { Text(title).font(.system(size: 13,weight: .medium)); Spacer();content() } }
    private func attachmentToggle(_ value: Binding<Bool>) -> some View {
        Toggle("Include attachment information", isOn: value).toggleStyle(BrandCheckbox())
    }
    private var options: some View {
        top("Export options", "Choose what to include in your archive.") {
            if let p = model.selected { card { VStack(alignment: .leading, spacing: 5) { Text(p.name).font(.system(size: 15,weight: .semibold)).lineLimit(1); Text("\(p.count.formatted()) messages · \(dateLabel(p.first)) – \(dateLabel(p.last))").font(.caption).foregroundStyle(theme.muted) } } }
            fieldRow("Format") { formatPicker($model.options.format) }
            fieldRow("Date range") { rangePicker($model.options.range) }
            if model.options.range == .custom {
                HStack { DatePicker("From",selection:$model.options.start,displayedComponents:.date);DatePicker("To",selection:$model.options.end,displayedComponents:.date) }.font(.caption)
                if !model.options.valid { Text("The start date must be on or before the end date.").font(.caption).foregroundStyle(.red) }
            } else { Text(model.options.range == .all ? "All messages stored locally on this Mac." : "Only messages inside the selected date range.").font(.caption).foregroundStyle(theme.muted) }
            VStack(alignment: .leading,spacing: 5) { attachmentToggle($model.options.attachments); Text("Actual media files are not included in this version.").font(.caption2).foregroundStyle(theme.muted) }
        }
    }
    private func dateLabel(_ date: Date?) -> String { date?.formatted(.dateTime.day().month(.abbreviated).year()) ?? "Unknown" }
    private var exporting: some View {
        VStack(alignment: .leading,spacing: 24) {
            Spacer()
            heading("Exporting messages…", "Writing \(model.selected?.name ?? "your contact")’s conversation to your \(model.options.format.rawValue) file.", large: true)
            VStack(spacing: 10) {
                if model.progressTotal > 0 {
                    ProgressView(value: Double(model.progressCount),total: Double(model.progressTotal)).tint(theme.accent)
                    HStack { Text("\(model.progressCount.formatted()) of \(model.progressTotal.formatted()) messages").foregroundStyle(theme.muted); Spacer();Text("\(Int(min(1,Double(model.progressCount)/Double(model.progressTotal))*100))%").monospacedDigit() }.font(.caption)
                } else { ProgressView().controlSize(.small); Text("Preparing archive…").font(.caption).foregroundStyle(theme.muted) }
            }
            Spacer()
        }
    }
    private var complete: some View {
        VStack(alignment: .leading, spacing: 22) {
            Spacer(minLength: 0)
            heading("Export complete", "Your archive has been saved successfully.", large: true)
            if let r = model.result { card { VStack(alignment:.leading,spacing: 8) {
                Text(r.url.lastPathComponent).font(.system(size: 14,weight: .semibold)).lineLimit(2)
                Text("\(r.count.formatted()) messages · \(r.format.rawValue) · \(ByteCountFormatter.string(fromByteCount:r.bytes,countStyle:.file))").font(.caption).foregroundStyle(theme.muted)
                if r.unreadable>0 { Text("\(r.unreadable) encoded messages could not be decoded; their records were retained.").font(.caption).foregroundStyle(.orange) }
                HStack(spacing: 8) { secondary("Open File",action:model.openFile);secondary("Show in Finder",action:model.revealFile) }
            } } }
            Spacer(minLength: 0)
        }
    }
    private var settings: some View {
        top("Preferences", "Choose the default behaviour for future exports.") {
            fieldRow("Default format"){formatPicker($model.defaultFormat)}
            fieldRow("Default date range"){rangePicker($model.defaultRange,includeCustom:false)}
            attachmentToggle($model.defaultAttachments)
            Divider().padding(.top,5)
            VStack(alignment:.leading,spacing: 8){Text("Privacy").font(.system(size:15,weight:.semibold));Text("All processing takes place on this Mac. No telemetry or accounts.").font(.caption).foregroundStyle(theme.muted);secondary("Manage Permissions"){model.screen = .permissions;Task{await model.refreshPermissions()}}}
        }
    }
    private func primary(_ title: String, disabled: Bool = false, action: @escaping () -> Void) -> some View { Button(title, action: action).buttonStyle(BrandButton(primary: true)).keyboardShortcut(.defaultAction).disabled(disabled) }
    private func secondary(_ title: String, action: @escaping () -> Void) -> some View { Button(title, action: action).buttonStyle(BrandButton(primary: false)) }
    @ViewBuilder private var footer: some View {
        HStack(spacing: 12) {
            switch model.screen {
            case .welcome: EmptyView()
            case .permissions: secondary("Back"){model.screen = .welcome};Spacer();primary("Continue",disabled:!model.access,action:model.finishPermissions)
            case .loading: Spacer();primary("Loading…",disabled:true){};Spacer()
            case .contacts: secondary("Settings",action:model.openSettings);Spacer();primary("Continue",disabled:model.selected==nil,action:model.configure)
            case .options: secondary("Back"){model.screen = .contacts};Spacer();primary("Export…",disabled:!model.options.valid,action:model.chooseDestination)
            case .exporting: secondary("Cancel"){model.confirmCancel=true};Spacer();primary("Exporting…",disabled:true){}
            case .complete: Spacer();primary("Export Another",action:model.newExport)
            case .cancelled: Spacer();primary("Try Again"){model.screen = .options};Spacer()
            case .failed: Spacer();secondary("Back"){model.screen = .options};primary("Try Again",action:model.chooseDestination);Spacer()
            case .settings: Spacer();primary("Done",action:model.closeSettings)
            case .unavailable: Spacer();secondary("Permissions"){model.screen = .permissions;Task{await model.refreshPermissions()}};primary("Retry",action:model.load);Spacer()
            }
        }.frame(height: 32)
    }
}
