// Account actions, the same as the web app's: Google sign-in (a guest's Google is linked to the same account so
// every session stays), the guest merge when that Google account already has 10nis, sign out, delete, feedback.
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../app_state.dart';
import '../l10n.dart';

// The web app's Google client. Android sign-in also needs an "Android" OAuth client for this app's package and
// signing key in the same Google Cloud project; that one is never written in code.
const googleWebClientId = '557073910029-b2eg9mfhq2ttugnpdlqebp6jlpequ0qp.apps.googleusercontent.com';
const _mergeKey = '10nis-merge';

SupabaseClient get _sb => Supabase.instance.client;

// Google gets a hashed nonce and Supabase the raw one, which ties the ID token to this app run.
final _nonce = const Uuid().v4();
Future<void>? _googleInit;
Future<void> _initGoogle() => _googleInit ??=
    GoogleSignIn.instance.initialize(serverClientId: googleWebClientId, nonce: sha256.convert(utf8.encode(_nonce)).toString());

/// Signs in with Google. Returns null when it worked (or the player backed out), else a message to show.
Future<String?> signInWithGoogle(AppState app) async {
  final String token;
  try {
    await _initGoogle();
    final idToken = (await GoogleSignIn.instance.authenticate()).authentication.idToken;
    if (idToken == null) return t('Google tidak memberi tanda masuk. Coba lagi.', 'Google did not return a sign-in. Try again.');
    token = idToken;
  } on GoogleSignInException catch (e) {
    if (e.code == GoogleSignInExceptionCode.canceled) return null;
    app.report('google', '${e.code.name}: ${e.description}');
    return t('Masuk dengan Google gagal (${e.code.name}).', 'Google sign-in failed (${e.code.name}).');
  } catch (e) {
    app.report('google', e);
    return t('Masuk dengan Google gagal.', 'Google sign-in failed.');
  }
  try {
    if (app.isAnon) {
      final err = await _linkGoogle(app, token);
      if (err != null) return err;
    } else {
      await _sb.auth.signInWithIdToken(provider: OAuthProvider.google, idToken: token, nonce: _nonce);
    }
    app.track('signin');
    await _finishGuestMerge(app);
    await app.refresh();
    return null;
  } on AuthException catch (e) {
    app.report('signin', e.message);
    return e.message;
  } catch (e) {
    app.report('signin', e);
    return t('Tidak bisa terhubung ke 10nis. Coba lagi.', 'Could not connect to 10nis. Try again.');
  }
}

/// Link Google to the guest account: same user id, so every session stays. If that Google account already has
/// 10nis, sign in to it instead and bring this guest's sessions along with a one-time merge token.
Future<String?> _linkGoogle(AppState app, String token) async {
  final session = _sb.auth.currentSession;
  if (session == null) {
    await _sb.auth.signInWithIdToken(provider: OAuthProvider.google, idToken: token, nonce: _nonce);
    return null;
  }
  final r = await http.post(
    Uri.parse('$supabaseUrl/auth/v1/token?grant_type=id_token'),
    headers: {'apikey': supabaseAnonKey, 'authorization': 'Bearer ${session.accessToken}', 'content-type': 'application/json'},
    body: jsonEncode({'provider': 'google', 'id_token': token, 'nonce': _nonce, 'link_identity': true}),
  );
  Map<String, dynamic> body = {};
  try {
    body = jsonDecode(r.body) as Map<String, dynamic>;
  } catch (_) {}
  if (r.statusCode == 200 && body['refresh_token'] != null) {
    await _sb.auth.setSession(body['refresh_token'] as String, accessToken: body['access_token'] as String?);
    app.track('linked');
    return null;
  }
  final msg = '${body['msg'] ?? body['error_description'] ?? ''}';
  if (body['error_code'] == 'identity_already_exists' || RegExp('already', caseSensitive: false).hasMatch(msg)) {
    final merge = await _sb.rpc('begin_guest_merge');
    if (merge is! String) return t('Tidak bisa terhubung ke 10nis. Coba lagi.', 'Could not connect to 10nis. Try again.');
    (await SharedPreferences.getInstance()).setString(_mergeKey, merge);
    await _sb.auth.signInWithIdToken(provider: OAuthProvider.google, idToken: token, nonce: _nonce);
    return null;
  }
  app.report('link', msg.isEmpty ? '${body['error_code']}' : msg);
  return msg.isEmpty ? t('Tidak bisa menyimpan ke Google.', 'Could not save to Google.') : msg;
}

Future<void> _finishGuestMerge(AppState app) async {
  final prefs = await SharedPreferences.getInstance(), t = prefs.getString(_mergeKey);
  if (t == null || app.user == null) return;
  try {
    final guest = await _sb.rpc('finish_guest_merge', params: {'t': t});
    prefs.remove(_mergeKey);
    if (guest != null) app.track('merged');
  } catch (e) {
    app.report('merge', e);
  }
}

Future<void> signOut(AppState app) async {
  await _sb.auth.signOut();
  try {
    await _initGoogle();
    await GoogleSignIn.instance.signOut();
  } catch (_) {}
}

/// Deletes the account (or the guest data) and every logged session on the server. Returns an error or null.
Future<String?> deleteAccount(AppState app) async {
  try {
    final id = app.user?.id;
    if (id != null) {
      try {
        await _sb.storage.from('avatars').remove(['$id/avatar']);
      } catch (_) {}
    }
    await _sb.rpc('delete_my_account');
    await _sb.auth.signOut(scope: SignOutScope.local);
    return null;
  } catch (e) {
    return e is PostgrestException ? e.message : t('Tidak bisa menghapus akun. Coba lagi.', 'Could not delete the account. Try again.');
  }
}

/// The name shown to others; empty goes back to the Google name. Returns the name now in use.
Future<String> setMyName(AppState app, String name) async {
  final v = await _sb.rpc('set_my_name', params: {'new_name': name});
  await app.loadMe();
  return '$v';
}

Future<void> setMyLevel(AppState app, int level) async {
  await app.ensureUser();
  await _sb.rpc('set_my_level', params: {'level': level});
  app.rememberLevel(level);
  await app.loadMe();
}

/// "Laporkan masalah": a short message for the owner, with context that helps find the cause.
Future<void> sendFeedback(AppState app, String message, String contact, {required String screen}) => _sb.rpc('submit_feedback', params: {
      'message': message,
      'contact': contact.isEmpty ? null : contact,
      'device': app.device,
      'context': {'v': appVersion, 'tab': screen, 'ua': 'Android app', 'signed_in': app.user != null, 'plays': app.diary.length},
    });
