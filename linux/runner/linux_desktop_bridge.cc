#include "linux_desktop_bridge.h"

#include <gio/gio.h>
#include <glib.h>

namespace {

constexpr char kChannelName[] = "enjoy_player/linux_desktop";
constexpr char kScreenSaverBusName[] = "org.freedesktop.ScreenSaver";
constexpr char kScreenSaverObjectPath[] = "/org/freedesktop/ScreenSaver";
constexpr char kScreenSaverInterface[] = "org.freedesktop.ScreenSaver";

constexpr char kMprisBusName[] = "org.mpris.MediaPlayer2.enjoy_player";
constexpr char kMprisObjectPath[] = "/org/mpris/MediaPlayer2";
constexpr char kMprisRootInterface[] = "org.mpris.MediaPlayer2";
constexpr char kMprisPlayerInterface[] = "org.mpris.MediaPlayer2.Player";
constexpr char kPropertiesInterface[] = "org.freedesktop.DBus.Properties";
constexpr char kNoTrackPath[] = "/org/mpris/MediaPlayer2/TrackList/NoTrack";

constexpr char kMprisIntrospectionXml[] =
    "<node>"
    "  <interface name='org.mpris.MediaPlayer2'>"
    "    <method name='Raise'/>"
    "    <method name='Quit'/>"
    "    <property name='CanQuit' type='b' access='read'/>"
    "    <property name='CanRaise' type='b' access='read'/>"
    "    <property name='HasTrackList' type='b' access='read'/>"
    "    <property name='Identity' type='s' access='read'/>"
    "    <property name='DesktopEntry' type='s' access='read'/>"
    "    <property name='SupportedUriSchemes' type='as' access='read'/>"
    "    <property name='SupportedMimeTypes' type='as' access='read'/>"
    "  </interface>"
    "  <interface name='org.mpris.MediaPlayer2.Player'>"
    "    <method name='Next'/>"
    "    <method name='Previous'/>"
    "    <method name='Pause'/>"
    "    <method name='PlayPause'/>"
    "    <method name='Stop'/>"
    "    <method name='Play'/>"
    "    <property name='PlaybackStatus' type='s' access='read'/>"
    "    <property name='Metadata' type='a{sv}' access='read'/>"
    "    <property name='CanGoNext' type='b' access='read'/>"
    "    <property name='CanGoPrevious' type='b' access='read'/>"
    "    <property name='CanPlay' type='b' access='read'/>"
    "    <property name='CanPause' type='b' access='read'/>"
    "    <property name='CanSeek' type='b' access='read'/>"
    "    <property name='CanControl' type='b' access='read'/>"
    "  </interface>"
    "</node>";

}  // namespace

struct _LinuxDesktopBridge {
  gint ref_count;
  gboolean disposed;
  FlMethodChannel* channel;
  GWeakRef window_ref;
  GDBusConnection* connection;
  GDBusNodeInfo* introspection_data;
  guint root_registration_id;
  guint player_registration_id;
  guint bus_owner_id;

  gboolean desired_inhibit;
  gboolean inhibit_pending;
  guint32 inhibit_cookie;

  gchar* status;
  gchar* title;
  gchar* media_id;
  gint64 duration_us;
  gchar* art_url;
  gboolean can_navigate;
};

static LinuxDesktopBridge* bridge_ref(LinuxDesktopBridge* bridge) {
  g_atomic_int_inc(&bridge->ref_count);
  return bridge;
}

static void bridge_unref(LinuxDesktopBridge* bridge) {
  if (bridge == nullptr) {
    return;
  }
  if (!g_atomic_int_dec_and_test(&bridge->ref_count)) {
    return;
  }
  g_clear_object(&bridge->channel);
  g_clear_object(&bridge->connection);
  g_clear_pointer(&bridge->introspection_data, g_dbus_node_info_unref);
  g_weak_ref_clear(&bridge->window_ref);
  g_free(bridge->status);
  g_free(bridge->title);
  g_free(bridge->media_id);
  g_free(bridge->art_url);
  g_free(bridge);
}

