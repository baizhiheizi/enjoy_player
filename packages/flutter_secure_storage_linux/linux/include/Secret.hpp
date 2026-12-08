#include "FHashTable.hpp"
#include "json.hpp"
#include <cstring>
#include <libsecret/secret.h>
#include <string>

#define secret_autofree _GLIB_CLEANUP(secret_cleanup_free)
static inline void secret_cleanup_free(gchar **p) { secret_password_free(*p); }

// Failures are reported by value; this backend must never `throw`.
//
// libflutter_linux_gtk.so exports its own `_Unwind_*` symbols, so a
// `__cxa_throw` from this plugin unwinds with the engine's bundled unwinder
// instead of libgcc's. The personality routine is consulted for the throwing
// frame only, never reaches a `catch` — not even one in the same function —
// and `__cxa_call_terminate` aborts the process ("terminate called after
// throwing an instance of 'LibsecretError'", then "terminate called
// recursively"). A keyring error therefore has to become a method-channel
// error response, never an exception.
class KeyringError {
  std::string m_code;
  std::string m_message;

  static const char *codeFromGError(const GError *error) {
    if (error == nullptr) {
      return "Libsecret error";
    }

    if (g_error_matches(error, SECRET_ERROR, SECRET_ERROR_IS_LOCKED)) {
      return "KeyringLocked";
    }

    if (g_error_matches(error, SECRET_ERROR, SECRET_ERROR_NO_SUCH_OBJECT)) {
      return "SecretNotFound";
    }

    return "Libsecret error";
  }

  static std::string messageWithContext(const char *context,
                                        const char *message) {
    if (message == nullptr) {
      return context == nullptr ? "Libsecret error" : context;
    }

    if (context == nullptr || context[0] == '\0') {
      return message;
    }

    std::string result(context);
    result += ": ";
    result += message;
    return result;
  }

public:
  bool ok() const { return m_code.empty(); }

  const char *code() const {
    return m_code.empty() ? "Libsecret error" : m_code.c_str();
  }

  const char *message() const { return m_message.c_str(); }

  void set(const char *code, const char *message) {
    m_code = code == nullptr ? "Libsecret error" : code;
    m_message = message == nullptr ? m_code : message;
  }

  void set(const char *context, const GError *error) {
    m_code = codeFromGError(error);
    m_message = messageWithContext(
        context, error == nullptr ? nullptr : error->message);
  }
};

class SecretStorage {
  FHashTable m_attributes;
  std::string label;
  SecretSchema the_schema;

  static bool isUnreadableBlob(const KeyringError &error) {
    return strcmp(error.code(), "KeyringSecretEmpty") == 0 ||
           strcmp(error.code(), "KeyringSecretUnreadable") == 0;
  }

public:
  const char *getLabel() { return label.c_str(); }
  void setLabel(const char *label) { this->label = label; }

  SecretStorage(const char *_label = "default") : label(_label) {
    // The schema name MUST NOT be `label.c_str()`. The plugin's static
    // SecretStorage is constructed with the short default label, so
    // `label.c_str()` points into the std::string's SSO buffer; the later
    // `setLabel(<application id>)` call then moves the string to the heap,
    // and libstdc++ overwrites the old SSO bytes with the string's capacity.
    // `the_schema.name` is read at every store/lookup afterwards and sees
    // that capacity byte as a 1-char "schema name" (e.g. "1" for a 49-char
    // `ai.enjoy.player.enjoy_player/FlutterSecureStorage` label), so items
    // are stored with a garbage `xdg:schema` attribute while lookups match
    // the same garbage within one process — but nothing survives a restart
    // cleanly and concurrent writers collide on the unfindable item
    // (gnome-keyring: "asked to register item … but it's already registered").
    // A string literal has static storage, so the name stays valid forever.
    // Still present in upstream 3.0.2.
    the_schema = {"default",
                  SECRET_SCHEMA_NONE,
                  {
                      {"account", SECRET_SCHEMA_ATTRIBUTE_STRING},
                  }};
  }

