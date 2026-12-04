import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/networking/api_client.dart';

@immutable
class Profile {
  const Profile({
    required this.id,
    required this.displayName,
    required this.domains,
    required this.onboardingCompleted,
  });

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
    id: json['id'] as String,
    displayName: json['display_name'] as String?,
    domains: (json['domains'] as List).cast<String>(),
    onboardingCompleted: json['onboarding_completed'] as bool,
  );

  final String id;
  final String? displayName;
  final List<String> domains;
  final bool onboardingCompleted;
}

abstract interface class ProfileRepository {
  Future<Profile> fetch();
  Future<Profile> update({List<String>? domains, String? timezone, bool? onboardingCompleted});
}

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ApiProfileRepository(ref.watch(apiClientProvider)),
);

class ApiProfileRepository implements ProfileRepository {
  ApiProfileRepository(this._api);

  final Dio _api;

  @override
  Future<Profile> fetch() => _call(() => _api.get<Map<String, dynamic>>('/profile'));

  @override
  Future<Profile> update({List<String>? domains, String? timezone, bool? onboardingCompleted}) => _call(
    () => _api.patch<Map<String, dynamic>>(
      '/profile',
      data: {'domains': ?domains, 'timezone': ?timezone, 'onboarding_completed': ?onboardingCompleted},
    ),
  );

  Future<Profile> _call(Future<Response<Map<String, dynamic>>> Function() request) async {
    try {
      return Profile.fromJson((await request()).data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
