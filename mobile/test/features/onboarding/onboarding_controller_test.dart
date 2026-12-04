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

  test('addResource keeps the saved id; removeResourceAt drops it', () {
    controller.addResource(ResourceDraft.fromInput(' CS50 ', ResourceType.course).withId('r1'));
    final saved = container.read(onboardingControllerProvider).resources.single;
    expect((saved.title, saved.id), ('CS50', 'r1'));
    controller.removeResourceAt(0);
    expect(container.read(onboardingControllerProvider).resources, isEmpty);
  });

  test('setRoadmap trims and caps the description', () {
    expect(controller.setRoadmap(description: '  '), isFalse);
    expect(controller.setRoadmap(description: 'a' * 500, goalTitle: 'ML'), isTrue);
    expect(container.read(onboardingControllerProvider).roadmap!.description.length, 400);
  });
}
