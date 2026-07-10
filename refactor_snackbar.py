import os
import re

def process_file(filepath):
    with open(filepath, 'r', encoding='utf-8') as f:
        content = f.read()

    original_content = content

    # Regex to match showSnackBar
    # It looks for: ScaffoldMessenger.of(context_var).showSnackBar( ... )
    # OR scaffoldMessenger.showSnackBar( ... )
    # It needs to extract:
    # 1. The context variable if available, or just use 'context' or 'ctx' if it can guess.
    # 2. The Text('...') inside content
    # 3. The backgroundColor to determine if it's an error.

    # Pattern explanation:
    # (?:ScaffoldMessenger\.of\(([^)]+)\)|scaffoldMessenger)\.showSnackBar\(\s*(?:const\s*)?SnackBar\(\s*content:\s*Text\((.*?)\).*?(?:backgroundColor:\s*([^,]+),)?\s*\),?\s*\);?
    
    # Actually, a simpler way is to find SnackBar and replace it manually by reading the AST, but Python can't read Dart AST easily.
    # Let's try to match blocks.
    
    pattern = re.compile(
        r'(?:ScaffoldMessenger\.of\((?P<ctx>[^)]+)\)|(?P<messenger>\w*scaffoldMessenger\w*))'
        r'\.showSnackBar\(\s*(?:const\s*)?SnackBar\(\s*content:\s*Text\((?P<text>.*?)\)'
        r'(?:.*?backgroundColor:\s*(?P<color>[a-zA-Z0-9_\.]+))?.*?\)\s*,?\s*\);',
        re.DOTALL
    )

    def replacer(match):
        ctx = match.group('ctx')
        messenger = match.group('messenger')
        text = match.group('text')
        color = match.group('color')

        # Determine context var
        context_var = ctx if ctx else 'context'
        if messenger and messenger != 'scaffoldMessenger':
             # fallback if we named it ctxMessenger or something
             pass
        elif messenger == 'scaffoldMessenger':
             # look for where scaffoldMessenger was defined to see what context it used.
             # but we can just guess 'context' since usually it's in a method where context is available.
             # Wait, some methods use 'ctx'. Let's check if 'ctx' is in the text nearby.
             pass

        is_error = 'false'
        if color and ('error' in color.lower() or 'red' in color.lower() or 'orange' in color.lower()):
            is_error = 'true'

        return f'NotificationHelper.showToast({context_var}, {text}, isError: {is_error});'

    new_content = pattern.sub(replacer, content)

    # If changes were made, make sure NotificationHelper is imported
    if new_content != content:
        if 'NotificationHelper' not in new_content:
            # Add import after other imports
            import_statement = "import '../core/notification_helper.dart';\n"
            # find last import
            last_import_idx = new_content.rfind("import '")
            if last_import_idx != -1:
                end_of_line = new_content.find('\n', last_import_idx)
                new_content = new_content[:end_of_line+1] + import_statement + new_content[end_of_line+1:]
            else:
                new_content = import_statement + new_content

        with open(filepath, 'w', encoding='utf-8') as f:
            f.write(new_content)
        print(f"Updated {filepath}")

def main():
    lib_dir = 'lib'
    for root, dirs, files in os.walk(lib_dir):
        for file in files:
            if file.endswith('.dart') and file != 'notification_helper.dart':
                process_file(os.path.join(root, file))

if __name__ == '__main__':
    main()
