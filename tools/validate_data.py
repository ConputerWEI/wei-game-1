"""Validate authored tables before syncing to Godot."""
import json
from pathlib import Path
import re

from jsonschema import Draft202012Validator, ValidationError

ROOT = Path(__file__).resolve().parents[1]
TABLES = ('martial_arts', 'meridians', 'items', 'npcs', 'maps', 'dialogues', 'quests',
          'progression', 'first_chapter', 'wudang', 'luoyang', 'arts', 'lineage', 'battles')


def require(cond, message):
    if not cond:
        raise ValueError(message)


def _unique(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, f'duplicate key: {key}')
        result[key] = value
    return result


def _read(file):
    try:
        return json.loads(file.read_text(encoding="utf8"), object_pairs_hook=_unique,
                          parse_constant=lambda x: require(False, f'invalid JSON value {x}'))
    except (ValueError, OSError) as e:
        raise ValueError(f'{file.name}: {e}') from e


def _validate_wudang(lines):
    # These are display names, including unnamed bystanders. No NPC or portrait is required.
    for key, pair in lines.items():
        for text in pair:
            require(text == text.strip() and not re.search(r'[{}\x00-\x1f]', text),
                    f'wudang.lines.{key}: expected literal, single-line text')
    for branch in (('rescue', 'ledger'), ('hidden', 'guarantor'), ('quiet', 'rung', 'unknown'),
                   ('held', 'chased'), ('publish', 'conceal'), ('stay', 'leave'), ('truth', 'copy')):
        require(len({lines[key][1] for key in branch}) == len(branch),
                f'wudang.lines: repeated response for {"/".join(branch)}')


