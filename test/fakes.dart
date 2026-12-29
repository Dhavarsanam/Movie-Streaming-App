import 'dart:async';

import 'package:project11/data/network.dart';
import 'package:project11/data/notifier.dart';

class FakeNetwork extends Network {
  FakeNetwork(this.now);

  Connection now;
  final _changes = StreamController<Connection>.broadcast(sync: true);

  void become(Connection c) {
    now = c;
    _changes.add(c);
  }

  @override
  Future<Connection> current() async => now;

  @override
  Stream<Connection> get changes => _changes.stream;
}

class FakeNotifier extends Notifier {
  bool allowed = true;
  final planned = <int, ({DateTime at, String movie})>{};

  @override
  Future<bool> askPermission() async => allowed;

  @override
  Future<bool> canBeExact() async => true;

  @override
  Future<void> schedule(int id, DateTime at, String title, String body, String movieId,
          {bool exact = false}) async =>
      planned[id] = (at: at, movie: movieId);

  @override
  Future<void> cancel(int id) async => planned.remove(id);

  @override
  Future<void> cancelAll() async => planned.clear();
}
