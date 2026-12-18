import 'dart:io';
import 'dart:convert';
import 'package:google_sign_in/google_sign_in.dart';
import 'api_client.dart';
import 'models.dart';

const _web = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
const _ios = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
bool get googleEnabled =>
    const bool.fromEnvironment('ENABLE_GOOGLE') &&
    _web.isNotEmpty &&
    (!Platform.isIOS || _ios.isNotEmpty);
Future<void>? _ready;

Future<(Session, bool)?> googleLogin(ApiClient api, String server) async {
  if (!googleEnabled) return null;
  final uri = Uri.parse(server);
  if (uri.scheme != 'https' &&
      !['10.0.2.2', '127.0.0.1', 'localhost'].contains(uri.host)) {
    throw const ApiException(400, 'Для входа нужен HTTPS');
  }
  final google = GoogleSignIn.instance;
  try {
    await (_ready ??= google.initialize(
      clientId: Platform.isIOS ? _ios : null,
      serverClientId: _web,
    ));
    final account = await google.authenticate();
    final token = account.authentication.idToken;
    if (token == null) {
      throw const ApiException(401, 'Повторите вход через Google');
    }
    final result = await api.request(
      server,
      'POST',
      'auth/google',
      body: jsonEncode({'idToken': token}),
    );
    return (
      Session.fromJson({
        ...result['user'] as Map<String, dynamic>,
        'server': server,
        'token': result['token'],
      }),
      result['created'] == true,
    );
  } on GoogleSignInException catch (e) {
    if (e.code == GoogleSignInExceptionCode.canceled) return null;
    throw const ApiException(
      401,
      'Проверьте настройки входа Google и подключение к сети.',
    );
  }
}