static gboolean ensure_session_bus(LinuxDesktopBridge* bridge) {
  if (bridge->disposed) {
    return FALSE;
  }
  if (bridge->connection != nullptr) {
    return !g_dbus_connection_is_closed(bridge->connection);
  }
  g_autoptr(GError) error = nullptr;
  bridge->connection = g_bus_get_sync(G_BUS_TYPE_SESSION, nullptr, &error);
  if (bridge->connection == nullptr) {
    g_debug("linux_desktop_bridge: session bus unavailable: %s",
            error != nullptr ? error->message : "unknown");
    return FALSE;
  }
  return TRUE;
}

static void send_uninhibit_async(GDBusConnection* connection, guint32 cookie) {
  if (connection == nullptr || cookie == 0 ||
      g_dbus_connection_is_closed(connection)) {
    return;
  }
  g_dbus_connection_call(
      connection, kScreenSaverBusName, kScreenSaverObjectPath,
      kScreenSaverInterface, "UnInhibit", g_variant_new("(u)", cookie), nullptr,
      G_DBUS_CALL_FLAGS_NONE, 1000, nullptr, nullptr, nullptr);
}

static void on_inhibit_reply(GObject* source_object,
                             GAsyncResult* res,
                             gpointer user_data) {
  LinuxDesktopBridge* bridge = static_cast<LinuxDesktopBridge*>(user_data);
  GDBusConnection* conn = G_DBUS_CONNECTION(source_object);
  g_autoptr(GError) error = nullptr;
  g_autoptr(GVariant) result =
      g_dbus_connection_call_finish(conn, res, &error);
  bridge->inhibit_pending = FALSE;

  if (result == nullptr) {
    g_debug("linux_desktop_bridge: ScreenSaver.Inhibit failed: %s",
            error != nullptr ? error->message : "unknown");
    bridge_unref(bridge);
    return;
  }

  guint32 cookie = 0;
  g_variant_get(result, "(u)", &cookie);
  if (bridge->disposed || !bridge->desired_inhibit) {
    send_uninhibit_async(conn, cookie);
  } else {
    bridge->inhibit_cookie = cookie;
  }
  bridge_unref(bridge);
}

static void apply_idle_inhibit(LinuxDesktopBridge* bridge,
                               gboolean inhibit,
                               const gchar* reason) {
  bridge->desired_inhibit = inhibit;
  if (!ensure_session_bus(bridge)) {
    return;
  }
  if (inhibit) {
    if (bridge->inhibit_cookie != 0 || bridge->inhibit_pending) {
      return;
    }
    bridge->inhibit_pending = TRUE;
    const gchar* effective_reason =
        (reason != nullptr && reason[0] != '\0') ? reason : "Playing video";
    g_dbus_connection_call(
        bridge->connection, kScreenSaverBusName, kScreenSaverObjectPath,
        kScreenSaverInterface, "Inhibit",
        g_variant_new("(ss)", "Enjoy Player", effective_reason),
        G_VARIANT_TYPE("(u)"), G_DBUS_CALL_FLAGS_NONE, 1000, nullptr,
        on_inhibit_reply, bridge_ref(bridge));
  } else if (bridge->inhibit_cookie != 0) {
    guint32 cookie = bridge->inhibit_cookie;
    bridge->inhibit_cookie = 0;
    send_uninhibit_async(bridge->connection, cookie);
  }
}

static gchar* build_track_object_path(const gchar* media_id) {
  if (media_id == nullptr || media_id[0] == '\0') {
    return g_strdup(kNoTrackPath);
  }
  GString* out = g_string_new("/ai/enjoy/player/track/");
  for (const gchar* p = media_id; *p != '\0'; ++p) {
    gchar c = *p;
    if (g_ascii_isalnum(c) || c == '_') {
      g_string_append_c(out, c);
    } else {
      g_string_append_printf(out, "_%02x", static_cast<unsigned char>(c));
    }
  }
  return g_string_free(out, FALSE);
}

