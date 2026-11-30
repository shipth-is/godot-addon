#!/usr/bin/env python3
# Writes the test projects (<name>/project/). Each file contains its own path.
# Then run update_expected.sh to write the expected file lists.
import json, os

ROOT = os.path.dirname(os.path.abspath(__file__))

PROJECT_GODOT = 'config_version=5\n\n[application]\n\nconfig/name="{name}"\nconfig/features=PackedStringArray("4.5")\n'

# LEGACY_DEFAULT_IGNORED_FILES_GLOBS in the CLI: the old default excludes
LEGACY_IGNORED = ['.git', '.gitignore', 'shipthis.json', 'shipthis-*.zip', '.godot/**', '.nomedia', '.import/**',
    'export.cfg', 'export_credentials.cfg', '*.translation', '.mono/**', 'data_*/**', 'mono_crash.*.json',
    '*.apk', '*.aab', '.DS_Store', 'Thumbs.db', '*.iml', '.idea/', '.vscode/', '.gradle/', '**/build/',
    'local.properties', '*.jks', '*.keystore', 'keystore.properties', '.cxx/', '.externalNativeBuild/',
    '*.log', '*.tmp', '*.temp', '*.swp', '*.swo', '*~', '.env']

# DEFAULT_EXCLUDE_GLOBS in the CLI (0.1.64, cli#303)
NEW_EXCLUDE = ['.git', '.gitignore', 'shipthis.json', 'shipthis-*.zip', '.godot/**', '.nomedia', '.import/**',
    'export.cfg', 'export_credentials.cfg', '**/*.translation', '.mono/**', 'data_*/**', 'mono_crash.*.json',
    '**/*.apk', '**/*.aab', '**/.DS_Store', '**/Thumbs.db', '**/*.iml', '**/.idea/**', '**/.vscode/**',
    '**/.gradle/**', 'android/build/build/**', 'android/build/*/build/**', '**/local.properties', '**/*.jks',
    '**/*.keystore', '**/keystore.properties', '**/.cxx/**', '**/.externalNativeBuild/**', '**/*.log',
    '**/*.tmp', '**/*.temp', '**/*.swp', '**/*.swo', '**/*~', '**/.env']

PLATFORM_RULES = {
    'android': {'include': [], 'exclude': ['ios/**', '*.ipa', '*.xcarchive']},
    'ios': {'include': [], 'exclude': ['android/**', '*.apk', '*.aab', '.gradle/**']},
}
OLD_DEFAULT_GLOBS = {'base': {'include': ['**/*'], 'exclude': LEGACY_IGNORED}, **PLATFORM_RULES}
NEW_DEFAULT_GLOBS = {'base': {'include': ['**/*'], 'exclude': NEW_EXCLUDE}, **PLATFORM_RULES}

COMMON = ['icon.svg', 'icon.svg.import', 'export_presets.cfg', 'scenes/main.tscn', 'scripts/player.gd',
    '.godot/uid_cache.bin', '.godot/imported/icon.svg-218a8f2b3041327d8a5756f3a245f83b.ctex',
    'export_credentials.cfg']

# Paths that test folder patterns, platform folders and the other default rules
EDGE = ['.idea/workspace.xml', '.vscode/settings.json', 'android/build/build.gradle',
    'android/build/src/com/godot/game/GodotApp.java', 'android/plugins/MyPlugin.gdap',
    'ios/plugins/MyPlugin/MyPlugin.gdip', 'addons/tool/plugin.cfg', 'addons/tool/build/output.txt',
    '.gradle/cache.bin', 'game.apk', 'game.aab', 'game.ipa', 'game.xcarchive/Info.plist', 'Thumbs.db',
    '.DS_Store', 'notes.log', 'scratch.tmp', '.env', 'release.keystore', 'local.properties',
    'assets/My File (1).png', 'assets/ünïcode.png', '.nomedia', 'data_game/x.bin', 'mono_crash.1.json',
    'translations/text.en.translation', 'art/sprite.png~', '.cxx/x.o', '.import/old.import',
    'shipthis-old.zip', 'docs/notes.md', 'art/source.psd', 'buildings/house.tscn', 'my.iml',
    # Gradle output inside the Android build template, and default rules on files in subfolders
    'android/build/build/intermediates/classes.dex', 'android/build/assetPacks/build/output.bin',
    'logs/debug.log', 'art/.DS_Store', 'art/scratch.tmp']

CUSTOM_EXCLUDE = ['.godot/**', 'shipthis.json', 'docs/**', '*.psd']

FIXTURES = {
    # shipthis.json with only the game: no globs, so the CLI uses the defaults and warns
    'basic': ({}, COMMON),
    # new format, set to the current defaults: no warning
    'new_globs': ({'globs': NEW_DEFAULT_GLOBS}, COMMON + EDGE),
    # new format with the old default excludes (written by CLI 0.1.63 and older): new defaults, with a warning
    'old_default_globs': ({'globs': OLD_DEFAULT_GLOBS}, COMMON + EDGE),
    # new format, custom: extra base exclude, and an ios rule that replaces the default ios rule
    'custom_globs': ({'globs': {
        'base': {'include': ['**/*'], 'exclude': CUSTOM_EXCLUDE},
        'ios': {'exclude': ['android/**']},
    }}, COMMON + EDGE),
    # old format, equal to the old defaults: treated as the new defaults, with a warning
    'legacy_default': ({'shippedFilesGlobs': ['**/*'], 'ignoredFilesGlobs': LEGACY_IGNORED}, COMMON + EDGE),
    # old format, custom: used as it is, no platform rules, with a warning
    'legacy_custom': ({'shippedFilesGlobs': ['**/*'], 'ignoredFilesGlobs': CUSTOM_EXCLUDE}, COMMON + EDGE),
}

for name, (config, files) in FIXTURES.items():
    p = os.path.join(ROOT, name, 'project')
    os.makedirs(p, exist_ok=True)
    with open(os.path.join(p, 'project.godot'), 'w') as f:
        f.write(PROJECT_GODOT.format(name=name))
    with open(os.path.join(p, 'shipthis.json'), 'w') as f:
        f.write(json.dumps(config, indent=2, ensure_ascii=False) + '\n')
    for rel in files:
        full = os.path.join(p, rel)
        os.makedirs(os.path.dirname(full), exist_ok=True)
        with open(full, 'w') as f:
            f.write(rel + '\n')
print('ok')
