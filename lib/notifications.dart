part of 'main.dart';

// Device-wide public announcements only. Do not send shop data to this topic.
extension _Push on _Shop {
  Future<void> startNotifications() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final db = service.database;
      await db.execute(
        'CREATE TABLE IF NOT EXISTS announcements (id TEXT PRIMARY KEY,title TEXT,body TEXT,seen INTEGER DEFAULT 0)',
      );
      await refreshBadge();
      await Firebase.initializeApp();
      if (!mounted) return;
      pushListeners.add(
        FirebaseMessaging.onMessage.listen((m) => unawaited(acceptPush(m))),
      );
      pushListeners.add(
        FirebaseMessaging.onMessageOpenedApp.listen(
          (m) => unawaited(acceptPush(m, opened: true)),
        ),
      );
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) await acceptPush(initial, opened: true);
      if (mounted) await enablePush();
    } catch (_) {
      /* Network failure must not block offline shop use. */
    }
  }

  Future<void> registerDevice() async {
    if (!cloud || !pushEnabled || !mounted) return;
    final current = session;
    try {
      // FCM HTTP v1 targets registration tokens. FID migration requires a coordinated backend change.
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (!mounted || token == null || current != session) return;
      final key = "${current['token']}-$token";
      if (pushRegistration == key) return;
      await api('push-device', {'token': token});
      if (mounted && session == current) pushRegistration = key;
    } catch (_) {
      /* retry during the next foreground sync */
    }
  }

  Future<void> enablePush() async {
    final messaging = FirebaseMessaging.instance;
    final permission = await messaging.requestPermission();
    if (permission.authorizationStatus != AuthorizationStatus.authorized) {
      return;
    }
    await messaging
        .subscribeToTopic('shop_announcements')
        .timeout(const Duration(seconds: 20));
    if (!mounted) return;
    draw(() => pushEnabled = true);
    // ignore: deprecated_member_use
    tokenRefresh ??= messaging.onTokenRefresh.listen(
      (_) => unawaited(registerDevice()),
    );
    await registerDevice();
  }

  Future<void> refreshBadge() async {
    final rows = await service.database.rawQuery(
      'SELECT count(*) AS n FROM announcements WHERE seen=0',
    );
    if (mounted) draw(() => unread = rows.first['n'] as int);
  }

  Future<void> acceptPush(RemoteMessage m, {bool opened = false}) async {
    final title = m.notification?.title ?? m.data['title']?.toString() ?? '';
    final body = m.notification?.body ?? m.data['body']?.toString() ?? '';
    if (title.isEmpty && body.isEmpty) return;
    try {
      final db = service.database;
      await db.rawInsert(
        'INSERT OR IGNORE INTO announcements(id,title,body) VALUES(?,?,?)',
        [m.messageId ?? '${m.sentTime}-$title-$body', title, body],
      );
      await db.execute(
        'DELETE FROM announcements WHERE rowid NOT IN (SELECT rowid FROM announcements ORDER BY rowid DESC LIMIT 100)',
      );
      await refreshBadge();
      if (!mounted) return;
      if (opened && !['unlock', 'opening'].contains(page)) {
        await showInbox();
      } else {
        toast(title.isEmpty ? body : title);
      }
    } catch (_) {
      /* Ignore interrupted delivery during app shutdown. */
    }
  }

  Future<void> showInbox() async {
    if (widget.services != null) return;
    final db = service.database;
    final items = await db.query(
      'announcements',
      columns: ['rowid', 'title', 'body', 'seen'],
      orderBy: 'rowid DESC',
    );
    if (!mounted) return;
    if (items.isNotEmpty) {
      await db.rawUpdate('UPDATE announcements SET seen=1 WHERE rowid<=?', [
        items.first['rowid'],
      ]);
      await refreshBadge();
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            ListTile(
              title: Text(
                'အသိပေးချက်များ',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              leading: const Icon(Icons.notifications_outlined),
            ),
            if (!pushEnabled)
              OutlinedButton(
                onPressed: () async {
                  try {
                    await enablePush();
                  } catch (_) {}
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) {
                    toast(
                      pushEnabled ? 'အသိပေးချက် ဖွင့်ပြီးပါပြီ။' : 'အင်တာနက်နှင့် ဖုန်းဆက်တင်ရှိ အသိပေးချက်ခွင့်ကို စစ်ပါ။',
                    );
                  }
                },
                child: const Text('အသိပေးချက် ဖွင့်မည်'),
              ),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: Text('အသိပေးချက် မရှိသေးပါ။')),
              ),
            for (final item in items)
              Card(
                child: ListTile(
                  leading: Icon(
                    item['seen'] == 0
                        ? Icons.mark_email_unread_outlined
                        : Icons.drafts_outlined,
                  ),
                  title: Text(item['title'] as String),
                  subtitle: Text(item['body'] as String),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