static GVariant* build_mpris_metadata_variant(LinuxDesktopBridge* bridge) {
  GVariantBuilder builder;
  g_variant_builder_init(&builder, G_VARIANT_TYPE("a{sv}"));

  gboolean stopped = g_strcmp0(bridge->status, "Stopped") == 0;
  g_autofree gchar* track_path =
      stopped ? g_strdup(kNoTrackPath)
              : build_track_object_path(bridge->media_id);
  g_variant_builder_add(&builder, "{sv}", "mpris:trackid",
                        g_variant_new_object_path(track_path));

  if (!stopped) {
    if (bridge->title != nullptr && bridge->title[0] != '\0') {
      g_variant_builder_add(&builder, "{sv}", "xesam:title",
                            g_variant_new_string(bridge->title));
    }
    if (bridge->duration_us > 0) {
      g_variant_builder_add(&builder, "{sv}", "mpris:length",
                            g_variant_new_int64(bridge->duration_us));
    }
    if (bridge->art_url != nullptr && bridge->art_url[0] != '\0') {
      g_variant_builder_add(&builder, "{sv}", "mpris:artUrl",
                            g_variant_new_string(bridge->art_url));
    }
  }

  return g_variant_builder_end(&builder);
}

static gboolean mpris_has_media(LinuxDesktopBridge* bridge) {
  return g_strcmp0(bridge->status, "Stopped") != 0;
}

static gboolean mpris_can_navigate(LinuxDesktopBridge* bridge) {
  return mpris_has_media(bridge) && bridge->can_navigate;
}

static void emit_mpris_properties_changed(LinuxDesktopBridge* bridge) {
  if (bridge->disposed || bridge->connection == nullptr ||
      bridge->player_registration_id == 0 ||
      g_dbus_connection_is_closed(bridge->connection)) {
    return;
  }

  GVariantBuilder changed;
  g_variant_builder_init(&changed, G_VARIANT_TYPE("a{sv}"));
  g_variant_builder_add(
      &changed, "{sv}", "PlaybackStatus",
      g_variant_new_string(bridge->status != nullptr ? bridge->status
                                                     : "Stopped"));
  g_variant_builder_add(&changed, "{sv}", "Metadata",
                        build_mpris_metadata_variant(bridge));
  g_variant_builder_add(&changed, "{sv}", "CanPlay",
                        g_variant_new_boolean(mpris_has_media(bridge)));
  g_variant_builder_add(&changed, "{sv}", "CanPause",
                        g_variant_new_boolean(mpris_has_media(bridge)));
  g_variant_builder_add(&changed, "{sv}", "CanGoNext",
                        g_variant_new_boolean(mpris_can_navigate(bridge)));
  g_variant_builder_add(&changed, "{sv}", "CanGoPrevious",
                        g_variant_new_boolean(mpris_can_navigate(bridge)));

  GVariantBuilder invalidated;
  g_variant_builder_init(&invalidated, G_VARIANT_TYPE("as"));

  g_autoptr(GError) error = nullptr;
  g_dbus_connection_emit_signal(
      bridge->connection, nullptr, kMprisObjectPath, kPropertiesInterface,
      "PropertiesChanged",
      g_variant_new("(s@a{sv}@as)", kMprisPlayerInterface,
                    g_variant_builder_end(&changed),
                    g_variant_builder_end(&invalidated)),
      &error);
}

static void invoke_mpris_command(LinuxDesktopBridge* bridge,
                                 const gchar* command) {
  if (bridge->disposed || bridge->channel == nullptr) {
    return;
  }
  g_autoptr(FlValue) arg = fl_value_new_string(command);
  fl_method_channel_invoke_method(bridge->channel, "mprisCommand", arg, nullptr,
                                  nullptr, nullptr);
}

static void on_mpris_root_method_call(GDBusConnection* connection,
                                      const gchar* sender,
                                      const gchar* object_path,
                                      const gchar* interface_name,
                                      const gchar* method_name,
                                      GVariant* parameters,
                                      GDBusMethodInvocation* invocation,
                                      gpointer user_data) {
  LinuxDesktopBridge* bridge = static_cast<LinuxDesktopBridge*>(user_data);
  if (g_strcmp0(method_name, "Raise") == 0) {
    GtkWindow* win =
        static_cast<GtkWindow*>(g_weak_ref_get(&bridge->window_ref));
    if (!bridge->disposed && win != nullptr && GTK_IS_WINDOW(win)) {
      gtk_window_present(win);
    }
    g_clear_object(&win);
    g_dbus_method_invocation_return_value(invocation, nullptr);
    return;
  }
  if (g_strcmp0(method_name, "Quit") == 0) {
    g_dbus_method_invocation_return_value(invocation, nullptr);
    return;
  }
  g_dbus_method_invocation_return_dbus_error(
      invocation, "org.freedesktop.DBus.Error.UnknownMethod",
      "Unknown MPRIS root method");
}

