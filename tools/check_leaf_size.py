from pathlib import Path

root = Path(__file__).resolve().parents[1]
app = root / 'apps/flutter/app'
production = [
    app / 'lib/main.dart', app / 'lib/ui/main/OperitApp.dart',
    app / 'lib/ui/window/DetachedChatWindowApp.dart',
    app / 'lib/ui/common/markdown/EnhancedTableBlock.dart',
    *sorted((app / 'lib/ui/prototype').glob('*.dart')),
    *sorted((app / 'lib/ui/agent').glob('*.dart')),
    root / 'tools/build_scripts/leaf_icons.py',
]
validation = [
    *sorted((app / 'test').glob('leaf*test.dart')), Path(__file__),
    root / '.github/workflows/android-leaf-build.yml',
    root / '.github/workflows/leaf-agent-validate.yml',
    root / 'tools/leaf_agent_codegen/Cargo.toml',
    root / 'tools/leaf_agent_codegen/src/main.rs',
]
size = lambda files: sum(path.stat().st_size for path in files)
shipping, total = size(production), size(production + validation)
for label, current, original in [('Production', shipping, 172756), ('Including validation', total, 229780)]:
    print(f'{label}: {current} / {original} bytes; delta {current - original:+d}')
if shipping >= 172756 or total >= 229780:
    raise SystemExit('Source is not smaller than the captured baseline; simplify again')
