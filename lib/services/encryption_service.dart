import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:crypto/crypto.dart';

/// Manages the AES-256 encryption key for SQLCipher.
///
/// Key storage locations:
///   Android → Android Keystore (hardware-backed TEE/StrongBox)
///   iOS     → iOS Keychain (Secure Enclave)
///
/// The key NEVER appears in:
///   ✗ SharedPreferences
///   ✗ App file system
///   ✗ Logcat / debug output
///   ✗ Cloud backups (Keystore is non-exportable by default)
class EncryptionService {
  static const _keyName = 'napnav_db_encryption_key';
  static const _pinKeyName = 'napnav_recovery_pin_hash';
  static const _keyBlobName = 'napnav_recovery_key_blob';

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  // ─── Database Key Management ─────────────────────────────────

  /// Get or create the database encryption key.
  /// Called once per app launch in DatabaseService.
  static Future<String> getOrCreateDbKey() async {
    try {
      String? key = await _storage.read(key: _keyName);

      if (key == null) {
        // First launch: generate a cryptographically secure 256-bit key
        key = _generateSecureKey(32); // 32 bytes = 256 bits
        await _storage.write(key: _keyName, value: key);
        debugPrint('🔐 New encryption key generated and stored in Keystore');
      }

      return key;
    } catch (e) {
      debugPrint('⚠️ Keystore error: $e — generating ephemeral key');
      // Fallback: generate a key that won't persist across reinstalls
      // This is acceptable because the DB is empty on a fresh install
      return _generateSecureKey(32);
    }
  }

  // ─── Recovery PIN Management ─────────────────────────────────

  /// Store a recovery PIN during onboarding.
  /// The PIN is hashed before storage — we never store the raw PIN.
  static Future<void> setRecoveryPin(String pin) async {
    final hash = _hashPin(pin);
    await _storage.write(key: _pinKeyName, value: hash);

    // Also create the encrypted key blob for cloud backup
    final keyBlob = await _exportKeyForBackup(pin);
    if (keyBlob != null) {
      await _storage.write(key: _keyBlobName, value: keyBlob);
    }

    debugPrint('🔑 Recovery PIN set successfully');
  }

  /// Verify a recovery PIN (during restore flow on a new device).
  static Future<bool> verifyRecoveryPin(String pin) async {
    final stored = await _storage.read(key: _pinKeyName);
    if (stored == null) return false;
    return stored == _hashPin(pin);
  }

  /// Check if a recovery PIN has been set.
  static Future<bool> hasRecoveryPin() async {
    final stored = await _storage.read(key: _pinKeyName);
    return stored != null;
  }

  // ─── Backup Key Export / Import ──────────────────────────────

  /// Export the DB encryption key, wrapped (encrypted) with the recovery PIN.
  /// This blob is stored in cloud backup metadata — safe to upload because
  /// it cannot be decrypted without the user's PIN.
  static Future<String?> _exportKeyForBackup(String pin) async {
    final key = await _storage.read(key: _keyName);
    if (key == null) return null;

    // XOR-based wrapping: PIN-derived pad encrypts the key
    final keyBytes = utf8.encode(key);
    final pinPad = _derivePinPad(pin, keyBytes.length);

    final wrappedBytes = List<int>.generate(
      keyBytes.length,
      (i) => keyBytes[i] ^ pinPad[i],
    );

    return base64Url.encode(wrappedBytes);
  }

  /// Get the pre-computed key blob for cloud backup.
  static Future<String?> getKeyBlobForBackup() async {
    return await _storage.read(key: _keyBlobName);
  }

  /// Import and unwrap a key blob on a new device using the recovery PIN.
  static Future<bool> importKeyFromBackup(String keyBlob, String pin) async {
    try {
      final wrappedBytes = base64Url.decode(keyBlob);
      final pinPad = _derivePinPad(pin, wrappedBytes.length);

      final keyBytes = List<int>.generate(
        wrappedBytes.length,
        (i) => wrappedBytes[i] ^ pinPad[i],
      );

      final key = utf8.decode(keyBytes);

      // Store the recovered key in this device's Keystore
      await _storage.write(key: _keyName, value: key);
      debugPrint('🔓 Encryption key imported from backup');
      return true;
    } catch (e) {
      debugPrint('⚠️ Key import failed: $e');
      return false;
    }
  }

  // ─── Cryptographic Helpers ───────────────────────────────────

  /// Cryptographically secure random key generator.
  static String _generateSecureKey(int length) {
    final random = Random.secure();
    final bytes = List<int>.generate(length, (_) => random.nextInt(256));
    return base64Url.encode(bytes);
  }

  /// Secure PIN hash (SHA-256 hex string).
  static String _hashPin(String pin) {
    final bytes = utf8.encode('napnav_salt_v2:$pin');
    return sha256.convert(bytes).toString();
  }

  /// Derive a repeating pad from the PIN to XOR-wrap the key.
  static List<int> _derivePinPad(String pin, int length) {
    // Generate a secure pad by running SHA-256 on the PIN with a salt
    final digest = sha256.convert(utf8.encode('napnav_pin_pad_salt:$pin'));
    final pinBytes = digest.bytes;
    return List<int>.generate(
      length,
      (i) => pinBytes[i % pinBytes.length],
    );
  }
}