static GVariant* on_mpris_root_get_property(GDBusConnection* connection,
                                            const gchar* sender,
                                            const gchar* object_path,
                                            const gchar* interface_name,
                                            const gchar* property_name,
                                            GError** error,
                                            gpointer user_data) {
  if (g_strcmp0(property_name, "CanQuit") == 0) {
    return g_variant_new_boolean(FALSE);
  }
  if (g_strcmp0(property_name, "CanRaise") == 0) {
    return g_variant_new_boolean(TRUE);
  }
  if (g_strcmp0(property_name, "HasTrackList") == 0) {
    return g_variant_new_boolean(FALSE);
  }
  if (g_strcmp0(property_name, "Identity") == 0) {
    return g_variant_new_string("Enjoy Player");
  }
  if (g_strcmp0(property_name, "DesktopEntry") == 0) {
    return g_variant_new_string("enjoy-player");
  }
  if (g_strcmp0(property_name, "SupportedUriSchemes") == 0) {
    GVariantBuilder b;
    g_variant_builder_init(&b, G_VARIANT_TYPE("as"));
    g_variant_builder_add(&b, "s", "enjoyplayer");
    return g_variant_builder_end(&b);
  }
  if (g_strcmp0(property_name, "SupportedMimeTypes") == 0) {
    GVariantBuilder b;
    g_variant_builder_init(&b, G_VARIANT_TYPE("as"));
    return g_variant_builder_end(&b);
  }
  return nullptr;
}

static void on_mpris_player_method_call(GDBusConnection* connection,
                                        const gchar* sender,
                                        const gchar* object_path,
                                        const gchar* interface_name,
                                        const gchar* method_name,
                                        GVariant* parameters,
                                        GDBusMethodInvocation* invocation,
                                        gpointer user_data) {
  LinuxDesktopBridge* bridge = static_cast<LinuxDesktopBridge*>(user_data);
  if (g_strcmp0(method_name, "Play") == 0) {
    invoke_mpris_command(bridge, "play");
  } else if (g_strcmp0(method_name, "Pause") == 0) {
    invoke_mpris_command(bridge, "pause");
  } else if (g_strcmp0(method_name, "PlayPause") == 0) {
    invoke_mpris_command(bridge, "playPause");
  } else if (g_strcmp0(method_name, "Stop") == 0) {
    invoke_mpris_command(bridge, "stop");
  } else if (g_strcmp0(method_name, "Next") == 0) {
    invoke_mpris_command(bridge, "next");
  } else if (g_strcmp0(method_name, "Previous") == 0) {
    invoke_mpris_command(bridge, "previous");
  } else {
    g_dbus_method_invocation_return_dbus_error(
        invocation, "org.freedesktop.DBus.Error.UnknownMethod",
        "Unknown MPRIS player method");
    return;
  }
  g_dbus_method_invocation_return_value(invocation, nullptr);
}

static GVariant* on_mpris_player_get_property(GDBusConnection* connection,
                                              const gchar* sender,
                                              const gchar* object_path,
                                              const gchar* interface_name,
                                              const gchar* property_name,
                                              GError** error,
                                              gpointer user_data) {
  LinuxDesktopBridge* bridge = static_cast<LinuxDesktopBridge*>(user_data);
  if (g_strcmp0(property_name, "PlaybackStatus") == 0) {
    return g_variant_new_string(bridge->status != nullptr ? bridge->status
                                                          : "Stopped");
  }
  if (g_strcmp0(property_name, "Metadata") == 0) {
    return build_mpris_metadata_variant(bridge);
  }
  if (g_strcmp0(property_name, "CanGoNext") == 0) {
    return g_variant_new_boolean(mpris_can_navigate(bridge));
  }
  if (g_strcmp0(property_name, "CanGoPrevious") == 0) {
    return g_variant_new_boolean(mpris_can_navigate(bridge));
  }
  if (g_strcmp0(property_name, "CanPlay") == 0) {
    return g_variant_new_boolean(mpris_has_media(bridge));
  }
  if (g_strcmp0(property_name, "CanPause") == 0) {
    return g_variant_new_boolean(mpris_has_media(bridge));
  }
  if (g_strcmp0(property_name, "CanSeek") == 0) {
    return g_variant_new_boolean(FALSE);
  }
  if (g_strcmp0(property_name, "CanControl") == 0) {
    return g_variant_new_boolean(TRUE);
  }
  return nullptr;
}

