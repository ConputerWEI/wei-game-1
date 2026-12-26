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
        'progression', 'first_chapter', 'wudang', 'luoyang', 'arts', 'lineage', 'battles',
    }
    for name, uri in index['tables'].items():
        assert uri == f'res://generated/data/{name}.json'
        assert (target / (name + '.json')).read_bytes() == (source / (name + '.json')).read_bytes()
    assert not (target / 'schemas').exists()
    (target / 'obsolete.json').touch()
    assert sync(source, target) == index
    assert not (target / 'obsolete.json').exists()


@pytest.mark.parametrize('table,keys,new', [
    ('battles', ('encounters', 'sect', 0, 'cell'), [4, 4]),
    ('battles', ('encounters', 'sect', 1, 'cell'), [15, 7]),
    ('battles', ('encounters', 'sect', 1, 'unit'), 'mistyped'),
    ('arts', ('outer', 1, 'grade'), '珍稀'),
    ('arts', ('pairs', 0, 'partner'), 'skill_missing'),
    ('lineage', ('太极拳',), ''),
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
    ('progression', ('teaching_gear', 'skill_xudengzhen'), 'item_cuff'),
    ('progression', ('teaching_gear', 'skill_xudengzhen'), 'item_wax_spear'),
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
    ('wudang', ('lines', 'typo'), ['旁白', '多余的分支。']),
    ('wudang', ('lines', 'rescue'), ['挑灯老汉']),
    ('wudang', ('lines', 'ledger'), ['知客', '查灯油钱？', '多一项']),
    ('wudang', ('lines', 'unknown', 0), '　'),
    ('wudang', ('lines', 'unknown', 1), None),
    ('wudang', ('lines', 'copy', 1), '字' * 39),
    ('wudang', ('lines', 'sleeve', 1), '昨日{player_name}也在。'),
    ('wudang', ('lines', 'reveal', 1), '上山。\n下山。'),
    ('wudang', ('battle', 'waves'), 2),
    ('wudang', ('battle', 'limit'), 0),
    ('wudang', ('battle', 'limit'), 1),
    ('wudang', ('battle', 'hp'), True),
    ('wudang', ('battle', 'posture'), -1),
    ('wudang', ('calls', 'last'), '长' * 13),
    ('wudang', ('calls', 'second'), '   '),
    ('wudang', ('battle', 'power'), 0.5),
    ('wudang', ('battle', 'hero_hp'), '96'),
    ('wudang', ('battle', 'hero_posture'), 0),
    ('wudang', ('battle', 'enemy_hp'), 12),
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


def test_wudang_no_portrait_required(source):
    path = source / 'wudang.json'
    story = json.loads(path.read_text(encoding='utf8'))
    story['lines']['unknown'] = ['山门外的声音', '请稍候。']
    path.write_text(json.dumps(story), encoding='utf8')
    assert validate(source)['wudang'] == story
    assert story['battle'] == {'waves': 3, 'hp': 64, 'posture': 42, 'limit': 3,
                               'power': 23, 'hero_hp': 96, 'hero_posture': 65}


def test_wudang_shortest_playable_limit(source):
    path = source / 'wudang.json'
    story = json.loads(path.read_text(encoding='utf8'))
    story['battle']['limit'] = 2
    path.write_text(json.dumps(story), encoding='utf8')
    assert validate(source)['wudang']['battle']['limit'] == 2


def test_wudang_verdict_speakers_and_consequences():
    lines = validate()['wudang']['lines']
    for key, speaker, detail in [
        ('cost', '顾守拙', '山道'), ('oath', '顾守拙', '后山'),
        ('escort_west', '掌勺师兄', '西巷'), ('escort_east', '落第书生', '东巷'),
        ('public_reward', '武当知客', '护送'), ('secret_reward', '顾守拙', '听钟岭'),
    ]:
        name, body = lines[key]
        assert name == speaker and detail in body, key


@pytest.mark.parametrize('section,field', [
    ('calls', 'chase'), ('lines', 'unknown'), ('battle', 'power'), ('lines', 'cost'), ('lines', 'oath'),
    ('lines', 'escort_west'), ('lines', 'escort_east'),
    ('lines', 'public_reward'), ('lines', 'secret_reward'),
])
def test_wudang_missing_field(source, section, field):
    path = source / 'wudang.json'
    story = json.loads(path.read_text(encoding='utf8'))
    del story[section][field]
    path.write_text(json.dumps(story), encoding='utf8')
    with pytest.raises(ValueError, match=field):
        validate(source)


@pytest.mark.parametrize('first,second', [
    ('rescue', 'ledger'), ('hidden', 'guarantor'), ('quiet', 'rung'), ('rung', 'unknown'),
    ('held', 'chased'), ('publish', 'conceal'), ('stay', 'leave'), ('truth', 'copy'),
])
def test_wudang_branch_echoes_must_differ(source, first, second):
    path = source / 'wudang.json'
    story = json.loads(path.read_text(encoding='utf8'))
    story['lines'][second][1] = story['lines'][first][1]
    path.write_text(json.dumps(story), encoding='utf8')
    with pytest.raises(ValueError, match='repeated response'):
        validate(source)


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


def test_martial_catalog_matches_rewards():
    tables = validate()
    arts, lessons = tables['arts'], tables['lineage']
    rows = [row for key in ('outer', 'inner', 'light') for row in arts[key]]
    assert len(rows) == len({row['id'] for row in rows})
    assert set(lessons) <= {row['name'] for row in rows if row['unlock'] == 'learned'}
    outer = {row['id']: row for row in arts['outer']}
    for pair in arts['pairs']:
        assert {pair['partner'], pair['action']} <= outer.keys()
        assert pair['partner'] != pair['action']
    rules = tables['progression']
    for skill, item in rules['teaching_gear'].items():
        assert arts['weapons'][item]['type'] == outer[skill]['type']
        assert arts['weapons'][item]['power'] == rules['gear'][item]['bonus']['power']
    for item, weapon in arts['weapons'].items():
        gear = rules['gear'][item]
        assert gear['slot'] == 'weapon' and gear['name'] == weapon['name']
        assert str(weapon['power']) in gear['desc']
