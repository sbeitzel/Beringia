//
//  EditHistorySheetWindowController.swift
//  Mastonaut
//
//  Created by Sören Kuklau on 07.01.23.
//  Copyright © 2023 Bruno Philipe. All rights reserved.
//

import Cocoa
import CoreTootin
import MastodonKit
import os

class EditHistoryViewController: NSViewController, BaseColumnViewController, SidebarPresentable,
    NSTableViewDataSource, NSTableViewDelegate
{
    private var logger: Logger?

    var currentFocusRegion: NSRect?

    func activateKeyboardNavigation(preferredFocusRegion: NSRect?)
    {
        guard tableView.selectedRowIndexes.isEmpty,
              let statusHistory,
              statusHistory.isEmpty == false
        else
        {
            return
        }

        tableView.selectFirstVisibleRow()
    }

    init(statusId: String, status: Status?, edits: [StatusEdit]?)
    {
        self.statusId = statusId
        self.status = status
        self.statusHistory = edits?.reversed()

        super.init(nibName: "EditHistorySheetWindowController", bundle: .main)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder)
    {
        fatalError("init(coder:) has not been implemented")
    }

    func containerWindowOcclusionStateDidChange(_ occlusionState: NSWindow.OcclusionState) {}

    var mainResponder: NSResponder
    {
        return tableView
    }

    var sidebarModelValue: SidebarModel
    {
        return SidebarMode.edits(statusId: statusId, status: status, edits: statusHistory)
    }

    var client: MastodonKit.ClientType?
    {
        didSet { fetchIfNeeded() }
    }

    var titleMode: SidebarTitleMode
    {
        return .title(🔠("Edits"))
    }

    @IBOutlet var highlightDifferences: NSButton!
    @IBOutlet private(set) var tableView: NSTableView!

    private let statusId: String
    private var fetchTask: Task<Void, Never>?

    var status: Status?
    var statusHistory: [StatusEdit]? = []

    enum CellViewIdentifiers
    {
        static let editedStatus = NSUserInterfaceItemIdentifier("editedStatus")
    }

    override func viewDidLoad()
    {
        super.viewDidLoad()

        logger = Logger(subsystemType: self)

        tableView.register(NSNib(nibNamed: "EditedStatusTableCellView", bundle: .main),
                           forIdentifier: CellViewIdentifiers.editedStatus)
    }

    deinit
    {
        fetchTask?.cancel()
    }

    /// When restored from the navigation history, only the status ID is known.
    private func fetchIfNeeded()
    {
        guard status == nil || statusHistory == nil, let client else { return }

        fetchTask?.cancel()
        fetchTask = Task
        { @MainActor [weak self, statusId] in
            do
            {
                let status = try await client.run(Statuses.status(id: statusId)).value
                let edits = try await client.run(Statuses.history(id: statusId)).value

                guard let self, !Task.isCancelled else { return }

                self.status = status
                self.statusHistory = edits.reversed()

                if self.isViewLoaded
                {
                    self.tableView.reloadData()
                }
            }
            catch
            {
                guard !Task.isCancelled else { return }
                self?.logger?.error("Could not fetch edit history: \(error)")
            }
        }
    }

    // MARK: - Table View Data Source

    func numberOfRows(in tableView: NSTableView) -> Int
    {
        guard let statusHistory else { return 0 }

        return statusHistory.count
    }

    @IBAction func toggleHighlightDifferences(_ sender: NSButton)
    {
        tableView.reloadData()
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView?
    {
        let _cellView = tableView.makeView(withIdentifier: CellViewIdentifiers.editedStatus, owner: nil)

        guard let cellView = _cellView as? EditedStatusTableCellView,
              let status,
              let statusHistory,
              let authorizedAccountProvider = view.window?.windowController as? AuthorizedAccountProviding,
              let activeInstance = authorizedAccountProvider.currentInstance,
              statusHistory.count > row
        else
        {
            logger!.warning("could not prepare view")

            return view
        }

        let currentEdit = statusHistory[row]
        let previousEdit = (highlightDifferences.state == .on && row < statusHistory.count - 1) ? statusHistory[row + 1] : nil

        cellView.set(forStatus: status, displayedStatusEdit: currentEdit, previousStatusEdit: previousEdit, activeInstance: activeInstance)

        return cellView
    }
}