static const GDBusInterfaceVTable kMprisRootVTable = {
    on_mpris_root_method_call,
    on_mpris_root_get_property,
    nullptr,
    {nullptr},
};

static const GDBusInterfaceVTable kMprisPlayerVTable = {
    on_mpris_player_method_call,
    on_mpris_player_get_property,
    nullptr,
    {nullptr},
};

static void setup_mpris(LinuxDesktopBridge* bridge) {
  if (!ensure_session_bus(bridge)) {
    return;
  }
  g_autoptr(GError) error = nullptr;
  bridge->introspection_data =
      g_dbus_node_info_new_for_xml(kMprisIntrospectionXml, &error);
  if (bridge->introspection_data == nullptr) {
    g_warning("linux_desktop_bridge: MPRIS introspection parse failed: %s",
              error != nullptr ? error->message : "unknown");
    return;
  }

  GDBusInterfaceInfo* root_iface = g_dbus_node_info_lookup_interface(
      bridge->introspection_data, kMprisRootInterface);
  GDBusInterfaceInfo* player_iface = g_dbus_node_info_lookup_interface(
      bridge->introspection_data, kMprisPlayerInterface);

  if (root_iface != nullptr) {
    bridge->root_registration_id = g_dbus_connection_register_object(
        bridge->connection, kMprisObjectPath, root_iface, &kMprisRootVTable,
        bridge, nullptr, &error);
    if (bridge->root_registration_id == 0) {
      g_warning("linux_desktop_bridge: MPRIS root register failed: %s",
                error != nullptr ? error->message : "unknown");
      g_clear_error(&error);
    }
  }

  if (player_iface != nullptr) {
    bridge->player_registration_id = g_dbus_connection_register_object(
        bridge->connection, kMprisObjectPath, player_iface,
        &kMprisPlayerVTable, bridge, nullptr, &error);
    if (bridge->player_registration_id == 0) {
      g_warning("linux_desktop_bridge: MPRIS player register failed: %s",
                error != nullptr ? error->message : "unknown");
      g_clear_error(&error);
    }
  }

  bridge->bus_owner_id = g_bus_own_name_on_connection(
      bridge->connection, kMprisBusName, G_BUS_NAME_OWNER_FLAGS_NONE, nullptr,
      nullptr, nullptr, nullptr);
}

static const gchar* lookup_string(FlValue* map, const gchar* key) {
  FlValue* val = fl_value_lookup_string(map, key);
  if (val != nullptr && fl_value_get_type(val) == FL_VALUE_TYPE_STRING) {
    return fl_value_get_string(val);
  }
  return nullptr;
}

static gboolean lookup_bool(FlValue* map,
                            const gchar* key,
                            gboolean fallback) {
  FlValue* val = fl_value_lookup_string(map, key);
  if (val != nullptr && fl_value_get_type(val) == FL_VALUE_TYPE_BOOL) {
    return fl_value_get_bool(val);
  }
  return fallback;
}

static gint64 lookup_int64(FlValue* map, const gchar* key, gint64 fallback) {
  FlValue* val = fl_value_lookup_string(map, key);
  if (val != nullptr && fl_value_get_type(val) == FL_VALUE_TYPE_INT) {
    return fl_value_get_int(val);
  }
  return fallback;
}