  void addAttribute(const char *key, const char *value) {
    m_attributes.insert(key, value);
  }

  bool addItem(const char *key, const char *value, KeyringError *error) {
    nlohmann::json root = nlohmann::json::object();
    KeyringError readError;
    if (!readFromKeyring(&root, &readError)) {
      // An item whose secret cannot be transferred (persistently empty) or
      // cannot be parsed is unrecoverable either way, so rebuild the blob
      // from scratch — the verified store below heals the item. Every other
      // read failure (locked keyring, no Secret Service) must not be turned
      // into a write: that would create a second item and orphan the
      // original one. Dart-side serialization guarantees no other operation
      // is touching the blob meanwhile.
      if (!isUnreadableBlob(readError)) {
        *error = readError;
        return false;
      }
    }
    root[key] = value;
    return storeToKeyring(root, error);
  }

  bool getItem(const char *key, std::string *out, KeyringError *error) {
    out->clear();
    nlohmann::json root;
    if (!readFromKeyring(&root, error)) {
      return false;
    }

    const auto value = root.find(key);
    if (value != root.end() && value->is_string()) {
      *out = value->get<std::string>();
    }
    return true;
  }

  bool deleteItem(const char *key, KeyringError *error) {
    nlohmann::json root;
    if (!readFromKeyring(&root, error)) {
      return false;
    }
    if (!root.is_object() || !root.contains(key)) {
      return true;
    }
    root.erase(key);
    return storeToKeyring(root, error);
  }

  bool deleteKeyring(KeyringError *error) {
    bool available = false;
    if (!warmupKeyring(&available, error)) {
      return false;
    }
    if (!available) {
      return true;
    }
    return this->storeToKeyring(nlohmann::json::object(), error);
  }

  bool storeToKeyring(const nlohmann::json &value, KeyringError *error) {
    // `error_handler_t::replace` keeps `dump()` from throwing on invalid
    // UTF-8; `parse()` below runs in no-throw mode for the same reason.
    const std::string output =
        value.dump(-1, ' ', false, nlohmann::json::error_handler_t::replace);
    for (int attempt = 0;; attempt++) {
      g_autoptr(GError) err = nullptr;
      bool result = secret_password_storev_sync(
          &the_schema, m_attributes.getGHashTable(), nullptr, label.c_str(),
          output.c_str(), nullptr, &err);

      if (err) {
        error->set("secret_password_storev_sync", err);
        return false;
      }

      // gnome-keyring can report a successful store while leaving the item's
      // secret EMPTY (observed together with daemon logs "asked to register
      // item … but it's already registered"): the next lookup returns a
      // non-NULL empty string. Verify the secret landed and retry a couple
      // of times before giving up.
      gchar *check = secret_password_lookupv_sync(
          &the_schema, m_attributes.getGHashTable(), nullptr, nullptr);
      const bool landed = check != NULL && strcmp(check, "") != 0;
      secret_password_free(check);
      if (landed) {
        return result;
      }
      if (attempt >= 2) {
        error->set(
            "KeyringSecretEmpty",
            "secret_password_storev_sync left the item's secret empty");
        return false;
      }
      g_usleep(30000); // 30ms
    }
  }

