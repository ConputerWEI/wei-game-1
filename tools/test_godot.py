"""Run the real Godot project with temporary app data, never a player's save slots."""
from pathlib import Path
import os
import shutil
import subprocess
import tempfile
import uuid

if __package__:
    from .sync_data import ROOT, sync
else:
    from sync_data import ROOT, sync


def run():
    godot = os.getenv('GODOT') or shutil.which('godot') or '/Applications/Godot.app/Contents/MacOS/Godot'
    with tempfile.TemporaryDirectory(prefix='wei_game_') as directory:
        base = Path(directory)
        game = shutil.copytree(ROOT / 'game', base / 'game',
                               ignore=shutil.ignore_patterns('.godot', 'generated'))
        sync(target=game / 'generated' / 'data')
        project = game / 'project.godot'
        cfg = project.read_text(encoding='utf8')
        # config/name fixes the user:// namespace even if the OS ignores HOME.
        prefix = 'wei_test_' + uuid.uuid4().hex
        cfg = '\n'.join(f'config/name="{prefix}"' if l.startswith('config/name=') else l
                        for l in cfg.splitlines())
        if prefix not in cfg or 'config/use_custom_user_dir=true' in cfg:
            raise RuntimeError("Cannot isolate test saves.")
        project.write_text(cfg+'\n', encoding='utf8')
        env = dict(os.environ, HOME=directory, XDG_DATA_HOME=directory,
                   APPDATA=directory, LOCALAPPDATA=directory)
        def invoke(args, marker=None):
            cmd = [godot, '--headless', '--path', str(game), *args]
            result = subprocess.run(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                    timeout=180, encoding='utf8', errors='replace')
            if result.returncode or 'ERROR:' in result.stdout or (marker and marker not in result.stdout):
                raise SystemExit(result.stdout[-5000:] + f'\nFailed: {args}')
            print(next((line for line in result.stdout.splitlines() if marker and marker in line), 'OK ' + ' '.join(args)))
        invoke(['--editor', '--quit'])
        invoke(['--quit-after', '8'])
        invoke(['--script', str(ROOT / 'tests/demo_slots.gd'), '--', '--demo-test'], 'DEMO_SLOTS_PASS')
        for name in ('combat_rules', 'combat_controller', 'companion_training', 'companion_gifts', 'meridian_integration',
                     'actor_motion', 'martial_loadout', 'first_chapter', 'feedback_bounds', 'opening'):
            invoke(['--script', str(ROOT / f'tests/{name}.gd')], name.upper() + '_PASS')
        invoke(['--fixed-fps', '60', '--quit-after', '16000', '--script', str(ROOT / 'tests/auto_battle.gd')],
               'AUTO_BATTLE_PASS')
        invoke(['--fixed-fps', '60', '--quit-after', '6000', '--script', str(ROOT / 'tests/cart_guard.gd')],
               'CART_GUARD_PASS')
        invoke(['--fixed-fps', '60', '--quit-after', '14000', '--script', str(ROOT / 'tests/chapter_demo.gd')],
               'CHAPTER_DEMO_PASS')
        invoke(['--fixed-fps', '60', '--quit-after', '1600', '--script', str(ROOT / 'tests/strike_presentation.gd')],
               'STRIKE_PRESENTATION_PASS')
        invoke(['--fixed-fps', '60', '--quit-after', '1000', '--script', str(ROOT / 'tests/place_title.gd')],
               'PLACE_TITLE_PASS')
        for name in ('map_return', 'combat_review', 'extra_path'):
            invoke(['--fixed-fps', '60', '--quit-after', '3600', '--script', str(ROOT / f'tests/{name}.gd')],
                   name.upper() + '_PASS')
        for teacher in ('lu', 'su'):
            invoke(['--fixed-fps', '60', '--quit-after', '2400', '--script', str(ROOT / 'tests/mentor_journey.gd'),
                    '--', teacher], 'MENTOR_JOURNEY_PASS')
        for name, frames in [('lineage_test',500), ('plain_battle_test', 500), ('plain_arts_test', 500), ('luoyang_journey',6200),
                             ('wudang_journey', 18500), ('wudang_hit_test', 400), ('wudang_battle_test', 400),
                             ('mentor_paths_test', 500), ('sect_moves_test', 450), ('sect_battle_test', 600), ('night_opening', 9400), ('bell_trial_test', 600), ('victory_notes', 4000),
                             ('lesson_book', 3000), ('road_walk', 3000), ('river_events', 4600)]:
            marker = 'BELL_TRIAL_PASS' if name == 'bell_trial_test' else name.removesuffix('_test').upper() + '_PASS'
            invoke(['--fixed-fps', '60', '--quit-after', str(frames), '--script', str(ROOT / f'tests/{name}.gd')],
                   marker)
        for route in ('rescue', 'ledger'):
            invoke(['--fixed-fps', '60', '--quit-after', '20000', '--script', str(ROOT / 'tests/chapter_journey.gd'),
                    '--', '--through', '--' + route, *(['--trail'] if route == 'ledger' else [])], 'CHAPTER_JOURNEY_PASS route=' + route)
        invoke(['--script', str(ROOT / 'tests/godot_smoke_slice1a.gd')], 'SMOKE_SLICE1A_PASS')
        invoke(['--script', str(ROOT / 'tests/town_visibility.gd')], 'TOWN_VISIBILITY_PASS')
        invoke(['--script', str(ROOT / 'tests/ferry_integration.gd')], 'FERRY_INTEGRATION_PASS')


if __name__ == '__main__':
    run()
