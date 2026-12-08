import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/core/config/env.dart';

List<String> check({
  String appEnv = 'production',
  String api = 'https://kairon-api.onrender.com/api/v1',
  String supabase = 'https://abc.supabase.co',
  String key = 'sb_publishable_x',
  bool release = true,
}) => Env.configProblems(
  appEnv: appEnv,
  apiBaseUrl: api,
  supabaseUrl: supabase,
  supabaseAnonKey: key,
  releaseBuild: release,
);

void main() {
  test('valid production config passes', () => expect(check(), isEmpty));

  test('development debug build may use local http APIs', () {
    expect(check(appEnv: 'development', api: 'http://10.0.2.2:8000/api/v1', release: false), isEmpty);
    expect(check(appEnv: 'development', api: 'http://192.168.0.103:8000/api/v1', release: false), isEmpty);
  });

  test('release build with development env is rejected', () {
    expect(check(appEnv: 'development', api: 'http://192.168.0.103:8000/api/v1'), hasLength(1));
  });

  test('production rejects http and local/private hosts', () {
    expect(check(api: 'http://kairon-api.onrender.com/api/v1').single, contains('https://'));
    for (final host in ['localhost', '127.0.0.1', '10.0.2.2', '192.168.0.103', '10.1.2.3', '172.20.0.1']) {
      expect(check(api: 'https://$host/api/v1').single, contains('local/private'), reason: host);
    }
  });

  test('missing values and bad env are reported', () {
    expect(check(api: '', key: '').first, contains('API_BASE_URL, SUPABASE_ANON_KEY'));
    expect(check(appEnv: 'prod').first, contains('APP_ENV'));
  });

  test('API_BASE_URL must include /api/v1', () {
    expect(check(api: 'https://kairon-api.onrender.com').single, contains('/api/v1'));
    expect(check(api: 'https://kairon-api.onrender.com/api/v1/'), isEmpty);
  });

  test('public hosts are not treated as local', () {
    expect(Env.isLocalHost('kairon-api.onrender.com'), isFalse);
    expect(Env.isLocalHost('172.32.0.1'), isFalse);
    expect(Env.isLocalHost('8.8.8.8'), isFalse);
  });
}
