import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobo_attendance/CommonWidgets/core/security/app_lock.dart';
import 'package:mobo_attendance/CommonWidgets/shared/widgets/app_lock_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DateTime clock;
  late List<bool> answers;
  late int prompts;
  late AppLock lock;

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'biometricEnabled': true,
      'isLoggedIn': true,
    });
    clock = DateTime(2025);
    answers = [true];
    prompts = 0;
    lock = AppLock(
      now: () => clock,
      authenticate: () async {
        prompts++;
        return answers.length > 1 ? answers.removeAt(0) : answers.first;
      },
    );
  });

  Future<void> leaveFor(Duration away) async {
    lock.didChangeAppLifecycleState(AppLifecycleState.paused);
    await pumpEventQueue();
    clock = clock.add(away);
    lock.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await pumpEventQueue();
  }

  test('returning from the background asks for authentication', () async {
    await leaveFor(const Duration(minutes: 2));

    expect(prompts, 1);
    expect(lock.isHidden, isFalse);
  });

  test('a short trip does not prompt', () async {
    await leaveFor(const Duration(seconds: 5));

    expect(prompts, 0);
    expect(lock.isHidden, isFalse);
  });

  test('nothing happens when the lock is off', () async {
    SharedPreferences.setMockInitialValues({'isLoggedIn': true});
    await leaveFor(const Duration(minutes: 2));

    expect(prompts, 0);
  });

  test('a failed prompt stays locked until a retry succeeds', () async {
    answers = [false, true];
    var unlocked = false;
    lock.requireUnlock().then((_) => unlocked = true);
    await pumpEventQueue();

    expect(lock.hasFailed, isTrue);
    expect(unlocked, isFalse);
    expect(await lock.didPopRoute(), isTrue);

    await lock.unlock();
    await pumpEventQueue();

    expect(unlocked, isTrue);
    expect(lock.isHidden, isFalse);
  });

  testWidgets('the lock screen hides the app and offers a retry', (
    tester,
  ) async {
    answers = [false, true];
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => AppLockOverlay(lock: lock, child: child!),
        home: const Scaffold(body: Text('secret')),
      ),
    );

    lock.requireUnlock();
    await tester.pumpAndSettle();
    expect(find.text('Unlock'), findsOneWidget);

    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.text('Unlock'), findsNothing);
    expect(find.text('secret'), findsOneWidget);
  });
}
