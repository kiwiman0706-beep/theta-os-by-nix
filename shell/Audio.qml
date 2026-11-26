pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// 音量（PipeWire の既定の出力）
Singleton {
    id: root
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool ready: sink !== null && sink.audio !== null
    readonly property int volume: ready ? Math.round(sink.audio.volume * 100) : -1
    readonly property bool muted: ready && sink.audio.muted

    PwObjectTracker { objects: root.sink ? [root.sink] : [] }

    function step(d) {
        if (!ready) return;
        sink.audio.volume = Math.max(0, Math.min(1, sink.audio.volume + d));
    }
    function toggleMute() { if (ready) sink.audio.muted = !sink.audio.muted; }
}
