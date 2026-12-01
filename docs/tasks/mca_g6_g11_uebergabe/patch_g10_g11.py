# -*- coding: utf-8 -*-
import sys, os, re
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from patchlib import Src, TOK
s = Src(sys.argv[1])


def table_writes(field, owner, put, remove, clear_cmd):
    """F[k] = {   (mehrzeilig)  -> owner.put(k, { ... })
       F[k] = v                 -> owner.put(k, v)
       F.erase(k)               -> owner.remove(k)
       F.clear()                -> owner.clear_cmd()"""
    tok = TOK % field
    n = 0
    # mehrzeilige Dict-Literale
    rx_open = re.compile(r'^(\t*)(.*?)' + tok + r'\[([^\]]+)\]\s*=\s*\{$')
    i = 0
    while i < len(s.lines):
        m = rx_open.match(s.lines[i])
        if m and not s.lines[i].lstrip().startswith('#'):
            ind = m.group(1)
            j = i + 1
            while j < len(s.lines) and s.lines[j] != ind + '}':
                if s.lines[j].strip() and not s.lines[j].startswith(ind + '\t'):
                    raise SystemExit('Dict-Literal ohne Ende: %s Zeile %d' % (field, i + 1))
                j += 1
            s.lines[i] = '%s%s%s.%s(%s, {' % (ind, m.group(2), owner, put, m.group(3))
            s.lines[j] = ind + '})'
            n += 1
        i += 1
    n += s.sub(tok + r'\[([^\]]+)\]\s*=(?!=)\s*(.+)$', lambda m: '%s.%s(%s, %s)' % (owner, put, m.group(1), m.group(2)), tag=field + ' put')
    n += s.sub(tok + r'\.erase\(', '%s.%s(' % (owner, remove), tag=field + ' remove')
    if clear_cmd:
        n += s.sub(tok + r'\.clear\(\)', '%s.%s()' % (owner, clear_cmd), tag=field + ' clear')
    return n


def reads(field, owner_member):
    return s.sub(r'(?<!var )' + (TOK % field), owner_member, tag=field + ' reads')


# ---------------- G10 ----------------
s.rep_block('''
var _order_plans_by_key: Dictionary = {}
var _area_orders_by_id: Dictionary = {}
var _multi_fireteam_plans_by_id: Dictionary = {}
var _waypoint_sequence: int = 0
var _area_order_sequence: int = 0
var _multi_fireteam_plan_sequence: int = 0
''', '''
## MCA-G10: Wegpunktplaene, Gebietsbefehle, gemeinsame Plaene mehrerer Trupps und die drei Kennungszaehler besitzt
## MissionOrderPlanStore (eine Instanz je Controller/Ortsinstanz). Eintragen/Entfernen/Leeren laufen ueber Commands;
## gelesen wird typisiert ueber _plans. Die Feldnamen bleiben als Referenz-Properties fuer den stabilen
## Missions-Checkpoint und Altverifier (Getter = Tabelle des Owners, Setter = Ersetzen ohne Kopie).
const MISSION_ORDER_PLAN_STORE = preload("res://scripts/tactical/mission_order_plan_store.gd")
var _plans: MISSION_ORDER_PLAN_STORE = MISSION_ORDER_PLAN_STORE.new()
var _order_plans_by_key: Dictionary:
	get:
		return _plans.order_plans_by_key
	set(value):
		_plans.replace_order_plans(value)
var _area_orders_by_id: Dictionary:
	get:
		return _plans.area_orders_by_id
	set(value):
		_plans.replace_area_orders(value)
var _multi_fireteam_plans_by_id: Dictionary:
	get:
		return _plans.multi_fireteam_plans_by_id
	set(value):
		_plans.replace_multi_fireteam_plans(value)
var _waypoint_sequence: int:
	get:
		return _plans.waypoint_sequence
	set(value):
		_plans.set_waypoint_sequence(value)
var _area_order_sequence: int:
	get:
		return _plans.area_order_sequence
	set(value):
		_plans.set_area_order_sequence(value)
var _multi_fireteam_plan_sequence: int:
	get:
		return _plans.multi_fireteam_plan_sequence
	set(value):
		_plans.set_multi_fireteam_plan_sequence(value)
''', tag='g10 decl')
s.rep_block(['_waypoint_sequence += 1', 'return "wp_%04d" % _waypoint_sequence'], ['return "wp_%04d" % _plans.next_waypoint_number()'], tag='g10 wp id')
s.rep_block(['_area_order_sequence += 1', 'return "area_%04d" % _area_order_sequence'], ['return "area_%04d" % _plans.next_area_order_number()'], tag='g10 area id')
s.rep_block(['_multi_fireteam_plan_sequence += 1', 'var plan_id: String = "mission_multi_%04d" % _multi_fireteam_plan_sequence'],
            ['var plan_id: String = "mission_multi_%04d" % _plans.next_multi_fireteam_plan_number()'], tag='g10 multi id')
