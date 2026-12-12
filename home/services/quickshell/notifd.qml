//@ pragma UseQApplication
//@ pragma DropExpensiveFonts
import qs.notifications
import Quickshell
import qs.utils

// Notification daemon: owns the D-Bus name, the popup overlay and the client socket.
ShellRoot {
    // One window on the preferred monitor, rebuilt whenever that monitor
    // changes or reconnects: a window whose screen disappears is destroyed and
    // never comes back by itself.
    Variants {
        model: Config.preferredMonitor ? [Config.preferredMonitor] : []

        NotificationOverlay {
            property var modelData
        }
    }
}
