import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khelkadam/features/parents/parent_pin.dart';

void main() {
  test(
    'persisted PIN locks on the fifth failure and can be changed or removed',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      var now = DateTime.utc(2026, 11, 29);
      final pin = ParentPin(now: () => now);
      expect(await pin.configured(), isFalse);
      await pin.setPin('123456');
      final reopened = ParentPin(now: () => now);
      expect(await reopened.configured(), isTrue);
      for (var count = 0; count < 4; count++) {
        expect(await reopened.verify('654321'), PinResult.incorrect);
      }
      expect(await reopened.verify('654321'), PinResult.locked);
      expect(
        await ParentPin(now: () => now).verify('123456'),
        PinResult.locked,
      );
      now = now.add(const Duration(seconds: 60));
      expect(await reopened.verify('123456'), PinResult.accepted);
      await reopened.setPin('654321');
      expect(await pin.verify('654321'), PinResult.accepted);
      await reopened.remove();
      expect(await pin.configured(), isFalse);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
