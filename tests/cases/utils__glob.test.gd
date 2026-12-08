extends RefCounted

# Expected output copied from tests/fixtures/file_selection/<name>/expected/.
# Lists are in the order the CLI prints them (LC_ALL=C sort).

const BASIC_ANDROID: PackedStringArray = [
	'export_presets.cfg',
	'icon.svg',
	'icon.svg.import',
	'project.godot',
	'scenes/main.tscn',
	'scripts/player.gd',
]
const BASIC_IOS: PackedStringArray = [
	'export_presets.cfg',
	'icon.svg',
	'icon.svg.import',
	'project.godot',
	'scenes/main.tscn',
	'scripts/player.gd',
]
const BASIC_WARNINGS: PackedStringArray = [
	'No file globs configured in shipthis.json; using defaults. Learn more: https://shipth.is/docs/guides/controlling-uploaded-files',
]

const NEW_GLOBS_ANDROID: PackedStringArray = [
	'addons/tool/build/output.txt',
	'addons/tool/plugin.cfg',
	'android/build/build.gradle',
	'android/build/src/com/godot/game/GodotApp.java',
	'android/plugins/MyPlugin.gdap',
	'art/source.psd',
	'assets/My File (1).png',
	'assets/ünïcode.png',
	'buildings/house.tscn',
	'docs/notes.md',
	'export_presets.cfg',
	'game.xcarchive/Info.plist',
	'icon.svg',
	'icon.svg.import',
	'project.godot',
	'scenes/main.tscn',
	'scripts/player.gd',
]
const NEW_GLOBS_IOS: PackedStringArray = [
	'addons/tool/build/output.txt',
	'addons/tool/plugin.cfg',
	'art/source.psd',
	'assets/My File (1).png',
	'assets/ünïcode.png',
	'buildings/house.tscn',
	'docs/notes.md',
	'export_presets.cfg',
	'game.ipa',
	'game.xcarchive/Info.plist',
	'icon.svg',
	'icon.svg.import',
	'ios/plugins/MyPlugin/MyPlugin.gdip',
	'project.godot',
	'scenes/main.tscn',
	'scripts/player.gd',
]
const NEW_GLOBS_WARNINGS: PackedStringArray = []

const OLD_DEFAULT_GLOBS_ANDROID: PackedStringArray = [
	'addons/tool/build/output.txt',
	'addons/tool/plugin.cfg',
	'android/build/build.gradle',
	'android/build/src/com/godot/game/GodotApp.java',
	'android/plugins/MyPlugin.gdap',
	'art/source.psd',
	'assets/My File (1).png',
	'assets/ünïcode.png',
	'buildings/house.tscn',
	'docs/notes.md',
	'export_presets.cfg',
	'game.xcarchive/Info.plist',
	'icon.svg',
	'icon.svg.import',
	'project.godot',
	'scenes/main.tscn',
	'scripts/player.gd',
]
const OLD_DEFAULT_GLOBS_IOS: PackedStringArray = [
	'addons/tool/build/output.txt',
	'addons/tool/plugin.cfg',
	'art/source.psd',
	'assets/My File (1).png',
	'assets/ünïcode.png',
	'buildings/house.tscn',
	'docs/notes.md',
	'export_presets.cfg',
	'game.ipa',
	'game.xcarchive/Info.plist',
	'icon.svg',
	'icon.svg.import',
	'ios/plugins/MyPlugin/MyPlugin.gdip',
	'project.godot',
	'scenes/main.tscn',
	'scripts/player.gd',
]
const OLD_DEFAULT_GLOBS_WARNINGS: PackedStringArray = [
	'The default exclude globs in shipthis.json are out of date - using the new defaults. Replace globs.base.exclude in shipthis.json to remove this warning. Learn more: https://shipth.is/docs/guides/controlling-uploaded-files',
]

