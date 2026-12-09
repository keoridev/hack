import sys, os, csv, datetime as dt

sys.stdout.reconfigure(encoding="utf-8")
src = sys.argv[1]
out = os.path.join(os.path.dirname(__file__), '..', 'lib', 'features', 'worker', 'data', 'mock_data.dart')

def read(name):
    with open(os.path.join(src, name), encoding='utf-8-sig', newline='') as f:
        return list(csv.DictReader(f, delimiter=';'))

emp = {e['Таб. №']: e for e in read('сотрудники.csv')}
rooms = {r['Комната']: r for r in read('комнаты.csv')}
beds = read('койко_места.csv')
cur = {c['Таб. № / ID']: c for c in read('заселение_на_10.12.2026.csv') if c['Кто'] == 'Сотрудник'}
bed_of = {}
for b in beds:
    for k in ('Закреплено за (таб. №)', 'Сменщик (таб. №)'):
        if b[k]:
            bed_of[b[k]] = b

def d(s):
    return dt.datetime.strptime(s, '%d.%m.%Y').date()

def pick(pred):
    for t, c in cur.items():
        e = emp[t]
        if pred(e, c):
            return t
    raise SystemExit('no match')

picks = [
    pick(lambda e, c: c['Корпус'] == 'П2' and e['Смена'] == 'Дневная' and c['Заехал'] == '08.12.2026'),
    pick(lambda e, c: c['Корпус'] == 'Л2' and c['Заехал'] == '08.12.2026'),
    pick(lambda e, c: e['Пол'] == 'Ж' and c['Заехал'] == '05.12.2026'),
    pick(lambda e, c: c['Корпус'] == 'П1' and c['Заехал'] == '01.12.2026'),
]
home_partner = emp[picks[0]]['Сменщик (таб. №)']

def esc(s):
    return s.replace("\\", "\\\\").replace("'", "\\'")

def date_lit(x):
    return f'DateTime({x.year}, {x.month}, {x.day})'

users = []
for t in picks:
    e, c = emp[t], cur[t]
    b = bed_of[t]; r = rooms[b['Комната']]
    p = emp[e['Сменщик (таб. №)']]
    users.append(dict(tab=t, e=e, bed=b['Койко-место'], room=b['Комната'], corpus=b['Корпус'], floor=r['Этаж'],
                      partner=p['ФИО'], start=d(c['Заехал']), end=d(c['Плановый выезд']), status='onSite', assigned='fixed'))

e = emp[home_partner]; b = bed_of[home_partner]; part = users[0]
users.append(dict(tab=home_partner, e=e, bed=b['Койко-место'], room=b['Комната'], corpus=b['Корпус'],
                  floor=rooms[b['Комната']]['Этаж'], partner=part['e']['ФИО'], start=part['end'],
                  end=part['end'] + dt.timedelta(days=15), status='home', assigned='fixed'))

users.append(dict(tab='2019', e=dict(ФИО='Шаршенов Асан', Пол='М', Подразделение='ЗИФ', Должность='Машинист мельницы',
                  Лагерь='Пионерский лагерь', Смена='Дневная'), bed='П2-309-1', room='П2-309', corpus='П2',
                  floor=rooms['П2-309']['Этаж'], partner='', start=d('12.12.2026'), end=d('27.12.2026'),
                  status='upcoming', assigned='algorithm'))

objects = {(o['Объект'], o['Лагерь']): o for o in read('спорт_объекты.csv')}
sched = read('спорт_расписание.csv')
days = {'Пн': 1, 'Вт': 2, 'Ср': 3, 'Чт': 4, 'Пт': 5, 'Сб': 6, 'Вс': 7}

L = ["import 'package:app_base/features/worker/domain/models.dart';", "",
     "final DateTime kDemoNow = DateTime(2026, 12, 10, 13, 0);", "",
     "const String kDemoPin = '1111';", "",
     "final List<Worker> kWorkers = ["]
for u in users:
    e = u['e']
    L.append("  Worker(")
    L.append(f"    tabNo: '{u['tab']}',")
    L.append(f"    fullName: '{esc(e['ФИО'])}',")
    L.append(f"    isFemale: {'true' if e['Пол'] == 'Ж' else 'false'},")
    L.append(f"    department: '{esc(e['Подразделение'])}',")
    L.append(f"    position: '{esc(e['Должность'])}',")
    L.append(f"    camp: {'Camp.pioneer' if e['Лагерь'] == 'Пионерский лагерь' else 'Camp.camp2700'},")
    L.append(f"    shift: {'Shift.day' if e['Смена'] == 'Дневная' else 'Shift.night'},")
    L.append(f"    corpus: '{u['corpus']}',")
    L.append(f"    room: '{u['room'].split('-')[1]}',")
    L.append(f"    bed: {u['bed'].split('-')[2]},")
    L.append(f"    floor: {u['floor']},")
    L.append(f"    partnerName: '{esc(u['partner'])}',")
    L.append(f"    shiftStart: {date_lit(u['start'])},")
    L.append(f"    shiftEnd: {date_lit(u['end'])},")
    L.append(f"    status: StayStatus.{u['status']},")
    L.append(f"    assignedBy: Assignment.{u['assigned']},")
    L.append("  ),")
L.append("];")
L.append("")
L.append("const List<SportSlotTemplate> kSchedule = [")
for s in sched:
    o = objects[(s['Объект'], s['Лагерь'])]
    kind = {'Фитнес-зал': 'SportKind.gym', 'Футбол': 'SportKind.football', 'Волейбол': 'SportKind.volleyball'}[s['Объект']]
    camp = 'Camp.pioneer' if s['Лагерь'] == 'Пионерский лагерь' else 'Camp.camp2700'
    sh, sm = map(int, s['Начало'].split(':')); eh, em = map(int, s['Конец'].split(':'))
    L.append(f"  SportSlotTemplate(weekday: {days[s['День']]}, startMin: {sh*60+sm}, endMin: {eh*60+em}, kind: {kind}, camp: {camp}, capacity: {o['Мест на одно занятие']}, instructor: '{esc(o['Инструктор'])}'),")
L.append("];")
os.makedirs(os.path.dirname(out), exist_ok=True)
open(out, 'w', encoding='utf-8').write('\n'.join(L) + '\n')
for u in users:
    print(u['tab'], u['e']['ФИО'], u['e']['Смена'], u['corpus'], u['room'], u['bed'], u['status'], u['start'], u['end'], u['partner'])
