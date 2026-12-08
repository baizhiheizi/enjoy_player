#include <gtest/gtest.h>
#include <memory>

#include "include/Secret.hpp"

namespace flutter_secure_storage_linux {
namespace test {

class SecretStorageTest : public ::testing::Test {
 protected:
  void SetUp() override {
    storage_ = std::make_unique<SecretStorage>("fss_native_test");
    storage_->addAttribute("account", "fss_native_test.secureStorage");
    KeyringError error;
    ASSERT_TRUE(storage_->deleteKeyring(&error)) << error.message();
  }

  void TearDown() override {
    KeyringError error;
    storage_->deleteKeyring(&error);
  }

  std::unique_ptr<SecretStorage> storage_;
};

// Validates that a string contains only valid UTF-8 sequences.
static bool isValidUtf8(const std::string& s) {
  const unsigned char* bytes = reinterpret_cast<const unsigned char*>(s.data());
  size_t i = 0;
  while (i < s.size()) {
    unsigned char c = bytes[i];
    size_t trailing = 0;
    if (c <= 0x7F) {
      ++i;
      continue;
    } else if ((c & 0xE0) == 0xC0) {
      trailing = 1;
    } else if ((c & 0xF0) == 0xE0) {
      trailing = 2;
    } else if ((c & 0xF8) == 0xF0) {
      trailing = 3;
    } else {
      return false;
    }
    ++i;
    for (size_t t = 0; t < trailing; ++t, ++i) {
      if (i >= s.size() || (bytes[i] & 0xC0) != 0x80) return false;
    }
  }
  return true;
}

TEST_F(SecretStorageTest, WriteAndReadRoundTrip) {
  KeyringError error;
  ASSERT_TRUE(storage_->addItem("key1", "value1", &error)) << error.message();
  std::string value;
  ASSERT_TRUE(storage_->getItem("key1", &value, &error)) << error.message();
  EXPECT_EQ(value, "value1");
}

TEST_F(SecretStorageTest, ReadMissingKeyReturnsEmpty) {
  KeyringError error;
  std::string value;
  ASSERT_TRUE(storage_->getItem("nonexistent", &value, &error))
      << error.message();
  EXPECT_EQ(value, "");
}

TEST_F(SecretStorageTest, OverwriteReturnsNewValue) {
  KeyringError error;
  ASSERT_TRUE(storage_->addItem("k", "first", &error)) << error.message();
  ASSERT_TRUE(storage_->addItem("k", "second", &error)) << error.message();
  std::string value;
  ASSERT_TRUE(storage_->getItem("k", &value, &error)) << error.message();
  EXPECT_EQ(value, "second");
}

TEST_F(SecretStorageTest, ContainsKeyTrueAfterWrite) {
  KeyringError error;
  ASSERT_TRUE(storage_->addItem("k", "v", &error)) << error.message();
  nlohmann::json data;
  ASSERT_TRUE(storage_->readFromKeyring(&data, &error)) << error.message();
  EXPECT_TRUE(data.contains("k"));
}

TEST_F(SecretStorageTest, ContainsKeyFalseForMissing) {
  KeyringError error;
  nlohmann::json data;
  ASSERT_TRUE(storage_->readFromKeyring(&data, &error)) << error.message();
  EXPECT_FALSE(data.contains("nonexistent"));
}

TEST_F(SecretStorageTest, DeleteRemovesKey) {
  KeyringError error;
  ASSERT_TRUE(storage_->addItem("k", "v", &error)) << error.message();
  ASSERT_TRUE(storage_->deleteItem("k", &error)) << error.message();
  std::string value;
  ASSERT_TRUE(storage_->getItem("k", &value, &error)) << error.message();
  EXPECT_EQ(value, "");
  nlohmann::json data;
  ASSERT_TRUE(storage_->readFromKeyring(&data, &error)) << error.message();
  EXPECT_FALSE(data.contains("k"));
}

TEST_F(SecretStorageTest, DeleteNonexistentIsNoOp) {
  KeyringError error;
  EXPECT_TRUE(storage_->deleteItem("never_written", &error))
      << error.message();
}

TEST_F(SecretStorageTest, DeleteAllClearsStorage) {
  KeyringError error;
  ASSERT_TRUE(storage_->addItem("a", "1", &error)) << error.message();
  ASSERT_TRUE(storage_->addItem("b", "2", &error)) << error.message();
  ASSERT_TRUE(storage_->deleteKeyring(&error)) << error.message();
  std::string value;
  ASSERT_TRUE(storage_->getItem("a", &value, &error)) << error.message();
  EXPECT_EQ(value, "");
  ASSERT_TRUE(storage_->getItem("b", &value, &error)) << error.message();
  EXPECT_EQ(value, "");
}

TEST_F(SecretStorageTest, ReadAllReturnsAllEntries) {
  KeyringError error;
  ASSERT_TRUE(storage_->addItem("k1", "v1", &error)) << error.message();
  ASSERT_TRUE(storage_->addItem("k2", "v2", &error)) << error.message();
  nlohmann::json data;
  ASSERT_TRUE(storage_->readFromKeyring(&data, &error)) << error.message();
  EXPECT_EQ(data["k1"], "v1");
  EXPECT_EQ(data["k2"], "v2");
}

// deleteKeyring() must persist "{}" not "null". Storing "null" causes
// readFromKeyring() to return a null JSON value, which is undefined to
// iterate and inconsistent across nlohmann versions.
TEST_F(SecretStorageTest, DeleteKeyringStoresEmptyObjectNotNull) {
  KeyringError error;
  ASSERT_TRUE(storage_->addItem("k", "v", &error)) << error.message();
  ASSERT_TRUE(storage_->deleteKeyring(&error)) << error.message();

  nlohmann::json data;
  ASSERT_TRUE(storage_->readFromKeyring(&data, &error)) << error.message();
  EXPECT_FALSE(data.is_null()) << "got: " << data.dump();
  EXPECT_TRUE(data.is_object());
  EXPECT_EQ(data.size(), 0u);
}

TEST_F(SecretStorageTest, IteratingItemsAfterDeleteKeyringIsEmptyAndSafe) {
  KeyringError error;
  ASSERT_TRUE(storage_->addItem("k", "v", &error)) << error.message();
  ASSERT_TRUE(storage_->deleteKeyring(&error)) << error.message();

  nlohmann::json data;
  ASSERT_TRUE(storage_->readFromKeyring(&data, &error)) << error.message();
  int count = 0;
  for (const auto& item : data.items()) {
    (void)item;
    ++count;
  }
  EXPECT_EQ(count, 0);
}

TEST_F(SecretStorageTest, WriteAndReadAfterDeleteKeyringIsCorrect) {
  KeyringError error;
  ASSERT_TRUE(storage_->addItem("before", "old", &error)) << error.message();
  ASSERT_TRUE(storage_->deleteKeyring(&error)) << error.message();

  ASSERT_TRUE(storage_->addItem("after", "new", &error)) << error.message();
  std::string value;
  ASSERT_TRUE(storage_->getItem("after", &value, &error)) << error.message();
  EXPECT_EQ(value, "new");
  ASSERT_TRUE(storage_->getItem("before", &value, &error)) << error.message();
  EXPECT_EQ(value, "");

  nlohmann::json data;
  ASSERT_TRUE(storage_->readFromKeyring(&data, &error)) << error.message();
  EXPECT_TRUE(data.is_object());
  EXPECT_EQ(data.size(), 1u) << "got: " << data.dump();
}

TEST_F(SecretStorageTest, StoredValuesAreValidUtf8) {
  KeyringError error;
  const std::string key = "utf8_key";
  const std::string value = "valid-utf8-\xC3\xA9-value";
  ASSERT_TRUE(storage_->addItem(key.c_str(), value.c_str(), &error))
      << error.message();

  std::string result;
  ASSERT_TRUE(storage_->getItem(key.c_str(), &result, &error))
      << error.message();
  EXPECT_EQ(result, value);
  EXPECT_TRUE(isValidUtf8(result));
  EXPECT_TRUE(isValidUtf8(key));
}

// Exercises the never-stored-item state of a first launch: no item exists
// for the account attribute, so the lookup reports "no matching item"
// instead of an empty blob. Unlike SecretStorageTest, the fixture never
// seeds "{}" and SetUp clears any leftover item from earlier runs so the
// NULL lookup path is exercised every time; TearDown only deletes keys (a
// deleteKeyring would create the very item whose absence these tests
// depend on).
const SecretSchema kFreshSchema = {
    "default",
    SECRET_SCHEMA_NONE,
    {{"account", SECRET_SCHEMA_ATTRIBUTE_STRING}}};

class FreshSecretStorageTest : public ::testing::Test {
 protected:
  void SetUp() override {
    clearItem();
    storage_ = std::make_unique<SecretStorage>("fss_native_fresh");
    storage_->addAttribute("account", "fss_native_fresh.secureStorage");
  }

