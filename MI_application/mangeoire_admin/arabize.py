#!/usr/bin/env python3
"""Run from the project root (the folder containing pubspec.yaml):
    python arabize.py            # wraps known English UI texts with tr('...')
    python arabize.py --dry      # only report
Safe to re-run (already wrapped texts are skipped). Needs lib/core/ar_strings.dart."""
import os, re, sys

DRY = '--dry' in sys.argv
LIB = 'lib'
ar_src = open(os.path.join(LIB, 'core', 'ar_strings.dart'), encoding='utf-8').read()
keys = set()
for m in re.finditer(r"^\s*'((?:[^'\\\n]|\\.)*)'\s*:", ar_src, re.M):
    keys.add(m.group(1))

SKIP_FILES = {'ar_strings.dart', 'sa_strings.dart', 'strings.dart', 'config.dart', 'theme.dart',
              'api_client.dart', 'session.dart', 'main.dart'}
SKIP_DIRS = ('models', 'services')
SKIP_LINE = re.compile(r"\bcase\b|RegExp|^\s*import |fontFamily|Key\(|\bprint\(|debugPrint|\bthrow\b|Exception\(|FormatException|\[api\]|\btr\(")
lit = re.compile(r"'((?:[^'\\\n$]|\\.)*)'")

changed = 0
for root, _, files in os.walk(LIB):
    rel_root = os.path.relpath(root, LIB).replace('\\', '/')
    if rel_root.split('/')[0] in SKIP_DIRS:
        continue
    for fn in files:
        if not fn.endswith('.dart') or fn in SKIP_FILES:
            continue
        path = os.path.join(root, fn)
        src = open(path, encoding='utf-8').read()
        out, n = [], 0
        for line in src.split('\n'):
            if SKIP_LINE.search(line) or line.lstrip().startswith('//'):
                out.append(line); continue
            def rep(m):
                global n
                s = m.group(1)
                before = line[:m.start()].rstrip()
                after = line[m.end():].lstrip()
                if before.endswith(('==', '!=')) or after.startswith(('==', '!=')):
                    return m.group(0)
                if s in keys:
                    n += 1
                    return "tr('%s')" % s
                return m.group(0)
            new = lit.sub(rep, line)
            if new != line:
                new = new.replace('const ', '')  # tr() is not a compile-time constant
            out.append(new)
        if n:
            text = '\n'.join(out)
            if 'core/sa_strings.dart' not in text:
                rel = os.path.relpath(os.path.join(LIB, 'core', 'sa_strings.dart'), root).replace('\\', '/')
                text = "import '%s';\n%s" % (rel, text)
            changed += 1
            print(('would patch ' if DRY else 'patched ') + path + ' (%d texts)' % n)
            if not DRY:
                open(path, 'w', encoding='utf-8', newline='\n').write(text)
print('files:', changed)