import '../common/service.dart';

/// Authentication contract implemented by each university [Service].
abstract interface class ServiceAuth {
  Service get service;
  SessionState get state;
  Stream<SessionState> get states;

  Future<void> restore();
  Future<LoginOutcome> login();
  Future<void> logout();
}