  bool readFromKeyring(nlohmann::json *out, KeyringError *error) {
    *out = nlohmann::json::object();

    bool available = false;
    if (!warmupKeyring(&available, error)) {
      return false;
    }
    if (!available) {
      return true;
    }

    // A NULL result without a GError is libsecret's documented outcome for
    // "no matching item": the fresh-profile state where nothing was ever
    // stored. Return the empty object immediately — on a first launch this
    // is the normal state.
    //
    // A non-NULL but EMPTY lookup result is different: the item exists with
    // an empty secret — a failed secret transfer, never a legitimate state
    // for this plugin (the blob is always a JSON object, at minimum "{}").
    // Retrying a few times rides out the transient window; if it persists,
    // report the failure instead of handing callers a phantom-empty blob
    // whose read-modify-write would wipe the keys that are actually stored.
    for (int attempt = 0;; attempt++) {
      g_autoptr(GError) err = nullptr;
      secret_autofree gchar *result = secret_password_lookupv_sync(
          &the_schema, m_attributes.getGHashTable(), nullptr, &err);

      if (err) {
        error->set("secret_password_lookupv_sync", err);
        return false;
      }
      if (result == NULL) {
        return true;
      }
      if (strcmp(result, "") != 0) {
        nlohmann::json parsed =
            nlohmann::json::parse(result, nullptr, /*allow_exceptions=*/false);
        if (parsed.is_discarded() || !parsed.is_object()) {
          error->set("KeyringSecretUnreadable",
                     "secret_password_lookupv_sync returned a blob that is "
                     "not a JSON object");
          return false;
        }
        *out = parsed;
        return true;
      }
      if (attempt >= 8) {
        error->set("KeyringSecretEmpty",
                   "secret_password_lookupv_sync keeps returning an empty "
                   "secret");
        return false;
      }
      g_usleep(25000); // 25ms
    }
  }

private:
  // Ensures the default keyring is accessible and distinguishes a locked
  // collection from other storage errors. A missing default collection is
  // the normal state of a fresh profile, not a locked keyring. Do not load
  // all collections here: some Secret Service backends fail when an
  // unrelated stale item exists in another collection.
  bool warmupKeyring(bool *available, KeyringError *error) {
    *available = false;
    g_autoptr(GError) err = nullptr;

    SecretService *service = secret_service_get_sync(
        SECRET_SERVICE_OPEN_SESSION, nullptr, &err);

    if (!service) {
      error->set("secret_service_get_sync", err);
      return false;
    }

    g_autoptr(GError) aliasError = nullptr;
    SecretCollection *collection = secret_collection_for_alias_sync(
        service, SECRET_COLLECTION_DEFAULT, SECRET_COLLECTION_NONE, nullptr,
        &aliasError);

    if (!collection) {
      const bool missingDefaultCollection = aliasError == nullptr;
      if (missingDefaultCollection) {
        g_autoptr(GError) searchError = nullptr;
        GList *matchingItems = secret_service_search_sync(
            service, &the_schema, m_attributes.getGHashTable(),
            SECRET_SEARCH_NONE, nullptr, &searchError);
        const bool hasMatchingItems = matchingItems != nullptr;
        if (matchingItems) {
          g_list_free_full(matchingItems, g_object_unref);
        }
        g_object_unref(service);

        // With no alias and no matching item this is a fresh profile. If data
        // exists elsewhere, fail closed before a write can create a second
        // default collection and orphan the original item.
        if (searchError) {
          error->set("secret_service_search_sync", searchError);
          return false;
        }
        if (hasMatchingItems) {
          error->set("KeyringLocked", "KeyringLocked");
          return false;
        }
        return true;
      }
      g_object_unref(service);
      error->set("secret_collection_for_alias_sync", aliasError);
      return false;
    }

    if (!secret_collection_get_locked(collection)) {
      g_object_unref(collection);
      g_object_unref(service);
      *available = true;
      return true;
    }

    GList *to_unlock = g_list_append(nullptr, collection);
    GList *unlocked_out = nullptr;
    gint n = secret_service_unlock_sync(service, to_unlock, nullptr,
                                        &unlocked_out, nullptr);
    g_list_free(to_unlock);
    if (unlocked_out) {
      g_list_free_full(unlocked_out, g_object_unref);
    }
    g_object_unref(collection);
    g_object_unref(service);

    if (n == 0) {
      error->set("KeyringLocked", "KeyringLocked");
      return false;
    }

    *available = true;
    return true;
  }
};