  void TearDown() override {
    KeyringError error;
    storage_->deleteItem("k", &error);
    clearItem();
  }

  static GHashTable* attributes() {
    GHashTable* attrs = g_hash_table_new_full(g_str_hash, g_str_equal, g_free,
                                              g_free);
    g_hash_table_insert(attrs, g_strdup("account"),
                        g_strdup("fss_native_fresh.secureStorage"));
    return attrs;
  }

  static void clearItem() {
    GHashTable* attrs = attributes();
    GError* err = nullptr;
    secret_password_clearv_sync(&kFreshSchema, attrs, nullptr, &err);
    if (err) {
      g_error_free(err);
    }
    g_hash_table_destroy(attrs);
  }

  // Writes the item with a raw secret, bypassing SecretStorage's verified
  // store, so the poisoned states gnome-keyring can produce are reachable.
  static void seedRawSecret(const char* secret) {
    GHashTable* attrs = attributes();
    GError* err = nullptr;
    secret_password_storev_sync(&kFreshSchema, attrs, nullptr,
                                "fss_native_fresh", secret, nullptr, &err);
    ASSERT_EQ(err, nullptr) << (err ? err->message : "");
    g_hash_table_destroy(attrs);
  }

  static std::string rawSecret() {
    GHashTable* attrs = attributes();
    gchar* raw = secret_password_lookupv_sync(&kFreshSchema, attrs, nullptr,
                                              nullptr);
    std::string result = raw == nullptr ? "<NULL>" : raw;
    secret_password_free(raw);
    g_hash_table_destroy(attrs);
    return result;
  }

