import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairon/features/onboarding/domain/onboarding_models.dart';
import 'package:kairon/features/onboarding/presentation/controllers/onboarding_controller.dart';

void main() {
  late ProviderContainer container;
  late OnboardingController controller;

  setUp(() {
    container = ProviderContainer();
    controller = container.read(onboardingControllerProvider.notifier);
  });
  tearDown(() => container.dispose());

  test('only http(s) inputs become links', () {
    expect(ResourceDraft.fromInput('https://docs.python.org/3/', ResourceType.docs).url?.host, 'docs.python.org');
    expect(ResourceDraft.fromInput('javascript:alert(1)', ResourceType.docs).url, isNull);
    expect(ResourceDraft.fromInput('Hands-On Machine Learning', ResourceType.book).title, 'Hands-On Machine Learning');
  });

  test('addResource rejects blank and oversized input', () {
    expect(controller.addResource('   ', ResourceType.course), isFalse);
    expect(controller.addResource('x' * 301, ResourceType.course), isFalse);
    expect(controller.addResource(' CS50 ', ResourceType.course), isTrue);
    expect(container.read(onboardingControllerProvider).resources.single.title, 'CS50');
  });

  test('setRoadmap trims and caps the description', () {
    expect(controller.setRoadmap(description: '  '), isFalse);
    expect(controller.setRoadmap(description: 'a' * 500, goalTitle: 'ML'), isTrue);
    expect(container.read(onboardingControllerProvider).roadmap!.description.length, 400);
  });
}
