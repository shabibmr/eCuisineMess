import 'package:ecuisine_mess/core/services/windows_installer_arguments.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const dir = r'D:\Mess Apps\eCuisine Mess';

  test('optional update into a writable directory passes only the directory', () {
    expect(
      windowsInstallerArguments(
        installDirectory: dir,
        mandatory: false,
        installDirectoryWritable: true,
      ),
      [r'/DIR=D:\Mess Apps\eCuisine Mess'],
    );
  });

  test('mandatory update into a writable directory is silent without /ALLUSERS', () {
    expect(
      windowsInstallerArguments(
        installDirectory: dir,
        mandatory: true,
        installDirectoryWritable: true,
      ),
      ['/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', r'/DIR=D:\Mess Apps\eCuisine Mess'],
    );
  });

  test('optional update into a protected directory adds /ALLUSERS only', () {
    expect(
      windowsInstallerArguments(
        installDirectory: r'C:\Program Files\eCuisine Mess',
        mandatory: false,
        installDirectoryWritable: false,
      ),
      ['/ALLUSERS', r'/DIR=C:\Program Files\eCuisine Mess'],
    );
  });

  test('mandatory update into a protected directory is silent and all-users', () {
    expect(
      windowsInstallerArguments(
        installDirectory: r'C:\Program Files\eCuisine Mess',
        mandatory: true,
        installDirectoryWritable: false,
      ),
      [
        '/VERYSILENT',
        '/SUPPRESSMSGBOXES',
        '/NORESTART',
        '/ALLUSERS',
        r'/DIR=C:\Program Files\eCuisine Mess',
      ],
    );
  });
}
