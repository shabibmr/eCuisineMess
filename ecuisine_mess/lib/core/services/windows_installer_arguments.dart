/// Builds the Inno Setup command-line arguments for an in-app Windows update.
///
/// The directory is a single `/DIR=<dir>` item with no inner quotes: Dart quotes
/// an argument that contains spaces when it starts the process.
List<String> windowsInstallerArguments({
  required String installDirectory,
  required bool mandatory,
  required bool installDirectoryWritable,
}) {
  return [
    if (mandatory) ...['/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART'],
    if (!installDirectoryWritable) '/ALLUSERS',
    '/DIR=$installDirectory',
  ];
}