const CUSTOM_GLOBS_ANDROID: PackedStringArray = [
	'.DS_Store',
	'.cxx/x.o',
	'.env',
	'.gradle/cache.bin',
	'.idea/workspace.xml',
	'.import/old.import',
	'.nomedia',
	'.vscode/settings.json',
	'Thumbs.db',
	'addons/tool/build/output.txt',
	'addons/tool/plugin.cfg',
	'android/build/assetPacks/build/output.bin',
	'android/build/build.gradle',
	'android/build/build/intermediates/classes.dex',
	'android/build/src/com/godot/game/GodotApp.java',
	'android/plugins/MyPlugin.gdap',
	'art/.DS_Store',
	'art/scratch.tmp',
	'art/source.psd',
	'art/sprite.png~',
	'assets/My File (1).png',
	'assets/ünïcode.png',
	'buildings/house.tscn',
	'data_game/x.bin',
	'export_credentials.cfg',
	'export_presets.cfg',
	'game.aab',
	'game.apk',
	'game.xcarchive/Info.plist',
	'icon.svg',
	'icon.svg.import',
	'local.properties',
	'logs/debug.log',
	'mono_crash.1.json',
	'my.iml',
	'notes.log',
	'project.godot',
	'release.keystore',
	'scenes/main.tscn',
	'scratch.tmp',
	'scripts/player.gd',
	'shipthis-old.zip',
	'translations/text.en.translation',
]
const CUSTOM_GLOBS_IOS: PackedStringArray = [
	'.DS_Store',
	'.cxx/x.o',
	'.env',
	'.gradle/cache.bin',
	'.idea/workspace.xml',
	'.import/old.import',
	'.nomedia',
	'.vscode/settings.json',
	'Thumbs.db',
	'addons/tool/build/output.txt',
	'addons/tool/plugin.cfg',
	'art/.DS_Store',
	'art/scratch.tmp',
	'art/source.psd',
	'art/sprite.png~',
	'assets/My File (1).png',
	'assets/ünïcode.png',
	'buildings/house.tscn',
	'data_game/x.bin',
	'export_credentials.cfg',
	'export_presets.cfg',
	'game.aab',
	'game.apk',
	'game.ipa',
	'game.xcarchive/Info.plist',
	'icon.svg',
	'icon.svg.import',
	'ios/plugins/MyPlugin/MyPlugin.gdip',
	'local.properties',
	'logs/debug.log',
	'mono_crash.1.json',
	'my.iml',
	'notes.log',
	'project.godot',
	'release.keystore',
	'scenes/main.tscn',
	'scratch.tmp',
	'scripts/player.gd',
	'shipthis-old.zip',
	'translations/text.en.translation',
]
const CUSTOM_GLOBS_WARNINGS: PackedStringArray = []

const LEGACY_DEFAULT_ANDROID: PackedStringArray = [
	'addons/tool/build/output.txt',
	'addons/tool/plugin.cfg',
	'android/build/build.gradle',
	'android/build/src/com/godot/game/GodotApp.java',
	'android/plugins/MyPlugin.gdap',
	'art/source.psd',
	'assets/My File (1).png',
	'assets/ünïcode.png',
	'buildings/house.tscn',
	'docs/notes.md',
	'export_presets.cfg',
	'game.xcarchive/Info.plist',
	'icon.svg',
	'icon.svg.import',
	'project.godot',
	'scenes/main.tscn',
	'scripts/player.gd',
]
const LEGACY_DEFAULT_IOS: PackedStringArray = [
	'addons/tool/build/output.txt',
	'addons/tool/plugin.cfg',
	'art/source.psd',
	'assets/My File (1).png',
	'assets/ünïcode.png',
	'buildings/house.tscn',
	'docs/notes.md',
	'export_presets.cfg',
	'game.ipa',
	'game.xcarchive/Info.plist',
	'icon.svg',
	'icon.svg.import',
	'ios/plugins/MyPlugin/MyPlugin.gdip',
	'project.godot',
	'scenes/main.tscn',
	'scripts/player.gd',
]
const LEGACY_DEFAULT_WARNINGS: PackedStringArray = [
	'Using legacy default globs - you should upgrade to the new globs. Learn more: https://shipth.is/docs/guides/controlling-uploaded-files',
]

const LEGACY_CUSTOM_ANDROID: PackedStringArray = [
	'.DS_Store',
	'.cxx/x.o',
	'.env',
	'.gradle/cache.bin',
	'.idea/workspace.xml',
	'.import/old.import',
	'.nomedia',
	'.vscode/settings.json',
	'Thumbs.db',
	'addons/tool/build/output.txt',
	'addons/tool/plugin.cfg',
	'android/build/assetPacks/build/output.bin',
	'android/build/build.gradle',
	'android/build/build/intermediates/classes.dex',
	'android/build/src/com/godot/game/GodotApp.java',
	'android/plugins/MyPlugin.gdap',
	'art/.DS_Store',
	'art/scratch.tmp',
	'art/source.psd',
	'art/sprite.png~',
	'assets/My File (1).png',
	'assets/ünïcode.png',
	'buildings/house.tscn',
	'data_game/x.bin',
	'export_credentials.cfg',
	'export_presets.cfg',
	'game.aab',
	'game.apk',
	'game.ipa',
	'game.xcarchive/Info.plist',
	'icon.svg',
	'icon.svg.import',
	'ios/plugins/MyPlugin/MyPlugin.gdip',
	'local.properties',
	'logs/debug.log',
	'mono_crash.1.json',
	'my.iml',
	'notes.log',
	'project.godot',
	'release.keystore',
	'scenes/main.tscn',
	'scratch.tmp',
	'scripts/player.gd',
	'shipthis-old.zip',
	'translations/text.en.translation',
]
const LEGACY_CUSTOM_IOS: PackedStringArray = [
	'.DS_Store',
	'.cxx/x.o',
	'.env',
	'.gradle/cache.bin',
	'.idea/workspace.xml',
	'.import/old.import',
	'.nomedia',
	'.vscode/settings.json',
	'Thumbs.db',
	'addons/tool/build/output.txt',
	'addons/tool/plugin.cfg',
	'android/build/assetPacks/build/output.bin',
	'android/build/build.gradle',
	'android/build/build/intermediates/classes.dex',
	'android/build/src/com/godot/game/GodotApp.java',
	'android/plugins/MyPlugin.gdap',
	'art/.DS_Store',
	'art/scratch.tmp',
	'art/source.psd',
	'art/sprite.png~',
	'assets/My File (1).png',
	'assets/ünïcode.png',
	'buildings/house.tscn',
	'data_game/x.bin',
	'export_credentials.cfg',
	'export_presets.cfg',
	'game.aab',
	'game.apk',
	'game.ipa',
	'game.xcarchive/Info.plist',
	'icon.svg',
	'icon.svg.import',
	'ios/plugins/MyPlugin/MyPlugin.gdip',
	'local.properties',
	'logs/debug.log',
	'mono_crash.1.json',
	'my.iml',
	'notes.log',
	'project.godot',
	'release.keystore',
	'scenes/main.tscn',
	'scratch.tmp',
	'scripts/player.gd',
	'shipthis-old.zip',
	'translations/text.en.translation',
]
const LEGACY_CUSTOM_WARNINGS: PackedStringArray = [
	'Using legacy custom file selection globs - you should upgrade to the new globs. Learn more: https://shipth.is/docs/guides/controlling-uploaded-files',
]


