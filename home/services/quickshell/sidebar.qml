//@ pragma UseQApplication
//@ pragma DropExpensiveFonts
import qs.sidebar
import Quickshell
import qs.utils

ShellRoot {
    // One window on the preferred monitor, rebuilt whenever that monitor
    // changes or reconnects: a window whose screen disappears is destroyed and
    // never comes back by itself.
    Variants {
        model: Config.preferredMonitor ? [Config.preferredMonitor] : []

        Sidebar {
            property var modelData
        }
    }
}
