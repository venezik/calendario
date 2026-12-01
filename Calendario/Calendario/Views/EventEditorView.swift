//
//  EventEditorView.swift
//  Calendario
//

import SwiftUI

struct EventEditorView: View {
    let calendar: SharedCalendar

    @EnvironmentObject private var session: SessionStore
    @StateObject private var viewModel: EventEditorViewModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var titleFocused: Bool

    init(event: CalendarEvent, isNew: Bool, calendar: SharedCalendar) {
        self.calendar = calendar
        _viewModel = StateObject(wrappedValue: EventEditorViewModel(event: event, isNew: isNew))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Title", text: $viewModel.draft.title)
                        .font(.title3.weight(.semibold))
                        .focused($titleFocused)
                    HStack {
                        Image(systemName: "mappin.and.ellipse").foregroundStyle(Theme.accent)
                        TextField("Location", text: $viewModel.draft.location,
                                  prompt: Text("Location (a city shows the forecast)"))
                    }
                }
                .nightRow()

                Section {
                    Toggle("All day", isOn: $viewModel.draft.isAllDay.animation())
                    DatePicker("Starts", selection: $viewModel.draft.start,
                               displayedComponents: viewModel.draft.isAllDay ? .date : [.date, .hourAndMinute])
                    DatePicker("Ends", selection: $viewModel.draft.end, in: viewModel.draft.start...,
                               displayedComponents: viewModel.draft.isAllDay ? .date : [.date, .hourAndMinute])
                }
                .nightRow()

                Section("Status") {
                    Picker("Status", selection: $viewModel.draft.status) {
                        ForEach(CalendarEvent.Status.allCases) { status in
                            Text(status.title).tag(status)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                Section {
                    ForEach(calendar.sortedMembers, id: \.id) { entry in
                        Button {
                            viewModel.toggleAssignee(entry.id)
                        } label: {
                            HStack(spacing: 12) {
                                AvatarView(name: entry.member.name, size: 30)
                                Text(entry.member.name).foregroundStyle(.white)
                                Spacer()
                                Image(systemName: viewModel.draft.assigneeIds.contains(entry.id) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(viewModel.draft.assigneeIds.contains(entry.id) ? Theme.accent : Theme.secondaryText)
                                    .font(.title3)
                            }
                        }
                        .accessibilityAddTraits(viewModel.draft.assigneeIds.contains(entry.id) ? .isSelected : [])
                    }
                } header: {
                    Text("Assignees")
                } footer: {
                    if calendar.memberIds.count == 1 {
                        Text("Invite people to this calendar to assign events to them.")
                    }
                }
                .nightRow()

                Section("Checklist") {
                    ForEach($viewModel.draft.checklist) { $item in
                        HStack(spacing: 12) {
                            Button {
                                item.isDone.toggle()
                            } label: {
                                Image(systemName: item.isDone ? "checkmark.square.fill" : "square")
                                    .foregroundStyle(item.isDone ? Theme.accent : Theme.secondaryText)
                                    .font(.title3)
                            }
                            .buttonStyle(.plain)
                            TextField("Item", text: $item.title)
                        }
                    }
                    .onDelete(perform: viewModel.removeChecklistItems)

                    HStack(spacing: 12) {
                        Image(systemName: "plus.square.dashed")
                            .foregroundStyle(Theme.secondaryText)
                            .font(.title3)
                        TextField("Add an item", text: $viewModel.newChecklistItem)
                            .submitLabel(.done)
                            .onSubmit(viewModel.addChecklistItem)
                    }
                }
                .nightRow()

                Section("Notes") {
                    TextField("Add notes", text: $viewModel.draft.notes, axis: .vertical)
                        .lineLimit(3...8)
                }
                .nightRow()

                if let error = viewModel.errorMessage {
                    Section {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(CalendarColor.coral.color)
                    }
                    .nightRow()
                }
            }
            .nightListBackground()
            .navigationTitle(viewModel.isNew ? "New event" : "Edit event")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if viewModel.isSaving {
                        ProgressView()
                    } else {
                        Button(viewModel.isNew ? "Add" : "Save") {
                            Task {
                                if await viewModel.save(repository: session.repository) { dismiss() }
                            }
                        }
                        .fontWeight(.semibold)
                        .disabled(!viewModel.canSave)
                    }
                }
            }
            .onChange(of: viewModel.draft.start) { oldStart, _ in
                viewModel.startChanged(from: oldStart)
            }
            .onAppear {
                if viewModel.isNew { titleFocused = true }
            }
        }
        .interactiveDismissDisabled(viewModel.isSaving)
    }
}