static void on_method_call(FlMethodChannel* channel,
                           FlMethodCall* method_call,
                           gpointer user_data) {
  LinuxDesktopBridge* bridge = static_cast<LinuxDesktopBridge*>(user_data);
  const gchar* method = fl_method_call_get_name(method_call);
  FlValue* args = fl_method_call_get_args(method_call);

  if (g_strcmp0(method, "setIdleInhibit") == 0 &&
      args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_MAP) {
    gboolean inhibit = lookup_bool(args, "inhibit", FALSE);
    const gchar* reason = lookup_string(args, "reason");
    apply_idle_inhibit(bridge, inhibit, reason);
    g_autoptr(FlMethodResponse) response =
        FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
    fl_method_call_respond(method_call, response, nullptr);
    return;
  }

  if (g_strcmp0(method, "updateMpris") == 0 &&
      args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_MAP) {
    const gchar* status = lookup_string(args, "status");
    const gchar* title = lookup_string(args, "title");
    const gchar* media_id = lookup_string(args, "mediaId");
    const gchar* art_url = lookup_string(args, "artUrl");
    gint64 duration_us = lookup_int64(args, "durationUs", 0);
    gboolean can_navigate = lookup_bool(args, "canNavigate", FALSE);

    g_free(bridge->status);
    g_free(bridge->title);
    g_free(bridge->media_id);
    g_free(bridge->art_url);

    bridge->status = g_strdup(status != nullptr ? status : "Stopped");
    bridge->title = g_strdup(title != nullptr ? title : "");
    bridge->media_id = g_strdup(media_id != nullptr ? media_id : "");
    bridge->art_url = g_strdup(art_url != nullptr ? art_url : "");
    bridge->duration_us = duration_us;
    bridge->can_navigate = can_navigate;

    emit_mpris_properties_changed(bridge);

    g_autoptr(FlMethodResponse) response =
        FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
    fl_method_call_respond(method_call, response, nullptr);
    return;
  }

  g_autoptr(FlMethodResponse) response =
      FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  fl_method_call_respond(method_call, response, nullptr);
}

LinuxDesktopBridge* linux_desktop_bridge_new(FlBinaryMessenger* messenger,
                                             GtkWindow* window) {
  LinuxDesktopBridge* bridge = g_new0(LinuxDesktopBridge, 1);
  bridge->ref_count = 1;
  bridge->disposed = FALSE;
  g_weak_ref_init(&bridge->window_ref, window);
  bridge->status = g_strdup("Stopped");
  bridge->title = g_strdup("");
  bridge->media_id = g_strdup("");
  bridge->art_url = g_strdup("");

  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  bridge->channel =
      fl_method_channel_new(messenger, kChannelName, FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(bridge->channel, on_method_call,
                                            bridge, nullptr);

  setup_mpris(bridge);
  return bridge;
}

void linux_desktop_bridge_dispose(LinuxDesktopBridge* bridge) {
  if (bridge == nullptr || bridge->disposed) {
    return;
  }
  bridge->disposed = TRUE;
  bridge->desired_inhibit = FALSE;
  g_weak_ref_set(&bridge->window_ref, nullptr);

  if (bridge->channel != nullptr) {
    fl_method_channel_set_method_call_handler(bridge->channel, nullptr, nullptr,
                                              nullptr);
  }

  if (bridge->connection != nullptr &&
      !g_dbus_connection_is_closed(bridge->connection)) {
    if (bridge->inhibit_cookie != 0) {
      guint32 cookie = bridge->inhibit_cookie;
      bridge->inhibit_cookie = 0;
      g_autoptr(GError) error = nullptr;
      g_autoptr(GVariant) reply = g_dbus_connection_call_sync(
          bridge->connection, kScreenSaverBusName, kScreenSaverObjectPath,
          kScreenSaverInterface, "UnInhibit", g_variant_new("(u)", cookie),
          nullptr, G_DBUS_CALL_FLAGS_NONE, 300, nullptr, &error);
    }
    if (bridge->root_registration_id != 0) {
      g_dbus_connection_unregister_object(bridge->connection,
                                          bridge->root_registration_id);
      bridge->root_registration_id = 0;
    }
    if (bridge->player_registration_id != 0) {
      g_dbus_connection_unregister_object(bridge->connection,
                                          bridge->player_registration_id);
      bridge->player_registration_id = 0;
    }
  }

  if (bridge->bus_owner_id != 0) {
    g_bus_unown_name(bridge->bus_owner_id);
    bridge->bus_owner_id = 0;
  }

  bridge_unref(bridge);
}
