import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:googleapis_auth/auth_io.dart';
import 'package:license_admin/license_admin.dart';
import 'package:showroom_license/showroom_license.dart';

/// Showroom Pulse license tool (developer only).
///
///   dart run bin/license_admin.dart keygen
///   dart run bin/license_admin.dart issue --showroom "Tahir Motors" \
///       --device <PC ID> --until +12m [--plan online --branches 3] \
///       [--feature custom-report] [--publish --service-account sa.json]
///   dart run bin/license_admin.dart inspect <file.lic | code>
String get defaultKeyPath {
  final home = Platform.environment['USERPROFILE'] ??
      Platform.environment['HOME'] ??
      '.';
  return '$home${Platform.pathSeparator}.showroom_pulse${Platform.pathSeparator}license_signing.key';
}

Future<void> main(List<String> argv) async {
  final parser = ArgParser()
    ..addOption('key', help: 'Signing key file', defaultsTo: defaultKeyPath)
    ..addFlag('help', abbr: 'h', negatable: false);
  parser.addCommand('keygen');
  parser.addCommand('public-key');
  parser.addCommand('issue', ArgParser()
    ..addOption('showroom', help: 'Showroom name')
    ..addMultiOption('device', help: 'PC id (repeat for more PCs)')
    ..addOption('until', help: 'YYYY-MM-DD, +<days>d or +<months>m')
    ..addOption('plan', allowed: ['offline', 'online'], defaultsTo: 'offline')
    ..addOption('branches', defaultsTo: '1')
    ..addMultiOption('feature', help: 'Custom feature key (repeatable)')
    ..addOption('id', help: 'Keep an existing license id when renewing')
    ..addOption('out', help: 'Folder for the .lic file', defaultsTo: '.')
    ..addFlag('publish', help: 'Upload to Firestore licenses/<PC id>')
    ..addOption('service-account', help: 'Firebase service account JSON'));
  parser.addCommand('inspect');

  final ArgResults args;
  try {
    args = parser.parse(argv);
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exitCode = 64;
    return;
  }
  final command = args.command;
  if (args['help'] == true || command == null) {
    stdout.writeln('Commands: keygen | public-key | issue | inspect\n${parser.usage}');
    stdout.writeln('issue options:\n${parser.commands['issue']!.usage}');
    return;
  }
  final keyFile = File(args['key'] as String);

  try {
    switch (command.name) {
      case 'keygen':
        final keys = createKeyFile(keyFile);
        stdout.writeln('Signing key saved to ${keyFile.path}');
        stdout.writeln('BACK IT UP (USB / password manager). Never commit or share it.');
        stdout.writeln('Public key for the app (license_public_key.dart):\n${keys.publicKey}');
      case 'public-key':
        stdout.writeln(LicenseKeys.fromPrivateKey(keyFile.readAsStringSync()).publicKey);
      case 'issue':
        await _issue(command, keyFile);
      case 'inspect':
        _inspect(command, keyFile);
    }
  } on Object catch (e) {
    stderr.writeln('Error: $e');
    exitCode = 1;
  }
}

Future<void> _issue(ArgResults a, File keyFile) async {
  if (!keyFile.existsSync()) {
    throw StateError('No signing key at ${keyFile.path}. Run "keygen" first.');
  }
  final data = buildLicense(
    showroom: (a['showroom'] as String?) ?? '',
    devices: a['device'] as List<String>,
    until: (a['until'] as String?) ?? '',
    plan: LicensePlan.values.byName(a['plan'] as String),
    branches: int.tryParse(a['branches'] as String) ?? 0,
    features: a['feature'] as List<String>,
    licenseId: a['id'] as String?,
  );
  final token = LicenseToken.sign(data, keyFile.readAsStringSync());
  final safeName = data.showroom.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
  final out = File('${a['out']}${Platform.pathSeparator}${safeName}_${data.licenseId}.lic');
  out.writeAsStringSync(token);
  stdout.writeln(describe(data));
  stdout.writeln('\nLicense file: ${out.path}');
  stdout.writeln('Renewal code (send by WhatsApp; paste in Settings → License):\n$token\n');

  if (a['publish'] == true) {
    final saPath = a['service-account'] as String?;
    if (saPath == null) throw ArgumentError('--publish needs --service-account <file.json>.');
    final saJson = jsonDecode(File(saPath).readAsStringSync()) as Map<String, dynamic>;
    final client = await clientViaServiceAccount(
      ServiceAccountCredentials.fromJson(saJson),
      ['https://www.googleapis.com/auth/datastore'],
    );
    try {
      await publishLicense(client,
          projectId: saJson['project_id'] as String, token: token, data: data);
    } finally {
      client.close();
    }
    stdout.writeln('Published. The app picks it up on its next online check '
        '(start, or every 6 hours), or at once with "Check online".');
  }
}

void _inspect(ArgResults a, File keyFile) {
  if (a.rest.isEmpty) throw ArgumentError('inspect <file.lic | code>');
  final input = a.rest.first;
  final token = File(input).existsSync() ? File(input).readAsStringSync() : input;
  final pub = LicenseKeys.fromPrivateKey(keyFile.readAsStringSync()).publicKey;
  final data = LicenseToken.verify(token, pub);
  stdout.writeln('Genuine (signed with ${keyFile.path}).\n${describe(data)}');
}
// Authored by: Moazzam Samoo
