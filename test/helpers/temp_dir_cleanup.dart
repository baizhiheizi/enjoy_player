import 'dart:io';

/// Deletes [directory] recursively, retrying briefly while the platform still
/// holds a handle on a file removed moments earlier; a directory that stays
/// locked is left in place instead of failing the test.
void deleteTempDir(Directory directory) {
  for (var attempt = 0; attempt < 40; attempt++) {
    try {
      if (!directory.existsSync()) return;
      directory.deleteSync(recursive: true);
      return;
    } on FileSystemException {
      sleep(const Duration(milliseconds: 50));
    }
  }
}