for field, setter in [('_waypoint_sequence', 'set_waypoint_sequence'), ('_area_order_sequence', 'set_area_order_sequence'), ('_multi_fireteam_plan_sequence', 'set_multi_fireteam_plan_sequence')]:
    s.sub(r'^(\t+)' + field + r' = (.+)$', lambda m, st=setter: '%s_plans.%s(%s)' % (m.group(1), st, m.group(2)), expect=1, tag=field + ' set')
w10 = 0
w10 += table_writes('_order_plans_by_key', '_plans', 'put_order_plan', 'remove_order_plan', 'clear_order_plans')
w10 += table_writes('_area_orders_by_id', '_plans', 'put_area_order', 'remove_area_order', 'clear_area_orders')
w10 += table_writes('_multi_fireteam_plans_by_id', '_plans', 'put_multi_fireteam_plan', 'remove_multi_fireteam_plan', 'clear_multi_fireteam_plans')
r10 = 0
for field, member in [('_order_plans_by_key', '_plans.order_plans_by_key'), ('_area_orders_by_id', '_plans.area_orders_by_id'),
                      ('_multi_fireteam_plans_by_id', '_plans.multi_fireteam_plans_by_id'), ('_waypoint_sequence', '_plans.waypoint_sequence'),
                      ('_area_order_sequence', '_plans.area_order_sequence'), ('_multi_fireteam_plan_sequence', '_plans.multi_fireteam_plan_sequence')]:
    r10 += reads(field, member)

# ---------------- G11 ----------------
G11 = [
    ('_phase_execution_by_fireteam', 'phase_by_fireteam', 'set_phase', 'clear_phase', 'phase'),
    ('_ad_hoc_execution_by_fireteam', 'ad_hoc_by_fireteam', 'set_ad_hoc', 'clear_ad_hoc', 'ad_hoc'),
    ('_ad_hoc_resume_state_by_fireteam', 'ad_hoc_resume_by_fireteam', 'set_ad_hoc_resume', 'clear_ad_hoc_resume', 'ad_hoc_resume'),
    ('_area_defense_execution_by_fireteam', 'area_defense_by_fireteam', 'set_area_defense', 'clear_area_defense', 'area_defense'),
    ('_area_attack_execution_by_fireteam', 'area_attack_by_fireteam', 'set_area_attack', 'clear_area_attack', 'area_attack'),
    ('_suppression_state_by_fireteam', 'suppression_by_fireteam', 'set_suppression', None, 'suppression'),
    ('_suppression_interrupt_pending_by_fireteam', 'suppression_interrupt_pending_by_fireteam', 'set_suppression_interrupt_pending', 'clear_suppression_interrupt_pending', 'suppression_interrupt_pending'),
]
# Deklarationen (stehen nicht alle nebeneinander)
decl_head = '''
## MCA-G11: Was ein Trupp gerade ausfuehrt (Planwegpunkt, Sofortbefehl und Rueckkehr, Gebietsverteidigung/-angriff,
## Unterdrueckung) besitzt FireteamExecutionState (eine Instanz je Controller/Ortsinstanz). Zustandswechsel laufen ueber
## Commands; gelesen wird typisiert ueber _exec. Die Feldnamen bleiben als Referenz-Properties fuer Altverifier und die
## ausgelagerten Pruefer-Schnappschuesse (Getter = Tabelle des Owners, Setter = Ersetzen ohne Kopie).
const FIRETEAM_EXECUTION_STATE = preload("res://scripts/tactical/fireteam_execution_state.gd")
var _exec: FIRETEAM_EXECUTION_STATE = FIRETEAM_EXECUTION_STATE.new()
'''
first = True
for field, member, put, remove, table in G11:
    prop = '''
var %s: Dictionary:
	get:
		return _exec.%s
	set(value):
		_exec.replace_table("%s", value)
''' % (field, member, table)
    s.rep_block(['var %s: Dictionary = {}' % field], (decl_head if first else '') + prop.strip('\n'), tag='g11 decl ' + field)
    first = False
