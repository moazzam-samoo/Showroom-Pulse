import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() async => env = await TestEnv.create());
  tearDown(() => env.dispose());

  Future<File> tmpImage(String name) async {
    final f = File(p.join(env.root.path, 'src', name));
    await f.create(recursive: true);
    await f.writeAsString(name); // not a decodable image -> stored as-is
    return f;
  }

  group('directory structure', () {
    test('initWithRoot creates the data folders', () {
      for (final dir in [
        env.fileService.databasePath,
        env.fileService.checkpointPath,
        env.fileService.bikesMediaPath,
        env.fileService.customersMediaPath,
      ]) {
        expect(Directory(dir).existsSync(), isTrue, reason: dir);
      }
    });
  });

  group('customer media', () {
    test('saveCustomerImage stores under the CNIC folder and returns the filename', () async {
      final name = await env.fileService
          .saveCustomerImage(await tmpImage('a.jpg'), '35201-1111111-1', 'profile');
      expect(name, 'profile.jpg');
      expect(File(env.fileService.getCustomerProfileImagePath(name, '35201-1111111-1')).existsSync(), isTrue);
    });

    test('moveCustomerMedia moves photos when the CNIC changes', () async {
      final name = await env.fileService
          .saveCustomerImage(await tmpImage('a.jpg'), '11111-1111111-1', 'profile');

      await env.fileService.moveCustomerMedia('11111-1111111-1', '22222-2222222-2');

      expect(File(env.fileService.getCustomerProfileImagePath(name, '22222-2222222-2')).existsSync(), isTrue);
      expect(File(env.fileService.getCustomerProfileImagePath(name, '11111-1111111-1')).existsSync(), isFalse);
    });

    test('moveCustomerMedia refuses to merge into another customer\'s folder', () async {
      await env.fileService.saveCustomerImage(await tmpImage('a.jpg'), '11111-1111111-1', 'profile');
      await env.fileService.saveCustomerImage(await tmpImage('b.jpg'), '22222-2222222-2', 'profile');

      await expectLater(
        env.fileService.moveCustomerMedia('11111-1111111-1', '22222-2222222-2'),
        throwsStateError,
      );
      final other = File(env.fileService.getCustomerProfileImagePath('profile.jpg', '22222-2222222-2'));
      expect(await other.readAsString(), 'b.jpg');
    });
  });

  group('supplier invoices', () {
    test('invoice is stored under the batch purchase date and found again', () async {
      final date = DateTime(2025, 12, 3);
      final name = await env.fileService
          .saveInvoiceImage(await tmpImage('inv.jpg'), 'Dealer', 'B1', date: date);
      final path = await env.fileService.getInvoiceImagePath('Dealer', date, name);
      expect(File(path).existsSync(), isTrue);
    });

    test('deleting one batch invoice keeps other invoices of the same day', () async {
      final date = DateTime(2025, 12, 3);
      final a = await env.fileService.saveInvoiceImage(await tmpImage('a.jpg'), 'Dealer', 'A', date: date);
      final b = await env.fileService.saveInvoiceImage(await tmpImage('b.jpg'), 'Dealer', 'B', date: date);

      await env.fileService.deleteBatchInvoice('Dealer', date, a);

      expect(File(await env.fileService.getInvoiceImagePath('Dealer', date, a)).existsSync(), isFalse);
      expect(File(await env.fileService.getInvoiceImagePath('Dealer', date, b)).existsSync(), isTrue);
    });

    test('changing a batch date moves only that batch\'s invoice', () async {
      final d1 = DateTime(2025, 12, 3);
      final d2 = DateTime(2025, 12, 9);
      final a = await env.fileService.saveInvoiceImage(await tmpImage('a.jpg'), 'Dealer', 'A', date: d1);
      final b = await env.fileService.saveInvoiceImage(await tmpImage('b.jpg'), 'Dealer', 'B', date: d1);

      await env.fileService.moveBatchInvoice('Dealer', d1, d2, a);

      expect(File(await env.fileService.getInvoiceImagePath('Dealer', d2, a)).existsSync(), isTrue);
      expect(File(await env.fileService.getInvoiceImagePath('Dealer', d1, b)).existsSync(), isTrue);
    });
  });
}
