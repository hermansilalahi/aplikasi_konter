import 'dart:io';

void main() {
  final dir = Directory('lib');
  final files = dir.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));

  final pattern = RegExp(
    r'(?:ScaffoldMessenger\.of\((?<ctx>[^)]+)\)|(?<messenger>\w*scaffoldMessenger\w*))'
    r'\.showSnackBar\(\s*(?:const\s*)?SnackBar\(\s*content:\s*Text\((?<text>.*?)\)'
    r'(?:.*?backgroundColor:\s*(?<color>[a-zA-Z0-9_\.]+))?.*?\)\s*,?\s*\);',
    dotAll: true,
  );

  for (var file in files) {
    if (file.path.endsWith('notification_helper.dart')) continue;

    String content = file.readAsStringSync();
    if (!content.contains('showSnackBar')) continue;

    String newContent = content.replaceAllMapped(pattern, (match) {
      RegExpMatch regMatch = match as RegExpMatch;
      String? ctx = regMatch.namedGroup('ctx');
      String? messenger = regMatch.namedGroup('messenger');
      String? text = regMatch.namedGroup('text');
      String? color = regMatch.namedGroup('color');

      String contextVar = ctx ?? 'context';
      if (messenger != null && messenger.isNotEmpty && ctx == null) {
        // Just fallback to 'context' assuming the method has it
        contextVar = 'context';
      }

      String isError = 'false';
      if (color != null && (color.toLowerCase().contains('error') || color.toLowerCase().contains('red') || color.toLowerCase().contains('orange'))) {
        isError = 'true';
      }

      return 'NotificationHelper.showToast($contextVar, $text, isError: $isError);';
    });

    if (newContent != content) {
      if (!newContent.contains('NotificationHelper')) {
        int lastImportIdx = newContent.lastIndexOf("import '");
        if (lastImportIdx != -1) {
          int endOfLine = newContent.indexOf('\n', lastImportIdx);
          newContent =
              '${newContent.substring(0, endOfLine + 1)}import \'../core/notification_helper.dart\';\n${newContent.substring(endOfLine + 1)}';
        } else {
          newContent = "import '../core/notification_helper.dart';\n$newContent";
        }
      }
      file.writeAsStringSync(newContent);
      // ignore: avoid_print
      print('Updated ${file.path}');
    }
  }
}
