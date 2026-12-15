import 'dart:async';

import 'package:rider/rider.dart';

import 'fake_shift.dart';

/// The rider's account from a script. [nextWrite] is what the next write does:
/// null accepts, a [RiderRefusal] refuses, anything else fails like a dropped
/// connection. [gate], when set, holds a write until the test completes it.
class FakeAccount implements RiderAccountRepository {
  FakeAccount({
    this.profile = const RiderProfile(name: 'Mona Ali', phone: '+201000000009'),
    this.online = false,
    this.support = const RiderSupport(),
    this.loadFails = false,
  });

  RiderProfile profile;
  bool online;

  /// False: the server has no riders row for this user.
  bool hasRiderRow = true;
  RiderSupport support;
  bool loadFails;
  Object? nextWrite;
  Completer<void>? gate;
  final onlineWrites = <bool>[];
  int deletionRequests = 0;

  @override
  Future<RiderProfile> loadProfile() async {
    if (loadFails) throw Exception('offline');
    return profile;
  }

  @override
  Future<bool> setOnline({required bool online}) async {
    onlineWrites.add(online);
    await gate?.future;
    final fail = nextWrite;
    if (fail != null) throw fail;
    this.online = online;
    return online;
  }

  @override
  Future<DateTime> requestDeletion() async {
    deletionRequests++;
    final fail = nextWrite;
    if (fail != null) throw fail;
    profile = RiderProfile(
      name: profile.name,
      phone: profile.phone,
      deletionRequestedAt: DateTime.utc(2026, 12, 5),
    );
    return profile.deletionRequestedAt!;
  }

  @override
  Future<RiderSupport> loadSupport() async => support;
}

RiderAccountServices servicesFor(
  FakeAccount account, {
  FakeShifts? shifts,
  List<String>? languages,
  void Function(String phone)? onCall,
  void Function(Uri link)? onOpenLink,
  String? versionLabel,
}) => RiderAccountServices(
  account: account,
  // the presence bar reads the shift, so a test that names none gets a running
  // shift and the pill it has always shown
  shifts: shifts ?? FakeShifts(),
  onLanguageSelected: (code) async => languages?.add(code),
  onCall: onCall,
  onOpenLink: onOpenLink,
  versionLabel: versionLabel,
);
