pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    readonly property string _scriptPath: Qt.resolvedUrl("../bin/atoll-chat.py").toString().replace("file://", "")

    readonly property var availableModels: [
        { id: "groq:openai/gpt-oss-120b", label: "GPT-OSS 120B", provider: "Groq" },
        { id: "groq:openai/gpt-oss-20b",  label: "GPT-OSS 20B",  provider: "Groq" },
        { id: "groq:qwen/qwen3.8-27b",    label: "Qwen 3.8 27B", provider: "Groq" },
        { id: "gemini:gemini-3-flash-preview", label: "Gemini Flash", provider: "Google" }
    ]

    property string selectedModel: "groq:openai/gpt-oss-120b"
    property bool isStreaming: false
    property string lastError: ""
    property int _activeIndex: -1
    property string _streamBuffer: ""
    property int _nextId: 1

    property ListModel messages: ListModel { id: chatModel }

    readonly property string currentModelLabel: {
        for (var i = 0; i < availableModels.length; i++) {
            if (availableModels[i].id === selectedModel) return availableModels[i].label;
        }
        return "GPT-OSS 120B";
    }

    function cycleModel() {
        var idx = 0;
        for (var i = 0; i < availableModels.length; i++) {
            if (availableModels[i].id === selectedModel) {
                idx = (i + 1) % availableModels.length;
                break;
            }
        }
        selectedModel = availableModels[idx].id;
    }

    function sendMessage(rawText) {
        var text = String(rawText || "").trim();
        if (text === "" || isStreaming) return;

        lastError = "";
        chatModel.append({
            msgId: _nextId++,
            role: "user",
            text: text,
            model: "",
            streaming: false,
            isError: false
        });

        // Build history (last 16 non-error messages for fast context)
        var history = [];
        var start = Math.max(0, chatModel.count - 16);
        for (var i = start; i < chatModel.count; i++) {
            var item = chatModel.get(i);
            if (!item.isError && item.text !== "") {
                history.push({ role: item.role, content: item.text });
            }
        }

        _activeIndex = chatModel.count;
        _streamBuffer = "";
        chatModel.append({
            msgId: _nextId++,
            role: "assistant",
            text: "",
            model: currentModelLabel,
            streaming: true,
            isError: false
        });

        isStreaming = true;
        var payload = JSON.stringify({
            model: selectedModel,
            messages: history
        });
        chatProc.command = ["python3", root._scriptPath, "--payload", payload];
        chatProc.running = true;
    }

    function stopStreaming() {
        if (chatProc.running) {
            chatProc.running = false;
        }
        _finishStream();
    }

    function clearChat() {
        if (isStreaming) stopStreaming();
        chatModel.clear();
        lastError = "";
        _activeIndex = -1;
        _streamBuffer = "";
    }

    function copyText(txt) {
        var s = String(txt || "");
        if (s === "") return;
        copyProc.command = ["wl-copy", s];
        copyProc.running = true;
    }

    function _finishStream() {
        if (_activeIndex >= 0 && _activeIndex < chatModel.count) {
            chatModel.setProperty(_activeIndex, "streaming", false);
        }
        isStreaming = false;
        _activeIndex = -1;
    }

    property Process copyProc: Process {
        running: false
    }

    property Process chatProc: Process {
        running: false
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: line => {
                var trimmed = String(line || "").trim();
                if (trimmed === "") return;
                try {
                    var ev = JSON.parse(trimmed);
                    if (ev.type === "delta" && ev.text !== undefined) {
                        root._streamBuffer += ev.text;
                        if (root._activeIndex >= 0 && root._activeIndex < chatModel.count) {
                            chatModel.setProperty(root._activeIndex, "text", root._streamBuffer);
                        }
                    } else if (ev.type === "error") {
                        root.lastError = String(ev.message || "Request failed");
                        if (root._activeIndex >= 0 && root._activeIndex < chatModel.count) {
                            if (root._streamBuffer === "") {
                                chatModel.setProperty(root._activeIndex, "text", root.lastError);
                                chatModel.setProperty(root._activeIndex, "isError", true);
                            }
                        }
                        root._finishStream();
                    } else if (ev.type === "done") {
                        root._finishStream();
                    }
                } catch (e) {
                    // Ignore partial non-JSON lines
                }
            }
        }
        stderr: SplitParser {
            splitMarker: "\n"
            onRead: errLine => {
                var s = String(errLine || "").trim();
                if (s !== "" && root.isStreaming && root._streamBuffer === "") {
                    root.lastError = s;
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (root.isStreaming) {
                if (root._streamBuffer === "" && root.lastError !== "" && root._activeIndex >= 0 && root._activeIndex < chatModel.count) {
                    chatModel.setProperty(root._activeIndex, "text", root.lastError);
                    chatModel.setProperty(root._activeIndex, "isError", true);
                }
                root._finishStream();
            }
        }
    }
}
