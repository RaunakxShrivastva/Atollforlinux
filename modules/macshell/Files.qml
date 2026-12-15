// Finder and the video player, as the rest of the shell sees them. They are real apps now: Dolphin dressed as
// Finder (session/qt, macshell-kde-theme.sh) and VLC as itself, in the session's theme (macshell-vlc.sh). This is the one place the shell opens folders,
// plays movies and asks for files, so every part of it goes through here.
//
//   finder: open(path), chooseFiles(cb, label, start), chooseFolder(cb, label, start)
//   player: play(src[, title]), playYoutube(url[, title])
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root
    property var hub: null
    readonly property string home: Quickshell.env("HOME")
    readonly property string scripts: home + "/.config/hypr-macshell/scripts"

    // ── Finder ──
    function open(path) {
        var p = String(path || "").replace(/^file:\/\//, "");
        Quickshell.execDetached([scripts + "/macshell-finder.sh", p !== "" ? p : home]);
    }

    // file pickers: KDE's own dialog, which the MacShell session dresses like Finder's Open sheet
    property var pickCb: null
    function pick(args, cb) {
        pickCb = cb;
        picker.running = false;
        picker.command = ["kdialog"].concat(args);
        picker.running = true;
    }
    function chooseFiles(cb, label, start) {
        pickCb = cb;
        picker.running = false;
        picker.command = ["sh", "-c",
            "if command -v kdialog >/dev/null 2>&1; then "
            + "exec kdialog --title \"$1\" --multiple --separate-output --getopenfilename \"$2\"; "
            + "elif command -v zenity >/dev/null 2>&1; then "
            + "exec zenity --file-selection --multiple --separator='\\n' --title=\"$1\" --filename=\"$2/\"; "
            + "fi", "sh", label || "Open", start || home];
        picker.running = true;
    }
    function chooseFolder(cb, label, start) {
        pickCb = cb;
        picker.running = false;
        picker.command = ["sh", "-c",
            "if command -v kdialog >/dev/null 2>&1; then "
            + "exec kdialog --title \"$1\" --getexistingdirectory \"$2\"; "
            + "elif command -v zenity >/dev/null 2>&1; then "
            + "exec zenity --file-selection --directory --title=\"$1\" --filename=\"$2/\"; "
            + "fi", "sh", label || "Choose a Folder", start || home];
        picker.running = true;
    }
    Process {
        id: picker
        stdout: StdioCollector {
            onStreamFinished: {
                var list = text.split("\n").filter(function (x) { return x.trim() !== ""; });
                var cb = root.pickCb;
                root.pickCb = null;
                if (cb && list.length > 0) cb(list);
            }
        }
    }

    // ── VLC ──
    readonly property QtObject player: QtObject {
        function play(src, title) {
            var s = String(src || "");
            if (s === "") return;
            Quickshell.execDetached([root.scripts + "/macshell-vlc.sh", s]);
        }
        // a YouTube page: yt-dlp finds the stream (VLC's own YouTube script breaks whenever YouTube changes)
        function playYoutube(url, title) {
            Quickshell.execDetached(["sh", "-c",
                "u=$(yt-dlp -g -f 'b[height<=1080]/b' --no-playlist \"$1\" 2>/dev/null | head -1); "
                + "exec \"$3/macshell-vlc.sh\" \"${u:-$1}\" --meta-title=\"$2\"",
                "sh", String(url), String(title || "Video"), root.scripts]);
        }
    }
}
