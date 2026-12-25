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
    assert set(index['tables']) == set(TABLES)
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
    assert len(t['martial_arts']) == 14
    assert t['martial_arts']['assist_yinzhen']['range'] == 3
    assert t['martial_arts']['assist_guojiang']['damage'] == 12
    assert sum(v['role'] == 'resident' for v in t['npcs'].values()) == 6
    assert sum(v['role'] == 'companion' for v in t['npcs'].values()) == 2
    assert {row['branch'] for row in t['meridians']} == set('攻防灵奇')
    assert set(t['dialogues']) == {k for row in t['quests'].values() for k in row['dialogues']}
    assert '{player_name}' in ''.join(t['dialogues']['e02_inn_delivery']['lines'])