# Zusammengesetzte Zustandswechsel zuerst (genau nebeneinander stehende Zeilen)
s.rep_block('''
_phase_execution_by_fireteam.clear()
_ad_hoc_execution_by_fireteam.clear()
_ad_hoc_resume_state_by_fireteam.clear()
_area_defense_execution_by_fireteam.clear()
_area_attack_execution_by_fireteam.clear()
_suppression_interrupt_pending_by_fireteam.clear()
''', ['_exec.clear_orders_for_phase_start()'], expect=1, tag='g11 clear for phase start')
s.rep_block('''
_phase_execution_by_fireteam.clear()
_ad_hoc_execution_by_fireteam.clear()
_ad_hoc_resume_state_by_fireteam.clear()
_area_defense_execution_by_fireteam.clear()
_area_attack_execution_by_fireteam.clear()
''', ['_exec.clear_orders()'], expect=1, tag='g11 clear orders')
s.rep_block('''
_suppression_state_by_fireteam.clear()
_suppression_interrupt_pending_by_fireteam.clear()
''', ['_exec.clear_suppression()'], expect=1, tag='g11 clear suppression')
s.rep_block('''
_phase_execution_by_fireteam.erase(normalized_fireteam_id)
_ad_hoc_execution_by_fireteam.erase(normalized_fireteam_id)
_ad_hoc_resume_state_by_fireteam.erase(normalized_fireteam_id)
_area_defense_execution_by_fireteam.erase(normalized_fireteam_id)
_area_attack_execution_by_fireteam.erase(normalized_fireteam_id)
_suppression_interrupt_pending_by_fireteam.erase(normalized_fireteam_id)
''', ['_exec.clear_fireteam(normalized_fireteam_id)'], expect=1, tag='g11 clear fireteam')
s.rep_block('''
_phase_execution_by_fireteam.erase(fireteam_id)
_area_defense_execution_by_fireteam.erase(fireteam_id)
_area_attack_execution_by_fireteam.erase(fireteam_id)
''', ['_exec.interrupt_plan(fireteam_id)'], expect=2, tag='g11 interrupt plan')
s.rep_block('''
_ad_hoc_execution_by_fireteam.erase(fireteam_id)
_ad_hoc_resume_state_by_fireteam.erase(fireteam_id)
''', ['_exec.end_ad_hoc(fireteam_id)'], expect=1, tag='g11 end ad hoc')
w11 = 0
for field, member, put, remove, table in G11:
    w11 += table_writes(field, '_exec', put, remove or 'MISSING_REMOVE', None)
r11 = 0
for field, member, put, remove, table in G11:
    r11 += reads(field, '_exec.' + member)
s.sub(r'_exec\.phase_by_fireteam\.is_empty\(\) and _exec\.ad_hoc_by_fireteam\.is_empty\(\)', '_exec.has_no_plan_or_ad_hoc()', tag='g11 idle read')

# ---------------- Pruefung ----------------
problems = []
members10 = ['order_plans_by_key', 'area_orders_by_id', 'multi_fireteam_plans_by_id', 'waypoint_sequence', 'area_order_sequence', 'multi_fireteam_plan_sequence']
members11 = [m for _, m, _, _, _ in G11]
for owner, members in [('_plans', members10), ('_exec', members11)]:
    for member in members:
        path = re.escape(owner + '.' + member)
        # direkte Schreibzugriffe am Owner-Feld vorbei
        for ln, text in s.count(path + r'\s*(=|\+=|-=)(?!=)') + s.count(path + r'\[[^\]]+\]\s*(=|\+=|-=)(?!=)') + s.count(path + r'\.(clear|erase|merge|append)\('):
            problems.append(('DIREKT', ln, text))
for ln, text in s.count('MISSING_REMOVE') + s.count(r'\.clear\(\)\s*$' ):
    if 'MISSING_REMOVE' in text:
        problems.append(('REMOVE', ln, text))
for field in [f for f, *_ in G11] + ['_order_plans_by_key', '_area_orders_by_id', '_multi_fireteam_plans_by_id', '_waypoint_sequence', '_area_order_sequence', '_multi_fireteam_plan_sequence']:
    for ln, text in s.count(TOK % field):
        if not re.match(r'var %s: \w+:$' % field, text):
            problems.append(('REST', ln, text))
for p in problems:
    print(p)
print('G10 writes=%d reads=%d | G11 writes=%d reads=%d' % (w10, r10, w11, r11))
s.save(sys.argv[2])
if problems:
    sys.exit(2)
