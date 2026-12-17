#ifndef FLUTTER_LINUX_DESKTOP_BRIDGE_H_
#define FLUTTER_LINUX_DESKTOP_BRIDGE_H_

#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>

typedef struct _LinuxDesktopBridge LinuxDesktopBridge;

LinuxDesktopBridge* linux_desktop_bridge_new(FlBinaryMessenger* messenger,
                                             GtkWindow* window);

void linux_desktop_bridge_dispose(LinuxDesktopBridge* bridge);

#endif  // FLUTTER_LINUX_DESKTOP_BRIDGE_H_
