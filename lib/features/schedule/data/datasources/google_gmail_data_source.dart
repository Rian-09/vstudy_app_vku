import 'dart:convert';

import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/gmail/v1.dart' as gmail;
import 'package:googleapis/calendar/v3.dart' as calendar;
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/schedule_mail.dart';

const gmailScopes = <String>[
  'https://www.googleapis.com/auth/gmail.readonly',
  // CalendarList and Calendars APIs need calendar-level permission.
  'https://www.googleapis.com/auth/calendar',
];

const googleServerClientId =
    '265046453428-evv16apj7e2f6ctq85pon7erkvnsqmc8.apps.googleusercontent.com';

const vkuScheduleSenders = <String>['@vku.udn.vn'];
const _mailKeywords = <String>[
  'nghỉ',
  'hoc bu',
  'học bù',
  'đổi phòng',
  'đổi giờ',
  'dời lịch',
  'thông báo lịch',
  'thi',
];

class GoogleGmailDataSource {
  final GoogleSignIn _signIn = GoogleSignIn.instance;
  gmail.GmailApi? _api;
  calendar.CalendarApi? _calendarApi;
  bool _initialized = false;
  static const _consentKey = 'schedule_google_consent_granted';
  static const _emailKey = 'schedule_google_account_email';

  Future<String> connect() async {
    if (!_initialized) {
      await _signIn.initialize(serverClientId: googleServerClientId);
      _initialized = true;
    }
    final account = await _signIn.authenticate();
    final email = account.email.trim().toLowerCase();
    if (!email.endsWith('@vku.udn.vn')) {
      await _signIn.signOut();
      throw StateError('Vui lòng kết nối bằng tài khoản Google @vku.udn.vn.');
    }
    try {
      final authorization = await account.authorizationClient.authorizeScopes(
        gmailScopes,
      );
      _api = gmail.GmailApi(authorization.authClient(scopes: gmailScopes));
      _calendarApi = calendar.CalendarApi(
        authorization.authClient(scopes: gmailScopes),
      );
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(_consentKey, true);
      await preferences.setString(_emailKey, email);
      return email;
    } catch (_) {
      await _signIn.signOut();
      rethrow;
    }
  }

  /// Reuses previously granted consent without showing a sign-in or consent UI.
  Future<bool> restoreConnection() async {
    final preferences = await SharedPreferences.getInstance();
    if (preferences.getBool(_consentKey) != true) return false;
    if (!_initialized) {
      await _signIn.initialize(serverClientId: googleServerClientId);
      _initialized = true;
    }
    final pending = _signIn.attemptLightweightAuthentication();
    if (pending == null) return false;
    final account = await pending;
    if (account == null ||
        !account.email.toLowerCase().endsWith('@vku.udn.vn')) {
      return false;
    }
    final authorization = await account.authorizationClient
        .authorizationForScopes(gmailScopes);
    if (authorization == null) return false;
    final authClient = authorization.authClient(scopes: gmailScopes);
    _api = gmail.GmailApi(authClient);
    _calendarApi = calendar.CalendarApi(authClient);
    return true;
  }

  Future<void> disconnect() async {
    _api = null;
    _calendarApi = null;
    await _signIn.signOut();
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_consentKey);
    await preferences.remove(_emailKey);
  }

  calendar.CalendarApi get calendarApi =>
      _calendarApi ??
      (throw StateError('Hãy kết nối Google trước khi đồng bộ lịch.'));

  Future<List<ScheduleMail>> fetch(DateTime since) async {
    final api = _api;
    if (api == null) {
      throw StateError('Hãy kết nối Google trước khi quét mail.');
    }
    final after = '${since.year}/${since.month}/${since.day}';
    final terms = _mailKeywords.map((word) => 'subject:"$word"').join(' ');
    final senders = vkuScheduleSenders
        .map((sender) => 'from:$sender')
        .join(' ');
    final query = 'after:$after newer_than:14d {$terms $senders}';
    final list = await api.users.messages.list('me', q: query, maxResults: 100);
    final mails = <ScheduleMail>[];
    for (final item in list.messages ?? const <gmail.Message>[]) {
      final id = item.id;
      if (id == null || id.isEmpty) continue;
      final message = await api.users.messages.get('me', id, format: 'full');
      final headers =
          message.payload?.headers ?? const <gmail.MessagePartHeader>[];
      String header(String name) =>
          headers
              .where((value) => value.name?.toLowerCase() == name)
              .map((value) => value.value ?? '')
              .firstOrNull ??
          '';
      final timestamp = int.tryParse(message.internalDate ?? '') ?? 0;
      mails.add(
        ScheduleMail(
          messageId: id,
          subject: header('subject'),
          sender: header('from'),
          sentAt: DateTime.fromMillisecondsSinceEpoch(timestamp),
          plainText: _plainText(message.payload)
              .substring(0, _plainText(message.payload).length.clamp(0, 4000)),
        ),
      );
    }
    return mails;
  }

  String _plainText(gmail.MessagePart? part) {
    if (part == null) return '';
    final output = StringBuffer();
    void visit(gmail.MessagePart current) {
      if (current.mimeType == 'text/plain' && current.body?.data != null) {
        try {
          output.write(
            utf8.decode(
              base64Url.decode(base64Url.normalize(current.body!.data!)),
            ),
          );
        } catch (_) {
          // Ignore malformed MIME parts and continue reading plain-text parts.
        }
      }
      for (final child in current.parts ?? const <gmail.MessagePart>[]) {
        visit(child);
      }
    }

    visit(part);
    return output.toString();
  }
}