static func matches_the_cli_file_selection_for_basic(ctx) -> void:
	var dir = ctx.get_fixture_project('file_selection/basic')

	ctx.expect(ShipThisGlob.get_files_to_ship(dir, 'android'), BASIC_ANDROID)
	ctx.expect(ShipThisGlob.get_warnings(dir, 'android'), BASIC_WARNINGS)
	ctx.expect(ShipThisGlob.get_files_to_ship(dir, 'ios'), BASIC_IOS)
	ctx.expect(ShipThisGlob.get_warnings(dir, 'ios'), BASIC_WARNINGS)


static func matches_the_cli_file_selection_for_new_globs(ctx) -> void:
	var dir = ctx.get_fixture_project('file_selection/new_globs')

	ctx.expect(ShipThisGlob.get_files_to_ship(dir, 'android'), NEW_GLOBS_ANDROID)
	ctx.expect(ShipThisGlob.get_warnings(dir, 'android'), NEW_GLOBS_WARNINGS)
	ctx.expect(ShipThisGlob.get_files_to_ship(dir, 'ios'), NEW_GLOBS_IOS)
	ctx.expect(ShipThisGlob.get_warnings(dir, 'ios'), NEW_GLOBS_WARNINGS)


static func matches_the_cli_file_selection_for_old_default_globs(ctx) -> void:
	var dir = ctx.get_fixture_project('file_selection/old_default_globs')

	ctx.expect(ShipThisGlob.get_files_to_ship(dir, 'android'), OLD_DEFAULT_GLOBS_ANDROID)
	ctx.expect(ShipThisGlob.get_warnings(dir, 'android'), OLD_DEFAULT_GLOBS_WARNINGS)
	ctx.expect(ShipThisGlob.get_files_to_ship(dir, 'ios'), OLD_DEFAULT_GLOBS_IOS)
	ctx.expect(ShipThisGlob.get_warnings(dir, 'ios'), OLD_DEFAULT_GLOBS_WARNINGS)


static func matches_the_cli_file_selection_for_custom_globs(ctx) -> void:
	var dir = ctx.get_fixture_project('file_selection/custom_globs')

	ctx.expect(ShipThisGlob.get_files_to_ship(dir, 'android'), CUSTOM_GLOBS_ANDROID)
	ctx.expect(ShipThisGlob.get_warnings(dir, 'android'), CUSTOM_GLOBS_WARNINGS)
	ctx.expect(ShipThisGlob.get_files_to_ship(dir, 'ios'), CUSTOM_GLOBS_IOS)
	ctx.expect(ShipThisGlob.get_warnings(dir, 'ios'), CUSTOM_GLOBS_WARNINGS)


static func matches_the_cli_file_selection_for_legacy_default(ctx) -> void:
	var dir = ctx.get_fixture_project('file_selection/legacy_default')

	ctx.expect(ShipThisGlob.get_files_to_ship(dir, 'android'), LEGACY_DEFAULT_ANDROID)
	ctx.expect(ShipThisGlob.get_warnings(dir, 'android'), LEGACY_DEFAULT_WARNINGS)
	ctx.expect(ShipThisGlob.get_files_to_ship(dir, 'ios'), LEGACY_DEFAULT_IOS)
	ctx.expect(ShipThisGlob.get_warnings(dir, 'ios'), LEGACY_DEFAULT_WARNINGS)


static func matches_the_cli_file_selection_for_legacy_custom(ctx) -> void:
	var dir = ctx.get_fixture_project('file_selection/legacy_custom')

	ctx.expect(ShipThisGlob.get_files_to_ship(dir, 'android'), LEGACY_CUSTOM_ANDROID)
	ctx.expect(ShipThisGlob.get_warnings(dir, 'android'), LEGACY_CUSTOM_WARNINGS)
	ctx.expect(ShipThisGlob.get_files_to_ship(dir, 'ios'), LEGACY_CUSTOM_IOS)
	ctx.expect(ShipThisGlob.get_warnings(dir, 'ios'), LEGACY_CUSTOM_WARNINGS)
