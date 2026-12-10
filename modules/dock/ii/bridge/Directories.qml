pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import QtCore
import Quickshell
import stage.modules.common as StageDirs

/**
 * The ii dock's paths.
 *
 * The stage's own path service is extended with the handful of locations the
 * dock's services need (todo, reminders, sports cache, the recorder and the
 * localsend installer); everything shared reads through it. The dock's own
 * helpers (the localsend bridge, the browser and AI-usage scripts) live in
 * its vendored scripts directory, and its assets in its vendored assets
 * directory, so nothing depends on the upstream's install layout.
 */
Singleton {
    id: root

    function cleanPath(p) {
        return String(p || "").replace(/^file:\/\//, "");
    }

    readonly property string home: cleanPath(StageDirs.Directories.home)
    readonly property string config: cleanPath(StageDirs.Directories.config)
    readonly property string state: cleanPath(StageDirs.Directories.state)
    readonly property string cache: cleanPath(StageDirs.Directories.cache)
    readonly property string genericCache: cleanPath(StageDirs.Directories.genericCache)
    readonly property string documents: cleanPath(StageDirs.Directories.documents)
    readonly property string pictures: cleanPath(StageDirs.Directories.pictures)
    readonly property string videos: cleanPath(StageDirs.Directories.videos)
    readonly property string downloads: cleanPath(StandardPaths.standardLocations(StandardPaths.DownloadLocation)[0] || home + "/Downloads")
    readonly property string shellConfig: cleanPath(StageDirs.Directories.shellConfig)
    readonly property string shellConfigPath: cleanPath(StageDirs.Directories.shellConfigPath)

    // The dock's vendored helper tree and asset tree, inside the shell.
    readonly property string dockDir: Quickshell.shellPath("modules/dock/ii")
    readonly property string scriptPath: dockDir + "/scripts"
    readonly property string assetsPath: dockDir + "/assets"

    // Per-service state files under the shared state dir.
    readonly property string todoPath: state + "/ryoku/todo.json"
    readonly property string todoDoneHistoryPath: state + "/ryoku/todo_done.json"
    readonly property string remindersPath: state + "/ryoku/reminders.json"
    readonly property string reminderAttachmentsDir: state + "/ryoku/reminder_attachments"
    readonly property string appStats: state + "/ryoku/app_stats"
    readonly property string sportsCachePath: state + "/ryoku/sports.json"
    readonly property string coverArt: cache + "/ryoku/media/coverart"
    readonly property string screenshotTemp: `/tmp/quickshell-${root.username}/media/screenshot`
    readonly property string localSendDownloadPath: downloads + "/localsend"

    // Paths still read by the copied shared pages and notes services.
    readonly property string generatedMaterialThemePath: StageDirs.Directories.generatedMaterialThemePath
    readonly property string customThemes: StageDirs.Directories.customThemes
    readonly property string defaultThemes: StageDirs.Directories.defaultThemes
    readonly property string notesPath: StageDirs.Directories.notesPath
    readonly property string noteSketchesDir: state + "/ryoku/note_sketches"
    readonly property string notesDir: StageDirs.Directories.notesDir
    readonly property string notesIndexPath: notesDir + "/index.json"
    readonly property string notesDocsDir: notesDir + "/docs"
    readonly property string notesAssetsDir: notesDir + "/assets"
    readonly property string notesLegacyBackupPath: notesPath + ".migrated"
    readonly property string notesLinkPreviewsCacheDir: cache + "/ryoku/link_previews"
    // Ryoku's recorder CLI: same verbs the tile uses (bare toggle,
    // --fullscreen, --region, --pause); it drives GPU Screen Recorder.
    readonly property string recordScriptPath: "ryoku-cmd-record"
    readonly property string wallpaperSwitchScriptPath: StageDirs.Directories.wallpaperSwitchScriptPath

    readonly property string username: Quickshell.env("USER") || ""
}
