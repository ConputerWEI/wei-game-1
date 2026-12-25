"""Validate first. Publish only the runtime files to the generated directory."""
import json
from pathlib import Path
import tempfile

if __package__:
    from .validate_data import ROOT, validate
else:
    from validate_data import ROOT, validate


def sync(src=ROOT / 'data', target=ROOT / 'game/generated/data'):
    tables = validate(src)
    target.parent.mkdir(parents=True, exist_ok=True)
    if target.is_symlink() or (target.exists() and any(target.iterdir())
                               and not (target / 'index.json').is_file()):
        raise ValueError('Refusing to replace a non-generated directory')
    index = {'schema_version': 1, 'tables': {
        name: f'res://generated/data/{name}.json' for name in tables}}
    with tempfile.TemporaryDirectory(dir=target.parent, prefix='.sync-') as tmp:
        stage, backup = Path(tmp) / 'data', Path(tmp) / 'previous'
        stage.mkdir()
        for name, contents in {**tables, 'index': index}.items():
            (stage / (name + '.json')).write_text(
                json.dumps(contents, ensure_ascii=False, indent=2) + '\n', encoding='utf8')
        if target.exists():
            target.rename(backup)
        try:
            stage.rename(target)
        except OSError:
            if backup.exists():
                backup.rename(target)
            raise
    return index


if __name__ == '__main__':
    try:
        print(f"Synced {len(sync()['tables'])} tables to game/generated/data")
    except (ValueError, OSError) as error:
        raise SystemExit(str(error))
