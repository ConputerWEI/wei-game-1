import json
import shutil

import pytest

from tools.sync_data import sync
from tools.validate_data import ROOT, TABLES, validate


@pytest.fixture()
def source(tmp_path):
    return shutil.copytree(ROOT / "data", tmp_path / "data")


def test_runtime_copy(tmp_path, source):
    target = tmp_path / 'build'
    index = sync(source, target)
    assert set(index['tables']) == set(TABLES) == {
        'martial_arts', 'meridians', 'items', 'npcs', 'maps', 'dialogues', 'quests',
        'progression', 'first_chapter',
    }
    for name, uri in index['tables'].items():
        assert uri == f'res://generated/data/{name}.json'
        assert (target / (name + '.json')).read_bytes() == (source / (name + '.json')).read_bytes()
    assert not (target / 'schemas').exists()
    (target / 'obsolete.json').touch()
    assert sync(source, target) == index
    assert not (target / 'obsolete.json').exists()


@pytest.mark.parametrize('table,keys,new', [
    ('martial_arts', ('skill_boyu', 'damage'), -1),
    ('meridians', (1, 'requires'), 'mer_atk_2'),
    ('meridians', (0, 'bonus'), {'hp': 5}),
    ('meridians', (0, 'bonus'), {'posture': 50}),
    ('meridians', (1, 'bonus'), {'posture': 4}),
    ('npcs', ('ally_su', 'skills', 0), 'skill_missing'),
    ('dialogues', ('e01_letter_pickup', 'speaker_id'), 'npc_ghost'),
    ('dialogues', ('e01_letter_pickup', 'lines', 0), '{player_wrong}'),
    ('items', ('item_chipped_bowl', 'id'), 'item_mismatch'),
    ('maps', ('qixi_bamboo', 'battle', 'spawns', 'mc_shen'), [6, 5]),
    ('maps', ('qixi_bamboo', 'battle', 'spawns', 'npc_ajiu'), [4, 5]),
    ('maps', ('qixi_bamboo', 'battle', 'gongs'), 3),
    ('maps', ('qixi_bamboo', 'exits', 0), 'unknown_map'),
    ('quests', ('q_herb', 'items', 0), 'item_nothing'),
    ('quests', ('q_ferry', 'routes', 'rescue', 'clue'), 'luoyang_rubbing'),
    ('progression', ('growth', 'thresholds'), []),
    ('progression', ('growth', 'thresholds'), [1, 40]),
    ('progression', ('growth', 'thresholds'), [0, 80, 40]),
    ('progression', ('growth', 'thresholds'), [0, 40, 40]),
    ('progression', ('growth', 'hp_per_level'), -1),
    ('progression', ('rewards', 'unknown'), {'xp': 1, 'items': [], 'arts': []}),
    ('progression', ('rewards', 'chapter', 'xp'), 201),
    ('progression', ('rewards', 'chapter', 'items', 1), 'item_missing'),
    ('progression', ('rewards', 'chapter', 'items', 1), 'item_seal1'),
    ('progression', ('rewards', 'swallow', 'arts', 0), 'skill_missing'),
    ('progression', ('rewards', 'start', 'arts', 1), 'skill_boyu'),
    ('progression', ('rewards', 'q_spear_turnin', 'items'), []),
    ('progression', ('gear', 'item_huilan', 'id'), 'item_cuff'),
    ('progression', ('gear', 'item_cuff', 'name'), '错名护腕'),
    ('progression', ('gear', 'item_saddle', 'slot'), 'mount'),
    ('progression', ('gear', 'item_token', 'bonus'), {'luck': 1}),
    ('first_chapter', ('door', 'body'), ''),
    ('first_chapter', ('end_rescue', 'record'), '字' * 40),
    ('first_chapter', ('end_ledger', 'body'), '遗漏签簿回声'),
    ('first_chapter', ('door', 'actions', 0, 'label'), ''),
    ('first_chapter', ('door', 'actions', 0, 'id'), ''),
    ('first_chapter', ('door', 'actions', 0), {'id': 'enter'}),
    ('first_chapter', ('hall', 'actions', 1, 'id'), 'tables'),
    ('first_chapter', ('hall', 'actions'), [{'id': str(i), 'label': str(i)} for i in range(5)]),
])
def test_reject_invalid(source, table, keys, new):
    f = source / (table + '.json')
    values = json.loads(f.read_text(encoding='utf8'))
    row = values
    for key in keys[:-1]:
        row = row[key]
    row[keys[-1]] = new
    f.write_text(json.dumps(values), encoding='utf8')
    with pytest.raises(ValueError):
        validate(source)


def test_invalid_sync_preserves_last_good(source, tmp_path):
    target = tmp_path / 'build'
    sync(source, target)
    before = {p.name: p.read_bytes() for p in target.iterdir()}
    (source / 'maps.json').write_text('{"a":1, "a":2}', encoding='utf8')
    with pytest.raises(ValueError, match='duplicate key'):
        sync(source, target)
    assert before == {p.name: p.read_bytes() for p in target.iterdir()}


def test_prologue_scope():
    t = validate()
    assert len(t['meridians']) == 12
    assert len(t['martial_arts']) == 16
    assert t['martial_arts']['assist_yinzhen']['range'] == 3
    assert t['martial_arts']['assist_guojiang']['damage'] == 12
    assert sum(v['role'] == 'resident' for v in t['npcs'].values()) == 6
    assert sum(v['role'] == 'companion' for v in t['npcs'].values()) == 2
    assert {row['branch'] for row in t['meridians']} == set('攻防灵奇')
    assert set(t['dialogues']) == {k for row in t['quests'].values() for k in row['dialogues']}
    assert '{player_name}' in ''.join(t['dialogues']['e02_inn_delivery']['lines'])


def test_chapter_actions_and_rewards():
    tables = validate()
    pages = tables['first_chapter']
    rewards = tables['progression']['rewards']
    # Most choices name the next page. Only these commands are rerouted by FirstChapter.
    commands = {'enter', 'sit', 'goose', 'cormorant', 'rope', 'whistle', 'finish', 'back', 'registry'}
    for identity in ('hidden', 'guarantor'):
        assert [a['id'] for a in pages[f'registry_{identity}']['actions']] == ['back']
    for route in ('rescue', 'ledger'):
        assert {a['id'] for a in pages[f'end_{route}']['actions']} == {'sides', 'registry'}
    for key, page in pages.items():
        assert all(a['id'] in pages or a['id'] in commands for a in page['actions']), key
        assert bool(page['actions']) == (key != 'battle'), key
    for route in ('rescue', 'ledger'):
        assert {f'{prefix}_{route}' for prefix in ('welcome', 'seat', 'end')} <= pages.keys()
    for key in ('chase', 'debt', 'horses'):
        assert {a['id'] for a in pages[key]['actions']} <= rewards.keys()
    assert {'skill_boyu', 'skill_koumen'} <= set(rewards['start']['arts'])
    assert 'skill_guifan' not in rewards['start']['arts']
    assert 'skill_guifan' in rewards['e04_ambush_jade']['arts']
    assert 'skill_zhiyan' in rewards['swallow']['arts']
    assert 'skill_zheyan' in rewards['chapter']['arts']