  std::unique_ptr<SecretStorage> storage_;
};

TEST_F(FreshSecretStorageTest, ReadFromKeyringReturnsEmptyObject) {
  KeyringError error;
  nlohmann::json data;
  ASSERT_TRUE(storage_->readFromKeyring(&data, &error)) << error.message();
  EXPECT_TRUE(data.is_object());
  EXPECT_EQ(data.size(), 0u);
}

TEST_F(FreshSecretStorageTest, GetItemReturnsEmpty) {
  KeyringError error;
  std::string value;
  ASSERT_TRUE(storage_->getItem("any", &value, &error)) << error.message();
  EXPECT_EQ(value, "");
}

TEST_F(FreshSecretStorageTest, ContainsKeyIsFalse) {
  KeyringError error;
  nlohmann::json data;
  ASSERT_TRUE(storage_->readFromKeyring(&data, &error)) << error.message();
  EXPECT_FALSE(data.contains("any"));
}

TEST_F(FreshSecretStorageTest, DeleteItemIsNoOp) {
  KeyringError error;
  EXPECT_TRUE(storage_->deleteItem("any", &error)) << error.message();
}

TEST_F(FreshSecretStorageTest, AddItemStoresAndReadsBack) {
  KeyringError error;
  ASSERT_TRUE(storage_->addItem("k", "v", &error)) << error.message();
  std::string value;
  ASSERT_TRUE(storage_->getItem("k", &value, &error)) << error.message();
  EXPECT_EQ(value, "v");
  ASSERT_TRUE(storage_->getItem("other", &value, &error)) << error.message();
  EXPECT_EQ(value, "");
}

// An item whose secret transfer failed leaves an empty secret behind. Reads
// must report the failure instead of handing callers a phantom-empty blob
// whose read-modify-write would wipe keys that are still stored.
TEST_F(FreshSecretStorageTest, EmptySecretItemFailsReads) {
  seedRawSecret("");

  KeyringError error;
  nlohmann::json data;
  EXPECT_FALSE(storage_->readFromKeyring(&data, &error));
  EXPECT_STREQ(error.code(), "KeyringSecretEmpty");

  std::string value;
  KeyringError getError;
  EXPECT_FALSE(storage_->getItem("k", &value, &getError));
  EXPECT_STREQ(getError.code(), "KeyringSecretEmpty");
}

// The write path rebuilds the blob from scratch and heals the poisoned item,
// so a cold start that reports the failure can still sign in afterwards.
TEST_F(FreshSecretStorageTest, WriteHealsEmptySecretItem) {
  seedRawSecret("");

  KeyringError error;
  ASSERT_TRUE(storage_->addItem("k", "v", &error)) << error.message();

  std::string value;
  ASSERT_TRUE(storage_->getItem("k", &value, &error)) << error.message();
  EXPECT_EQ(value, "v");
  EXPECT_EQ(rawSecret(), "{\"k\":\"v\"}");
}

// A blob that is not a JSON object is unrecoverable for every caller, so it
// takes the same path: reads report it, the next write rebuilds the item.
TEST_F(FreshSecretStorageTest, UnreadableBlobFailsReadsAndWriteHealsIt) {
  seedRawSecret("{\"k\": ");

  KeyringError error;
  nlohmann::json data;
  EXPECT_FALSE(storage_->readFromKeyring(&data, &error));
  EXPECT_STREQ(error.code(), "KeyringSecretUnreadable");

  KeyringError writeError;
  ASSERT_TRUE(storage_->addItem("k", "v", &writeError)) << writeError.message();
  EXPECT_EQ(rawSecret(), "{\"k\":\"v\"}");
}

}  // namespace test
}  // namespace flutter_secure_storage_linux
