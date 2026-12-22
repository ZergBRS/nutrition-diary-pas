import 'models.dart';
import 'local_store.dart';
import 'api_client.dart';

class SyncService {
  final LocalStore store;
  final ApiClient api;
  SyncService(this.store, this.api);
  Future<void> synchronize(
    Session session, {
    bool Function()? isCurrent,
  }) async {
    if (session.localOnly) return;
    final queued = await store.pending(session.owner);
    for (final op in queued) {
      if (isCurrent != null && !isCurrent()) {
        return;
      }
      await api.send(session, op);
      await store.acknowledge(session.owner, op.seq);
    }
    if (isCurrent != null && !isCurrent()) {
      return;
    }
    final remote = await api.load(session);
    await store.merge(session.owner, remote);
  }
}