def validate(src=ROOT / 'data'):
    tables = {}
    for name in TABLES:
        schema = _read(src / 'schemas' / (name + '.schema.json'))
        value = _read(src / (name + '.json'))
        try:
            Draft202012Validator(schema).validate(value)
        except ValidationError as e:
            raise ValueError(f'{name}{e.json_path}: {e.message}') from e
        if isinstance(value, dict) and name not in ('lineage', 'arts', 'battles'):
            for key, row in value.items():
                require((name == "wudang" and key == "tactics") or key == row.get('id', key), f'{name}.{key}: id does not match key')
        tables[name] = value

    arts, battles = tables['arts'], tables['battles']
    moves = {entry['id'] for entry in arts['outer']}
    rows = [row for group in ('outer', 'inner', 'light') for row in arts[group]]
    require(len(rows) == len({row['id'] for row in rows}), 'duplicate martial id')
    require(set(tables['lineage']) <= {r['name'] for r in rows if r['unlock'] == 'learned'},
            'unknown lineage skill')
    for link in arts['pairs']:
        require({link['action'], link['partner']} <= moves and link['action'] != link['partner'],
                'invalid martial pair')
    require(set(arts['records']) == set(battles['encounters']), 'missing battle record')
    for battle, units in battles['encounters'].items():
        occupied = {tuple(battles['hero']['cell'])}
        require(any(u['side'] == 1 for u in units), f'{battle}: no opponent')
        for unit in units:
            cell = tuple(unit['cell'])
            require(cell not in occupied, f'{battle}: occupied starting cell')
            occupied.add(cell)
            if unit['unit'] == 'companion':
                require(unit['side'] == 0, f'{battle}: companion on wrong side')
            else:
                require(unit['unit'] in battles['fighters'], f'{battle}: unknown fighter')

    for name, pair in tables['luoyang']['lines'].items():
        require(all(part.strip() for part in pair), f'luoyang.lines.{name}: blank text')
    for a, b in [('keep', 'release'), ('rescue', 'ledger')]:
        require(tables['luoyang']['lines'][a][1] != tables['luoyang']['lines'][b][1], 'luoyang: repeated branch')
    _validate_wudang(tables['wudang']['lines'])
    for group in ('bridge','assembly'):
        for key, pair in tables['wudang'][group].items():
            if any(not part.strip() or any(c in part for c in '\r\n{}') for part in pair):
                raise ValueError(f'wudang.{group}.{key}: expected a single line')
        if len({pair[1] for pair in tables['wudang'][group].values()}) != len(tables['wudang'][group]):
            raise ValueError(f'wudang.{group}: repeated response')

    def ref(table, key, location):
        require(key in tables[table], f'{location}: missing {table}.{key}')

    rules = tables['progression']
    require(set(rules['rewards']) == {'start', 'e04_ambush_jade', 'q_spear_turnin', 'q_herb_turnin',
            'e09_town_report', 'recipe', 'token', 'swallow', 'paper', 'saddle', 'pass', 'chapter'}, 'unknown reward')
    levels = rules['growth']['thresholds']
    require(levels and levels[0] == 0 and levels == sorted(levels), 'invalid growth thresholds')
    for key, reward in rules['rewards'].items():
        for item in reward['items']:
            ref('items', item, key)
        for art in reward['arts']:
            ref('martial_arts', art, key)
    teaching = rules['teaching_gear']
    require(len(set(teaching.values())) == len(teaching), 'duplicate teaching weapon')
    for skill, item in teaching.items():
        ref('martial_arts', skill, 'teaching_gear')
        require(rules['gear'].get(item, {}).get('slot') == 'weapon', 'invalid teaching weapon')
    for key, piece in rules['gear'].items():
        ref('items', key, 'gear')
        require(piece['id'] == key and piece['name'] == tables['items'][key]['name'], 'gear id or name mismatch')
        require(key in teaching.values() or any(key in r['items'] for r in rules['rewards'].values()), 'unobtainable equipment')
    for key, page in tables['first_chapter'].items():
        if key in ('tables', 'kitchen', 'child', 'hidden', 'guarantor', 'end_rescue', 'end_ledger'):
            require('record' in page, f'missing journal record at {key}')
        if key in ('end_rescue', 'end_ledger'):
            require(page['body'].count('{echo}') == 1, f'missing signature at {key}')
            for identity in ('hidden', 'guarantor'):
                echo = tables['first_chapter'].get(identity, {}).get('echo')
                require(echo and len(page['body'].replace('{echo}', echo)) <= 90,
                        f'missing or long signature response for {identity} at {key}')
        if key == 'coffin':
            require('{answer}' in page['body'] and 'answers' in page, 'missing route answer at coffin')
            for answer in page['answers'].values():
                require(len(page['body'].replace('{answer}', answer)) <= 90, 'long response at coffin')
        actions = [a['id'] for a in page['actions']]
        require(len(set(actions)) == len(actions), f'duplicate action in {key}')

    for key in ('assist_yinzhen', 'assist_guojiang'):
        ref('martial_arts', key, 'ferry assist')
    for key, row in tables['npcs'].items():
        for skill in row.get('skills', []):
            ref('martial_arts', skill, key)
    for key, row in tables['dialogues'].items():
        if row['speaker_id']:  # Empty speaker for environmental observations.
            ref('npcs', row['speaker_id'], key)
        for line in [row['speaker_name'], *row['lines']]:
            require(not re.search('[{}]', line.replace('{player_name}', '')),
                    f'{key}: unknown dialogue variable')

    nodes = {r['id']: r for r in tables['meridians']}
    require(len(nodes) == len(tables['meridians']), 'duplicate meridian id')
    first_stats = {'攻': 'posture', '防': 'hp', '灵': 'move', '奇': 'heal'}
    for key, row in nodes.items():
        if row['tier'] == 1:
            stat = first_stats[row['branch']]
            require(stat in row.get('bonus', {}), f'{key}: missing {stat} bonus')
            require(f"+{row['bonus'][stat]}" in row['effect'], f'{key}: misleading bonus')
        else:
            require('bonus' not in row, f'{key}: unsupported bonus tier')
        pred = nodes.get(row['requires'])
        valid = (row['tier'] == 1 and row['requires'] == '') or (
            pred is not None and pred['tier'] + 1 == row['tier']
            and pred['branch'] == row['branch'])
        require(valid, f'{key}: invalid meridian predecessor')

    ref('maps', 'qixi_bamboo', 'prologue')
    ferry = tables['maps']['qixi_bamboo'].get('battle', {})
    required = {'mc_shen', 'ally_su', 'ally_lu', 'npc_ajiu', 'enemy_bearer', 'enemy_hook', 'enemy_crossbow'}
    require(required <= set(ferry.get('spawns', {})), 'missing ferry spawn')
    require(ferry['gongs'] == 4, 'prologue requires four gongs')
    for key, row in tables['maps'].items():
        for dest in row['exits']:
            ref('maps', dest, key)
        area = row.get('battle')
        if area:
            require(area['river'] <= area['width'] and max(area['crossings']) <= area['height'],
                    f'{key}: crossing out of bounds')
            taken = {}
            for unit, (x, y) in area['spawns'].items():
                ref('npcs', unit, key)
                # The two mutually exclusive companions can use the same slot.
                occupants = taken.setdefault((x, y), set())
                shared = key == 'qixi_bamboo' and occupants | {unit} == {'ally_su', 'ally_lu'}
                require((not occupants or shared) and x <= area['width'] and y <= area['height']
                        and (x != area['river'] or y in area['crossings']),
                        f'{key}: invalid spawn {unit}')
                occupants.add(unit)

    for key, row in tables['quests'].items():
        ref('npcs', row['actor'], key)
        ref('maps', row['location'], key)
        for table in ['dialogues', 'items']:
            for item in row[table]:
                ref(table, item, key)
    for key in ['q_ferry', 'q_spear', 'q_herb']:
        ref('quests', key, 'prologue')
    routes = tables['quests']['q_ferry'].get('routes', {})
    expected = {'rescue': ('ally_su', 'npc_ajiu', 'item_chipped_bowl', 'wudang_cipher'),
                'ledger': ('ally_lu', 'enemy_bearer', 'item_luoyang_rubbing', 'luoyang_rubbing')}
    for key, values in expected.items():
        require(key in routes, f'q_ferry: missing {key}')
        row = routes[key]
        for field, table in [('ally', 'npcs'), ('target', 'npcs'), ('reward', 'items'), ('report', 'dialogues')]:
            ref(table, row[field], key)
        require(tuple(row[f] for f in ['ally', 'target', 'reward', 'clue']) == values
                and row['report'] == 'e09_report_' + key, f'{key}: inconsistent route')
    return tables


if __name__ == '__main__':
    try:
        print('OK', {k: len(v) for k, v in validate().items()})
    except ValueError as error:
        raise SystemExit(str(error))
