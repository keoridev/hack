import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/core/theme/app_theme.dart';
import 'package:app_base/core/widgets/aa_logo.dart';
import 'package:app_base/features/admin/presentation/admin_ui.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:app_base/features/reports/state/reports_store.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class AdminNav {
  const AdminNav(this.path, this.label, this.icon);

  final String path;
  final String label;
  final IconData icon;
}

const kAdminNav = [
  AdminNav('/admin', 'Обзор', Icons.space_dashboard_outlined),
  AdminNav('/admin/reports', 'Заявки', Icons.build_outlined),
  AdminNav('/admin/import', 'Пересменка', Icons.upload_file_outlined),
  AdminNav('/admin/decisions', 'Центр решений', Icons.insights_outlined),
  AdminNav('/admin/assistant', 'Помощник', Icons.auto_awesome_outlined),
  AdminNav('/admin/rooms', 'Номерной фонд', Icons.meeting_room_outlined),
  AdminNav('/admin/calendar', 'Календарь', Icons.calendar_month_outlined),
  AdminNav('/admin/people', 'Сотрудники', Icons.badge_outlined),
  AdminNav('/admin/access', 'Доступ и ПИН', Icons.key_outlined),
  AdminNav('/admin/sport', 'Спорт', Icons.fitness_center_outlined),
  AdminNav('/admin/scale', 'Масштабируемость', Icons.hub_outlined),
  AdminNav('/admin/rules', 'Правила', Icons.rule_outlined),
  AdminNav('/admin/log', 'Журнал', Icons.history_outlined),
];

class AdminShell extends StatelessWidget {
  const AdminShell({required this.store, required this.location, required this.child, super.key});

  final AdminStore store;
  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final decisions=location.startsWith('/admin/decisions') || location.startsWith('/admin/assistant');
    final compact=decisions && MediaQuery.sizeOf(context).width<1000;
    return Theme(
      data: AppTheme.light,
      child: MediaQuery(
        data: decisions ? MediaQuery.of(context) : MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
        child: AdminScope(
          store: store,
          child: Scaffold(
            backgroundColor: Colors.white,
            appBar: compact ? AppBar(title:const Text('Альянс Алтын')) : null,
            drawer: compact ? Drawer(child:SafeArea(child:_Sidebar(location:location))) : null,
            body: Row(
              children: [
                if(!compact)...[
                  _Sidebar(location: location),
                  const VerticalDivider(width: 1, color: AA.gray200),
                ],
                Expanded(
                  child: ListenableBuilder(
                    listenable: store,
                    builder: (context, _) {
                      if (store.loading) {
                        return const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 32,
                                height: 32,
                                child: CircularProgressIndicator(strokeWidth: 2.5, color: AA.orange),
                              ),
                              SizedBox(height: 16),
                              Text(
                                'Загрузка данных лагеря…',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: AA.black),
                              ),
                              SizedBox(height: 6),
                              Text(
                                'Читаем справочник сотрудников, номерной фонд и списки пересменок',
                                style: TextStyle(fontSize: 14, color: AA.gray),
                              ),
                            ],
                          ),
                        );
                      }
                      if (store.loadError != null) {
                        return Center(child: Text('Не удалось загрузить данные: ${store.loadError}'));
                      }
                      return child;
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    final store = context.admin;
    final active = kAdminNav.lastWhere((n) => n.path == '/admin' ? location == '/admin' : location.startsWith(n.path),
        orElse: () => kAdminNav.first);
    return SizedBox(
      width: 272,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(padding: EdgeInsets.only(left: 8), child: Align(alignment: Alignment.centerLeft, child: AaLogo(height: 40))),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text('ВАХТОВЫЕ ЛАГЕРЯ · ДЖЕРУЙ', style: AA.label(AA.gray)),
            ),
            const SizedBox(height: 32),
            Expanded(child:ListView(padding:EdgeInsets.zero,children:[
              for (final n in kAdminNav) _NavItem(item: n, active: n == active),
            ])),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AA.gray100, borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: AA.black, shape: BoxShape.circle),
                  child: const Text('К', style: TextStyle(color: Colors.white, fontSize: 16)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Комендант', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                    Text('${dayMonth(kAdminNow)}, ${hm(kAdminNow)}',
                        style: const TextStyle(fontSize: 13, color: AA.gray, fontFeatures: AA.tnum)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 10),
            Row(children: [
              const SizedBox(width: 8),
              Container(width: 8, height: 8, decoration: const BoxDecoration(color: AA.norma, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Сервер лагеря · ${store.loading ? 'загрузка' : 'на связи'}',
                    style: const TextStyle(fontSize: 13, color: AA.gray)),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.item, required this.active});

  final AdminNav item;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: active ? const Color(0xFF222222) : Colors.transparent,
        borderRadius: BorderRadius.circular(AA.rButton),
        child: InkWell(
          borderRadius: BorderRadius.circular(AA.rButton),
          onTap: () {
            if(Scaffold.of(context).isDrawerOpen) Navigator.of(context).pop();
            context.go(item.path);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(children: [
              Icon(item.icon, size: 22, color: active ? Colors.white : AA.darkGray),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w400, color: active ? Colors.white : AA.black),
                ),
              ),
              if (item.path == '/admin/reports' && context.reports.newCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                  decoration: BoxDecoration(color: AA.avariya, borderRadius: BorderRadius.circular(99)),
                  child: Text('${context.reports.newCount}',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white)),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
