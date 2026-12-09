import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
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

  group('compressHistoricalMedia', () {
    test('leaves PNG logos and small JPEGs untouched', () async {
      final logo = File(p.join(env.fileService.mediaPath, 'Settings', 'logo_1.png'));
      await logo.create(recursive: true);
      await logo.writeAsBytes(img.encodePng(img.Image(width: 50, height: 50)));
      final small = File(p.join(env.fileService.bikesMediaPath, 'bike_S.jpg'));
      await small.writeAsBytes(img.encodeJpg(img.Image(width: 400, height: 300)));
      final logoBytes = await logo.readAsBytes();
      final smallBytes = await small.readAsBytes();

      await env.fileService.compressHistoricalMedia();

      expect(await logo.readAsBytes(), logoBytes);
      expect(await small.readAsBytes(), smallBytes);
    });

    test('shrinks oversized photos to 1200px wide', () async {
      final big = File(p.join(env.fileService.bikesMediaPath, 'bike_B.jpg'));
      await big.writeAsBytes(img.encodeJpg(img.Image(width: 2400, height: 1600)));

      await env.fileService.compressHistoricalMedia();

      final decoded = img.decodeImage(await big.readAsBytes())!;
      expect(decoded.width, 1200);
    });
  });

  group('supplier folders', () {
    test('a name with no Latin letters still gets its own folder', () async {
      final a = await env.fileService.getSupplierBasePath('علی موٹرز');
      expect(a, isNot(env.fileService.suppliersMediaPath));
      expect(p.isWithin(env.fileService.suppliersMediaPath, a), isTrue);
    });

    test('deleting one supplier never removes the whole Suppliers folder', () async {
      final other = File(p.join(env.fileService.suppliersMediaPath, 'Dealer', 'Profile', 'profile.jpg'));
      await other.create(recursive: true);

      await env.fileService.deleteSupplierDirectory('علی موٹرز');

      expect(other.existsSync(), isTrue);
    });

    test('a folder shared by suppliers with the same name is kept', () async {
      final shared = File(p.join(env.fileService.suppliersMediaPath, 'Dealer', 'CNIC', 'cnic.jpg'));
      await shared.create(recursive: true);

      await env.fileService.deleteSupplierDirectory('Dealer', stillUsedByOthers: true);

      expect(shared.existsSync(), isTrue);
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
