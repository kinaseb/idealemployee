import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../database/database_helper.dart';
import '../models/user.dart';

class AuthService {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;
  final LocalAuthentication _localAuth = LocalAuthentication();
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<bool> hasUsers() async {
    return await _dbHelper.hasUsers();
  }

  Future<User?> register(String username, String password) async {
    final passwordHash = _hashPassword(password);
    final user = User(username: username, passwordHash: passwordHash);

    try {
      final id = await _dbHelper.createUser(user.toMap());
      return User(id: id, username: username, passwordHash: passwordHash);
    } catch (e) {
      debugPrint('Registration error: $e');
      return null;
    }
  }

  Future<User?> login(String username, String password) async {
    final userMap = await _dbHelper.getUser(username);
    if (userMap == null) return null;

    final user = User.fromMap(userMap);
    final inputHash = _hashPassword(password);

    if (user.passwordHash == inputHash) {
      return user;
    }
    return null;
  }

  String _hashPassword(String password) {
    final bytes = utf8.encode(password);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  // Biometrics
  Future<bool> canCheckBiometrics() async {
    try {
      return await _localAuth.canCheckBiometrics &&
          await _localAuth.isDeviceSupported();
    } on PlatformException catch (_) {
      return false;
    }
  }

  Future<bool> authenticateWithBiometrics() async {
    try {
      return await _localAuth.authenticate(
        localizedReason:
            'Veuillez vous authentifier pour accéder à l\'application',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } on PlatformException catch (e) {
      debugPrint('Biometric auth error: ${e.code} - ${e.message}');
      return false;
    } catch (e) {
      debugPrint('General auth error: $e');
      return false;
    }
  }

  Future<void> enableBiometricForUser(User user) async {
    await _dbHelper.updateUser({'id': user.id, 'isBiometricEnabled': 1});
    // Store username for quick biometric login
    await _storage.write(key: 'biometric_user', value: user.username);
  }

  Future<void> disableBiometricForUser(User user) async {
    await _dbHelper.updateUser({'id': user.id, 'isBiometricEnabled': 0});
    await _storage.delete(key: 'biometric_user');
  }

  Future<User?> loginWithBiometrics() async {
    final username = await _storage.read(key: 'biometric_user');
    if (username == null) return null;

    final userMap = await _dbHelper.getUser(username);
    if (userMap == null) return null;

    final user = User.fromMap(userMap);
    if (!user.isBiometricEnabled) return null;

    final authenticated = await authenticateWithBiometrics();
    if (authenticated) {
      return user;
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> getAllUsersDebug() async {
    return await _dbHelper.getAllUsersDebug();
  }
}
